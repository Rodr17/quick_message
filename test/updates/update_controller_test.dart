import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:quick_message/data/update_repository.dart';
import 'package:quick_message/models/app_release.dart';
import 'package:quick_message/providers/update_controller.dart';
import 'package:quick_message/services/app_updater_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRepository implements UpdateRepository {
  final releases = StreamController<AppRelease?>.broadcast();
  final reported = <String>[];

  @override
  Stream<AppRelease?> watchLatest() => releases.stream;

  @override
  Future<void> reportInstalledVersion({required String uid, required SemVer version, required int build}) async =>
      reported.add('$uid@$version+$build');
}

class _FakeUpdater implements AppUpdaterService {
  bool canInstall = true;
  UpdateFailureKind? failWith;
  final installed = <String>[];
  int downloads = 0;

  @override
  Future<List<String>> supportedAbis() async => ['arm64-v8a', 'armeabi-v7a'];

  @override
  Future<bool> canInstallPackages() async => canInstall;

  @override
  Future<void> openInstallSettings() async {}

  @override
  Future<File?> verifiedFile(ApkAsset apk) async => null;

  @override
  Future<void> cleanOthers({ApkAsset? keep}) async {}

  @override
  Future<File> download(ApkAsset apk, {void Function(DownloadProgress)? onProgress}) async {
    downloads++;
    onProgress?.call(DownloadProgress(apk.bytes, apk.bytes));
    if (failWith != null) throw UpdateFailure(failWith!);
    return File('/tmp/${apk.path.split('/').last}');
  }

  @override
  Future<void> install(File apk) async => installed.add(apk.path);
}

AppRelease release(String version, {String? minimum}) => AppRelease(
  version: SemVer.tryParse(version)!,
  build: 9,
  minimumRequired: SemVer.tryParse(minimum),
  notes: [ReleaseNotes(version: SemVer.tryParse(version)!, changes: ['Cambio real de $version'])],
  apks: {
    'arm64-v8a': ApkAsset(abi: 'arm64-v8a', path: 'app_releases/$version/a.apk', sha256: 'x', bytes: 1000),
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeRepository repo;
  late _FakeUpdater updater;
  late UpdateController controller;

  Future<void> publish(AppRelease? r) async {
    repo.releases.add(r);
    await pumpEventQueue();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repo = _FakeRepository();
    updater = _FakeUpdater();
    controller = UpdateController(
      repository: repo,
      updater: updater,
      // Con --split-per-abi el build trae 2000+N: no debe afectar.
      packageInfo: () async => PackageInfo(appName: 'QM', packageName: 'qm', version: '1.0.8', buildNumber: '2008'),
      isOnWifi: () async => false,
    );
    await controller.start();
  });

  tearDown(() => controller.dispose());

  test('muestra la versión instalada en formato semántico', () {
    expect(controller.installedLabel, 'v1.0.8');
  });

  test('una minor bloquea la app; al publicarse una igual, se desbloquea', () async {
    await publish(release('1.1.0'));
    expect(controller.isRequired, isTrue);
    expect(controller.mustBlock, isTrue);
    expect(controller.changes, ['Cambio real de 1.1.0']);
    await publish(release('1.0.8'));
    expect(controller.mustBlock, isFalse);
    expect(controller.hasUpdate, isFalse);
  });

  test('un patch no bloquea: se ofrece una vez y "Más tarde" lo pospone 24 h', () async {
    await publish(release('1.0.9'));
    expect(controller.mustBlock, isFalse);
    expect(controller.shouldOfferOptional, isTrue);
    controller.markOptionalOffered();
    expect(controller.shouldOfferOptional, isFalse);
    await controller.snoozeOptional();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('update_snoozed_version'), '1.0.9');
    expect(controller.hasUpdate, isTrue, reason: 'el Perfil sigue mostrando el aviso');
  });

  test('un patch urgente (minimaRequerida) bloquea', () async {
    await publish(release('1.0.9', minimum: '1.0.9'));
    expect(controller.mustBlock, isTrue);
  });

  test('no bloquea mientras se guarda una visita; bloquea al terminar', () async {
    final guardado = Completer<void>();
    final visita = controller.protect(() => guardado.future);
    await publish(release('1.1.0'));
    expect(controller.isRequired, isTrue);
    expect(controller.mustBlock, isFalse);
    guardado.complete();
    await visita;
    expect(controller.mustBlock, isTrue);
  });

  test('flujo: sin permiso pide permiso; con permiso descarga y abre el instalador', () async {
    await publish(release('1.1.0'));
    await controller.prepare();
    expect(controller.onWifi, isFalse);
    expect(controller.apk!.abi, 'arm64-v8a');

    updater.canInstall = false;
    await controller.startUpdate();
    expect(controller.phase, UpdatePhase.permission);
    expect(updater.downloads, 0);

    updater.canInstall = true;
    await controller.startUpdate();
    await pumpEventQueue();
    expect(controller.phase, UpdatePhase.readyToInstall);
    expect(updater.installed.single, endsWith('a.apk'));
  });

  test('falla de descarga: queda en error con el motivo y se puede reintentar', () async {
    await publish(release('1.1.0'));
    updater.failWith = UpdateFailureKind.sinEspacio;
    await controller.startUpdate();
    expect(controller.phase, UpdatePhase.failed);
    expect(controller.failure, UpdateFailureKind.sinEspacio);
    updater.failWith = null;
    await controller.startUpdate();
    await pumpEventQueue();
    expect(controller.phase, UpdatePhase.readyToInstall);
  });

  test('reporta la versión instalada una sola vez por conductor y versión', () async {
    await controller.reportInstalledVersion('u1');
    await controller.reportInstalledVersion('u1');
    await controller.reportInstalledVersion('u2');
    expect(repo.reported, ['u1@1.0.8+2008', 'u2@1.0.8+2008']);
  });
}
