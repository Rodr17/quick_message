import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_parsing.dart';

/// Versión semántica `MAJOR.MINOR.PATCH`. Ignora sufijos (`-dev`) y el número
/// de compilación (`+9`): con `--split-per-abi` Android le suma 1000/2000 al
/// build, así que no sirve para comparar entre teléfonos.
class SemVer implements Comparable<SemVer> {
  const SemVer(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  static final _pattern = RegExp(r'^\s*v?(\d+)\.(\d+)\.(\d+)');

  /// `null` si el texto no empieza con `X.Y.Z`.
  static SemVer? tryParse(Object? value) {
    final match = _pattern.firstMatch(value?.toString() ?? '');
    if (match == null) return null;
    return SemVer(int.parse(match[1]!), int.parse(match[2]!), int.parse(match[3]!));
  }

  @override
  int compareTo(SemVer other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  bool operator <(SemVer other) => compareTo(other) < 0;
  bool operator >(SemVer other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) => other is SemVer && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  /// `1.0.8` (sin `v`; las pantallas lo anteponen).
  @override
  String toString() => '$major.$minor.$patch';
}

/// APK de un procesador (`arm64-v8a`, `armeabi-v7a`) en Firebase Storage.
class ApkAsset {
  const ApkAsset({required this.abi, required this.path, required this.sha256, required this.bytes});

  final String abi;

  /// Ruta en el bucket, p. ej. `app_releases/1.1.0/QuickMessage-v1.1.0-arm64-v8a.apk`.
  final String path;
  final String sha256;
  final int bytes;
}

/// Lo que trae una versión ("Qué hay de nuevo"), tomado de `CHANGELOG.md`.
class ReleaseNotes {
  const ReleaseNotes({required this.version, required this.changes});

  final SemVer version;
  final List<String> changes;
}

/// Documento `config/app_version`: la versión publicada por el CI
/// (`.github/workflows/release.yml`). Ver docs/ACTUALIZACIONES.md.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.build,
    required this.minimumRequired,
    required this.notes,
    required this.apks,
    this.publishedAt,
  });

  final SemVer version;
  final int build;

  /// Por debajo de esta versión la app se bloquea. El CI la pone en `X.Y.0`
  /// (major y minor obligatorios) o en la versión misma si el patch es urgente.
  final SemVer? minimumRequired;
  final List<ReleaseNotes> notes;
  final Map<String, ApkAsset> apks;
  final DateTime? publishedAt;

  /// `null` si el documento no existe o no trae una versión válida.
  static AppRelease? fromFirestore(DocumentSnapshot doc) {
    if (!doc.exists) return null;
    final data = fsData(doc);
    final version = SemVer.tryParse(data['version']);
    if (version == null) return null;

    final apks = <String, ApkAsset>{};
    fsMap(data['apks'])?.forEach((abi, value) {
      final apk = fsMap(value);
      final path = fsStringOrNull(apk?['ruta']);
      final sha = fsStringOrNull(apk?['sha256']);
      if (path != null && sha != null) {
        apks[abi] = ApkAsset(abi: abi, path: path, sha256: sha.toLowerCase(), bytes: fsIntOrNull(apk?['bytes']) ?? 0);
      }
    });

    final notes = <ReleaseNotes>[];
    if (data['novedades'] case final List<dynamic> list) {
      for (final item in list) {
        final map = fsMap(item);
        final v = SemVer.tryParse(map?['version']);
        final changes = map?['cambios'];
        if (v != null && changes is List) {
          notes.add(ReleaseNotes(version: v, changes: changes.map((c) => fsString(c).trim()).where((c) => c.isNotEmpty).toList()));
        }
      }
    }

    return AppRelease(
      version: version,
      build: fsIntOrNull(data['build']) ?? 0,
      minimumRequired: SemVer.tryParse(data['minimaRequerida']),
      notes: notes,
      apks: apks,
      publishedAt: fsDate(data['publicadoEn']),
    );
  }

  /// Cambios de las versiones que le faltan a [installed], de la más nueva a la
  /// más vieja, máximo [max]. Si salta varias versiones ve lo de todas.
  List<String> changesSince(SemVer installed, {int max = 5}) {
    final pending = notes.where((n) => n.version > installed).toList()..sort((a, b) => b.version.compareTo(a.version));
    return pending.expand((n) => n.changes).take(max).toList();
  }

  /// APK para el primer procesador del teléfono que tenga publicado.
  ApkAsset? apkFor(List<String> supportedAbis) {
    for (final abi in supportedAbis) {
      if (apks[abi] != null) return apks[abi];
    }
    return null;
  }
}

enum UpdateRequirement {
  /// Al día (o la publicada es más vieja).
  none,

  /// Patch: se ofrece con "Más tarde".
  optional,

  /// Major/minor o por debajo de la mínima: bloquea la app.
  required,
}

/// Regla de negocio: major y minor son obligatorias; los patch, opcionales
/// salvo que `minimaRequerida` diga otra cosa (patch urgente).
UpdateRequirement requirementFor(SemVer installed, AppRelease? release) {
  if (release == null || !(release.version > installed)) return UpdateRequirement.none;
  final majorOrMinor = release.version.major > installed.major ||
      (release.version.major == installed.major && release.version.minor > installed.minor);
  final belowMinimum = release.minimumRequired != null && installed < release.minimumRequired!;
  return majorOrMinor || belowMinimum ? UpdateRequirement.required : UpdateRequirement.optional;
}
