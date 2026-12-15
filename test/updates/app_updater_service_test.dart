import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quick_message/models/app_release.dart';
import 'package:quick_message/services/app_updater_service.dart';

void main() {
  late Directory tmp;
  final contenido = List<int>.generate(1000, (i) => i % 251);
  final apk = ApkAsset(
    abi: 'arm64-v8a',
    path: 'app_releases/1.1.0/QuickMessage-v1.1.0-arm64-v8a.apk',
    sha256: sha256.convert(contenido).toString(),
    bytes: contenido.length,
  );

  setUp(() => tmp = Directory.systemTemp.createTempSync('qm_update_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  AppUpdaterService servicio(MockClient client) =>
      AppUpdaterService(client: client, cacheDir: () async => tmp, bucket: 'bucket-qa');

  test('descarga completa, verifica el SHA-256 y usa la URL pública del bucket', () async {
    Uri? pedida;
    final s = servicio(MockClient.streaming((req, _) async {
      pedida = req.url;
      return http.StreamedResponse(Stream.value(contenido), 200, contentLength: contenido.length);
    }));
    final progresos = <double>[];
    final file = await s.download(apk, onProgress: (p) => progresos.add(p.fraction));
    expect(file.readAsBytesSync(), contenido);
    expect(file.path.endsWith('.apk'), isTrue);
    expect(pedida.toString(), contains('/v0/b/bucket-qa/o/app_releases%2F1.1.0%2F'));
    expect(progresos.last, 1.0);
    expect(await s.verifiedFile(apk), isNotNull);
  });

  test('si se cortó, reanuda pidiendo solo el resto (Range)', () async {
    final carpeta = Directory('${tmp.path}/actualizaciones')..createSync();
    File('${carpeta.path}/QuickMessage-v1.1.0-arm64-v8a.apk.part').writeAsBytesSync(contenido.sublist(0, 600));
    String? range;
    final s = servicio(MockClient.streaming((req, _) async {
      range = req.headers['Range'];
      return http.StreamedResponse(Stream.value(contenido.sublist(600)), 206);
    }));
    final file = await s.download(apk);
    expect(range, 'bytes=600-');
    expect(file.readAsBytesSync(), contenido);
  });

  test('si el servidor ignora el Range, empieza de cero', () async {
    final carpeta = Directory('${tmp.path}/actualizaciones')..createSync();
    File('${carpeta.path}/QuickMessage-v1.1.0-arm64-v8a.apk.part').writeAsBytesSync([9, 9, 9]);
    final s = servicio(MockClient.streaming((req, _) async => http.StreamedResponse(Stream.value(contenido), 200)));
    expect((await s.download(apk)).readAsBytesSync(), contenido);
  });

  test('archivo dañado: lo borra y lanza archivoDanado', () async {
    final s = servicio(MockClient.streaming((req, _) async => http.StreamedResponse(Stream.value([1, 2, 3]), 200)));
    await expectLater(
      s.download(apk),
      throwsA(isA<UpdateFailure>().having((e) => e.kind, 'kind', UpdateFailureKind.archivoDanado)),
    );
    expect(Directory('${tmp.path}/actualizaciones').listSync(), isEmpty);
  });

  test('error del servidor o de red: sinConexion y conserva lo descargado', () async {
    final s = servicio(MockClient.streaming((req, _) async => http.StreamedResponse(Stream.value([]), 503)));
    await expectLater(
      s.download(apk),
      throwsA(isA<UpdateFailure>().having((e) => e.kind, 'kind', UpdateFailureKind.sinConexion)),
    );
    final red = servicio(MockClient.streaming((req, _) async => throw const SocketException('sin red')));
    await expectLater(
      red.download(apk),
      throwsA(isA<UpdateFailure>().having((e) => e.kind, 'kind', UpdateFailureKind.sinConexion)),
    );
  });

  test('limpia descargas de otras versiones', () async {
    final carpeta = Directory('${tmp.path}/actualizaciones')..createSync();
    File('${carpeta.path}/QuickMessage-v1.0.9-arm64-v8a.apk').writeAsStringSync('viejo');
    File('${carpeta.path}/QuickMessage-v1.1.0-arm64-v8a.apk.part').writeAsStringSync('actual');
    await servicio(MockClient((_) async => http.Response('', 404))).cleanOthers(keep: apk);
    expect(carpeta.listSync().map((f) => f.uri.pathSegments.last), ['QuickMessage-v1.1.0-arm64-v8a.apk.part']);
  });
}
