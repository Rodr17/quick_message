import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_env.dart';
import '../data/update_repository.dart';
import '../models/app_release.dart';
import '../services/analytics_service.dart';
import '../services/app_updater_service.dart';

/// En qué paso de la pantalla de actualización está el conductor.
enum UpdatePhase {
  /// Versiones + "Qué hay de nuevo" + "Actualizar ahora" (y "Más tarde" si es patch).
  offer,

  /// Falta el permiso de Android "instalar apps de esta fuente".
  permission,
  downloading,

  /// Descarga verificada: falta tocar "Instalar" en el aviso de Android.
  readyToInstall,
  failed,
}

/// Actualizaciones sin tienda. Decide si la app se bloquea (major/minor o
/// patch urgente), guía la descarga e instalación y reporta la versión
/// instalada. Ver docs/ACTUALIZACIONES.md.
class UpdateController extends ChangeNotifier with WidgetsBindingObserver {
  UpdateController({
    required UpdateRepository repository,
    required AppUpdaterService updater,
    Future<PackageInfo> Function()? packageInfo,
    Future<SharedPreferences> Function()? preferences,
    Future<bool> Function()? isOnWifi,
  }) : _repository = repository,
       _updater = updater,
       _packageInfo = packageInfo ?? PackageInfo.fromPlatform,
       _preferences = preferences ?? SharedPreferences.getInstance,
       _isOnWifi = isOnWifi ?? _defaultIsOnWifi;

  final UpdateRepository _repository;
  final AppUpdaterService _updater;
  final Future<PackageInfo> Function() _packageInfo;
  final Future<SharedPreferences> Function() _preferences;
  final Future<bool> Function() _isOnWifi;

  /// Un patch descartado con "Más tarde" se vuelve a ofrecer pasado este tiempo.
  static const optionalSnooze = Duration(hours: 24);
  static const _kSnoozedVersion = 'update_snoozed_version';
  static const _kSnoozedAt = 'update_snoozed_at';
  static const _kReported = 'update_reported';

  StreamSubscription<AppRelease?>? _subscription;
  SemVer? _installed;
  int _installedBuild = 0;
  AppRelease? _release;
  UpdatePhase _phase = UpdatePhase.offer;
  DownloadProgress? _progress;
  UpdateFailureKind? _failure;
  File? _downloaded;
  ApkAsset? _apk;
  bool _onWifi = true;
  bool _offeredThisSession = false;
  DateTime? _snoozedUntil;
  int _protected = 0;
  String? _reportedKey;
  DateTime _lastProgressNotify = DateTime.fromMillisecondsSinceEpoch(0);

  SemVer? get installed => _installed;
  AppRelease? get release => _release;
  UpdatePhase get phase => _phase;
  DownloadProgress? get progress => _progress;
  UpdateFailureKind? get failure => _failure;
  ApkAsset? get apk => _apk;
  bool get onWifi => _onWifi;

  /// `v1.0.8` (y `· dev` en el flavor de desarrollo), para el pie del Login y el Perfil.
  String get installedLabel {
    if (_installed == null) return '';
    return AppEnv.isProduction ? 'v$_installed' : 'v$_installed · dev';
  }

  UpdateRequirement get requirement =>
      _installed == null ? UpdateRequirement.none : requirementFor(_installed!, _release);

  bool get isRequired => requirement == UpdateRequirement.required;
  bool get hasUpdate => requirement != UpdateRequirement.none;

  /// Lo que lee el router: bloquear ya, salvo mientras se guarda una visita.
  bool get mustBlock => isRequired && _protected == 0;

  /// Un patch que conviene ofrecer (una vez por sesión y no si lo pospuso hace < 24 h).
  bool get shouldOfferOptional {
    if (requirement != UpdateRequirement.optional || _offeredThisSession) return false;
    return _snoozedUntil == null || DateTime.now().isAfter(_snoozedUntil!);
  }

  /// "Qué hay de nuevo": lo que realmente traen las versiones que faltan.
  List<String> get changes => _installed == null || _release == null ? const [] : _release!.changesSince(_installed!);

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    try {
      final info = await _packageInfo();
      _installed = SemVer.tryParse(info.version);
      _installedBuild = int.tryParse(info.buildNumber) ?? 0;
    } catch (e) {
      debugPrint('⚠️ No se pudo leer la versión instalada: $e');
    }
    notifyListeners();
    _subscription = _repository.watchLatest().listen(_onRelease, onError: (Object e) {
      // Sin documento o sin conexión: la app sigue usable.
      debugPrint('⚠️ config/app_version: $e');
    });
  }

  Future<void> _onRelease(AppRelease? release) async {
    final before = requirement;
    _release = release;
    final prefs = await _preferences();
    if (release != null && prefs.getString(_kSnoozedVersion) == release.version.toString()) {
      final at = prefs.getInt(_kSnoozedAt);
      _snoozedUntil = at == null ? null : DateTime.fromMillisecondsSinceEpoch(at).add(optionalSnooze);
    } else {
      _snoozedUntil = null;
    }
    if (!hasUpdate) {
      _resetFlow();
      unawaited(_updater.cleanOthers().catchError((_) {}));
    } else if (requirement != before) {
      _logEvent('actualizacion_detectada');
    }
    notifyListeners();
  }

  void _resetFlow() {
    _phase = UpdatePhase.offer;
    _progress = null;
    _failure = null;
    _downloaded = null;
  }

  /// Al abrir la pantalla: prepara el APK del teléfono, revisa si ya estaba
  /// descargado y si hay Wi-Fi (para avisar el tamaño con datos móviles).
  Future<void> prepare() async {
    if (_release == null) return;
    try {
      _onWifi = await _isOnWifi();
      _apk ??= _release!.apkFor(await _updater.supportedAbis());
      if (_apk != null) {
        unawaited(_updater.cleanOthers(keep: _apk).catchError((_) {}));
        final file = await _updater.verifiedFile(_apk!);
        if (file != null && _phase == UpdatePhase.offer) {
          _downloaded = file;
        }
      }
    } catch (e) {
      debugPrint('⚠️ Preparando actualización: $e');
    }
    notifyListeners();
  }

  /// "Actualizar ahora" / "Reintentar".
  Future<void> startUpdate() async {
    _logEvent('actualizacion_iniciada');
    if (_apk == null) await prepare();
    if (_apk == null) return _fail(UpdateFailureKind.sinApkParaTelefono);
    if (!await _updater.canInstallPackages()) {
      _phase = UpdatePhase.permission;
      notifyListeners();
      return;
    }
    if (_downloaded != null) return _ready();
    await _download();
  }

  /// "Ir a ajustes": al regresar (didChangeAppLifecycleState) continúa solo.
  Future<void> openPermissionSettings() => _updater.openInstallSettings();

  Future<void> _download() async {
    _phase = UpdatePhase.downloading;
    _failure = null;
    notifyListeners();
    try {
      final file = await _updater.download(_apk!, onProgress: (p) {
        _progress = p;
        // La barra no necesita más de ~5 cuadros por segundo.
        final now = DateTime.now();
        if (now.difference(_lastProgressNotify) > const Duration(milliseconds: 200) || p.received >= p.total) {
          _lastProgressNotify = now;
          notifyListeners();
        }
      });
      _downloaded = file;
      _logEvent('actualizacion_descargada');
      _ready();
    } on UpdateFailure catch (e) {
      _fail(e.kind, e);
    }
  }

  void _ready() {
    _phase = UpdatePhase.readyToInstall;
    notifyListeners();
    unawaited(install());
  }

  /// "Instalar actualización": abre el aviso de Android.
  Future<void> install() async {
    final file = _downloaded;
    if (file == null) return startUpdate();
    try {
      await _updater.install(file);
      _logEvent('actualizacion_instalador_abierto');
    } on UpdateFailure catch (e) {
      _fail(e.kind, e);
    }
  }

  void _fail(UpdateFailureKind kind, [Object? error]) {
    _failure = kind;
    _phase = UpdatePhase.failed;
    AnalyticsService.instance.logAppError(
      action: 'actualizar',
      code: 'actualizacion/${kind.name}',
      error: error ?? UpdateFailure(kind),
    );
    notifyListeners();
  }

  /// "Más tarde" en un patch: no se vuelve a ofrecer en 24 h (el Perfil sigue avisando).
  Future<void> snoozeOptional() async {
    final version = _release?.version.toString();
    if (version == null) return;
    final prefs = await _preferences();
    await prefs.setString(_kSnoozedVersion, version);
    await prefs.setInt(_kSnoozedAt, DateTime.now().millisecondsSinceEpoch);
    _snoozedUntil = DateTime.now().add(optionalSnooze);
    _resetFlow();
    _logEvent('actualizacion_pospuesta');
    notifyListeners();
  }

  /// La app ya mostró el aviso de patch en esta sesión.
  void markOptionalOffered() => _offeredThisSession = true;

  /// Mientras corre [action] (guardar una visita) no se bloquea la app; el
  /// bloqueo pendiente se aplica al terminar.
  Future<T> protect<T>(Future<T> Function() action) async {
    _protected++;
    try {
      return await action();
    } finally {
      _protected--;
      if (_protected == 0 && isRequired) notifyListeners();
    }
  }

  /// Guarda la versión instalada en el perfil del conductor (una vez por versión
  /// y conductor) para que el panel sepa quién va atrasado.
  Future<void> reportInstalledVersion(String uid) async {
    final version = _installed;
    if (version == null) return;
    final key = '$uid@$version+$_installedBuild';
    if (_reportedKey == key) return;
    _reportedKey = key;
    try {
      final prefs = await _preferences();
      if (prefs.getString(_kReported) == key) return;
      await _repository.reportInstalledVersion(uid: uid, version: version, build: _installedBuild);
      await prefs.setString(_kReported, key);
    } catch (e) {
      _reportedKey = null;
      debugPrint('⚠️ No se pudo reportar la versión instalada: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Regresó de Ajustes: si ya dio el permiso, la descarga empieza sola.
    if (_phase == UpdatePhase.permission) {
      _updater.canInstallPackages().then((ok) {
        if (ok) startUpdate();
      });
    }
  }

  void _logEvent(String name) {
    AnalyticsService.instance.logUpdateEvent(name, {
      'instalada': _installed?.toString() ?? '',
      'nueva': _release?.version.toString() ?? '',
      'obligatoria': isRequired ? 1 : 0,
    });
  }

  static Future<bool> _defaultIsOnWifi() async {
    final result = await Connectivity().checkConnectivity();
    return result.contains(ConnectivityResult.wifi) || result.contains(ConnectivityResult.ethernet);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    super.dispose();
  }
}
