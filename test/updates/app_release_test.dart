import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_message/data/update_repository.dart';
import 'package:quick_message/models/app_release.dart';

AppRelease release(String version, {String? minimum, List<ReleaseNotes> notes = const []}) => AppRelease(
  version: SemVer.tryParse(version)!,
  build: 1,
  minimumRequired: SemVer.tryParse(minimum),
  notes: notes,
  apks: const {},
);

SemVer v(String s) => SemVer.tryParse(s)!;

void main() {
  group('SemVer', () {
    test('lee versionName con sufijos y build', () {
      expect(SemVer.tryParse('1.0.8'), v('1.0.8'));
      expect(SemVer.tryParse('1.0.8-dev'), v('1.0.8'));
      expect(SemVer.tryParse('v1.2.3+2009'), v('1.2.3'));
      expect(SemVer.tryParse('abc'), isNull);
      expect(SemVer.tryParse(null), isNull);
    });

    test('compara por major, minor y patch (no como texto)', () {
      expect(v('1.0.10') > v('1.0.9'), isTrue);
      expect(v('1.10.0') > v('1.9.5'), isTrue);
      expect(v('2.0.0') > v('1.99.99'), isTrue);
      expect(v('1.0.8') < v('1.0.8'), isFalse);
    });
  });

  group('regla de negocio: major/minor obligatorias, patch opcional', () {
    test('minor y major bloquean', () {
      expect(requirementFor(v('1.0.8'), release('1.1.0')), UpdateRequirement.required);
      expect(requirementFor(v('1.0.8'), release('2.0.0')), UpdateRequirement.required);
      expect(requirementFor(v('1.0.8'), release('1.1.3')), UpdateRequirement.required);
    });

    test('patch es opcional', () {
      expect(requirementFor(v('1.1.0'), release('1.1.3')), UpdateRequirement.optional);
    });

    test('patch urgente (minimaRequerida) bloquea', () {
      expect(requirementFor(v('1.1.0'), release('1.1.1', minimum: '1.1.1')), UpdateRequirement.required);
      expect(requirementFor(v('1.1.1'), release('1.1.2', minimum: '1.1.1')), UpdateRequirement.optional);
    });

    test('al día, más nueva que la publicada o sin documento: nada', () {
      expect(requirementFor(v('1.1.0'), release('1.1.0')), UpdateRequirement.none);
      expect(requirementFor(v('1.2.0'), release('1.1.0', minimum: '1.1.0')), UpdateRequirement.none);
      expect(requirementFor(v('1.1.0'), null), UpdateRequirement.none);
    });
  });

  group('"Qué hay de nuevo"', () {
    final r = release('1.2.0', notes: [
      ReleaseNotes(version: v('1.0.9'), changes: ['viejo']),
      ReleaseNotes(version: v('1.1.0'), changes: ['b1', 'b2']),
      ReleaseNotes(version: v('1.2.0'), changes: ['c1', 'c2', 'c3', 'c4']),
    ]);

    test('solo lo de las versiones que faltan, lo más nuevo primero, máx. 5', () {
      expect(r.changesSince(v('1.0.9')), ['c1', 'c2', 'c3', 'c4', 'b1']);
      expect(r.changesSince(v('1.1.0')), ['c1', 'c2', 'c3', 'c4']);
      expect(r.changesSince(v('1.2.0')), isEmpty);
    });
  });

  group('documento config/app_version', () {
    test('se lee completo y elige el APK del procesador', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('config').doc('app_version').set({
        'version': '1.1.0',
        'build': 9,
        'minimaRequerida': '1.1.0',
        'novedades': [
          {'version': '1.1.0', 'cambios': ['Actualizaciones automáticas', ' ']},
        ],
        'apks': {
          'arm64-v8a': {'ruta': 'app_releases/1.1.0/a.apk', 'sha256': 'ABC', 'bytes': 51000000},
          'armeabi-v7a': {'ruta': 'app_releases/1.1.0/b.apk', 'sha256': 'def', 'bytes': 43000000},
          'roto': {'ruta': 'x'},
        },
      });
      final r = (await UpdateRepository(firestore: db).watchLatest().first)!;
      expect(r.version, v('1.1.0'));
      expect(r.minimumRequired, v('1.1.0'));
      expect(r.notes.single.changes, ['Actualizaciones automáticas']);
      expect(r.apks.keys, unorderedEquals(['arm64-v8a', 'armeabi-v7a']));
      expect(r.apkFor(['arm64-v8a', 'armeabi-v7a'])!.sha256, 'abc');
      expect(r.apkFor(['armeabi-v7a'])!.path, 'app_releases/1.1.0/b.apk');
      expect(r.apkFor(['x86_64']), isNull);
    });

    test('sin documento o con versión inválida: null (la app sigue usable)', () async {
      final db = FakeFirebaseFirestore();
      expect(await UpdateRepository(firestore: db).watchLatest().first, isNull);
      await db.collection('config').doc('app_version').set({'version': 'nueva'});
      expect(await UpdateRepository(firestore: db).watchLatest().first, isNull);
    });

    test('reporta la versión instalada en el perfil', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('u1').set({'name': 'QA'});
      await UpdateRepository(firestore: db).reportInstalledVersion(uid: 'u1', version: v('1.1.0'), build: 9);
      final data = (await db.collection('users').doc('u1').get()).data()!;
      expect(data['appVersion'], '1.1.0');
      expect(data['appBuild'], 9);
      expect(data['name'], 'QA');
    });
  });
}
