import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/app_release.dart';

/// Por qué falló una descarga o instalación; cada una tiene su mensaje.
enum UpdateFailureKind { sinConexion, sinEspacio, archivoDanado, sinApkParaTelefono, instalador }

class UpdateFailure implements Exception {
  const UpdateFailure(this.kind, [this.detail]);

  final UpdateFailureKind kind;
  final String? detail;

  @override
  String toString() => 'UpdateFailure($kind${detail == null ? '' : ': $detail'})';
}

/// Progreso de una descarga, en bytes.
class DownloadProgress {
  const DownloadProgress(this.received, this.total);

  final int received;
  final int total;

  double get fraction => total <= 0 ? 0 : (received / total).clamp(0, 1).toDouble();
}

/// Descarga el APK de Firebase Storage (lectura pública de `app_releases/`,
/// sin sesión ni secretos), lo verifica y abre el instalador de Android
/// (canal `quick_message/updater` en MainActivity.kt).
class AppUpdaterService {
  AppUpdaterService({http.Client? client, MethodChannel? channel, Future<Directory> Function()? cacheDir, String? bucket})
    : _client = client ?? http.Client(),
      _channel = channel ?? const MethodChannel('quick_message/updater'),
      _cacheDir = cacheDir ?? getApplicationCacheDirectory,
      _bucket = bucket;

  final http.Client _client;
  final MethodChannel _channel;
  final Future<Directory> Function() _cacheDir;
  final String? _bucket;

  Future<List<String>> supportedAbis() async =>
      (await _channel.invokeListMethod<String>('supportedAbis')) ?? const ['arm64-v8a', 'armeabi-v7a'];

  /// Android 8+: permiso "instalar apps de esta fuente".
  Future<bool> canInstallPackages() async => await _channel.invokeMethod<bool>('canInstallPackages') ?? false;

  Future<void> openInstallSettings() => _channel.invokeMethod<void>('openInstallSettings');

  /// Abre el instalador. Android cierra la app al reemplazarla; si el conductor
  /// cancela, el archivo sigue guardado para reintentar.
  Future<void> install(File apk) async {
    try {
      await _channel.invokeMethod<void>('installApk', {'path': apk.path});
    } on PlatformException catch (e) {
      throw UpdateFailure(UpdateFailureKind.instalador, e.message);
    }
  }

  Future<Directory> _folder() async {
    final dir = Directory('${(await _cacheDir()).path}/actualizaciones');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  Future<File> _target(ApkAsset apk) async => File('${(await _folder()).path}/${apk.path.split('/').last}');

  /// El APK ya descargado y verificado de esta versión, si existe (p. ej. el
  /// conductor canceló el instalador y regresó).
  Future<File?> verifiedFile(ApkAsset apk) async {
    final file = await _target(apk);
    if (!file.existsSync()) return null;
    if (await _sha256(file) == apk.sha256) return file;
    await file.delete();
    return null;
  }

  /// Borra descargas de otras versiones (se llama al iniciar).
  Future<void> cleanOthers({ApkAsset? keep}) async {
    final keepName = keep?.path.split('/').last;
    final dir = await _folder();
    for (final entity in dir.listSync()) {
      final name = entity.uri.pathSegments.last;
      if (keepName == null || !name.startsWith(keepName)) {
        try {
          entity.deleteSync();
        } catch (_) {}
      }
    }
  }

  String _url(String path) {
    final bucket = _bucket ?? Firebase.app().options.storageBucket;
    return 'https://firebasestorage.googleapis.com/v0/b/$bucket/o/${Uri.encodeComponent(path)}?alt=media';
  }

  /// Descarga con reanudación: lo que ya bajó queda en `.part` y el reintento
  /// pide solo el resto (cabecera Range). Al terminar verifica el SHA-256; si
  /// no coincide borra el archivo y lanza [UpdateFailureKind.archivoDanado].
  Future<File> download(ApkAsset apk, {void Function(DownloadProgress)? onProgress}) async {
    final target = await _target(apk);
    final existing = await verifiedFile(apk);
    if (existing != null) return existing;

    final part = File('${target.path}.part');
    var start = part.existsSync() ? part.lengthSync() : 0;
    if (apk.bytes > 0 && start >= apk.bytes) {
      part.deleteSync();
      start = 0;
    }

    final request = http.Request('GET', Uri.parse(_url(apk.path)));
    if (start > 0) request.headers['Range'] = 'bytes=$start-';

    IOSink? sink;
    try {
      final response = await _client.send(request).timeout(const Duration(seconds: 20));
      if (response.statusCode == 200) {
        start = 0; // el servidor ignoró el Range: empieza de cero
      } else if (response.statusCode != 206) {
        throw UpdateFailure(UpdateFailureKind.sinConexion, 'HTTP ${response.statusCode}');
      }
      final total = apk.bytes > 0 ? apk.bytes : start + (response.contentLength ?? 0);
      sink = part.openWrite(mode: start == 0 ? FileMode.write : FileMode.append);
      var received = start;
      onProgress?.call(DownloadProgress(received, total));
      await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(DownloadProgress(received, total));
      }
      await sink.flush();
      await sink.close();
      sink = null;
    } on UpdateFailure {
      rethrow;
    } on FileSystemException catch (e) {
      throw UpdateFailure(_isNoSpace(e) ? UpdateFailureKind.sinEspacio : UpdateFailureKind.sinConexion, e.message);
    } on Exception catch (e) {
      throw UpdateFailure(UpdateFailureKind.sinConexion, e.toString());
    } finally {
      await sink?.close();
    }

    if (await _sha256(part) != apk.sha256) {
      await part.delete();
      throw const UpdateFailure(UpdateFailureKind.archivoDanado);
    }
    return part.rename(target.path);
  }

  static bool _isNoSpace(FileSystemException e) =>
      e.osError?.errorCode == 28 || (e.osError?.message.toLowerCase().contains('no space') ?? false);

  static Future<String> _sha256(File file) async => (await sha256.bind(file.openRead()).first).toString();
}
