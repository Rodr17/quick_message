import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_message/data/delivery_repository.dart';
import 'package:quick_message/data/route_repository.dart';
import 'package:quick_message/models/driver_route.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  group('DeliveryRepository.accept', () {
    test('toma una entrega disponible y la asigna al conductor', () async {
      await db.collection('deliveries').doc('d1').set({'status': 'disponible', 'debtorName': 'A'});

      await DeliveryRepository(firestore: db).accept(deliveryId: 'd1', driverId: 'conductor-1');

      final data = (await db.collection('deliveries').doc('d1').get()).data()!;
      expect(data['status'], 'pendiente');
      expect(data['driverId'], 'conductor-1');
      expect(data['acceptedAt'], isNotNull);
    });

    test('rechaza con DeliveryUnavailableException si otro ya la aceptó', () async {
      await db.collection('deliveries').doc('d1').set({'status': 'pendiente', 'driverId': 'otro'});

      expect(
        () => DeliveryRepository(firestore: db).accept(deliveryId: 'd1', driverId: 'conductor-1'),
        throwsA(isA<DeliveryUnavailableException>()),
      );
    });

    test('rechaza si la entrega no existe', () {
      expect(
        () => DeliveryRepository(firestore: db).accept(deliveryId: 'no-existe', driverId: 'c'),
        throwsA(isA<DeliveryUnavailableException>()),
      );
    });
  });

  group('RouteRepository.watchCurrentPlan', () {
    Map<String, dynamic> ruta({required int version, required String status, required DateTime creada}) => {
      'driverId': 'c1',
      'deliveryIds': ['d1'],
      'status': status,
      'version': version,
      'createdAt': Timestamp.fromDate(creada),
      'totalDistance': 0,
      'estimatedTime': 0,
    };

    test('elige el plan del servidor más reciente e ignora los de la app vieja y los reemplazados', () async {
      final rutas = db.collection('driver_routes');
      await rutas.doc('vieja-app').set(ruta(version: 1, status: 'planned', creada: DateTime(2026, 12, 5, 12)));
      await rutas.doc('plan-anterior').set(ruta(version: 2, status: 'planned', creada: DateTime(2026, 12, 5, 9)));
      await rutas.doc('plan-actual').set(ruta(version: 2, status: 'active', creada: DateTime(2026, 12, 5, 10)));
      await rutas.doc('reemplazada').set(ruta(version: 2, status: 'reemplazada', creada: DateTime(2026, 12, 5, 11)));
      await rutas.doc('abandonada').set(ruta(version: 2, status: 'abandoned', creada: DateTime(2026, 12, 5, 13)));

      final plan = await RouteRepository(firestore: db).watchCurrentPlan('c1').first;

      expect(plan?.routeId, 'plan-actual');
    });

    test('devuelve null si el conductor no tiene plan vigente', () async {
      expect(await RouteRepository(firestore: db).watchCurrentPlan('sin-plan').first, isNull);
    });
  });

  group('RouteRepository: conectar / desconectar', () {
    Future<Map<String, dynamic>> ruta() async => (await db.collection('driver_routes').doc('r1').get()).data()!;
    Future<String> estadoEntrega(String id) async => (await db.collection('deliveries').doc(id).get()).data()!['status'];

    setUp(() async {
      await db.collection('driver_routes').doc('r1').set({'status': 'planned', 'driverId': 'c1'});
      await db.collection('deliveries').doc('d1').set({'status': 'pendiente', 'routeId': 'r1', 'routeOrder': 1});
      await db.collection('deliveries').doc('d2').set({'status': 'pendiente', 'routeId': 'r1', 'routeOrder': 2});
    });

    test('la primera conexión pone active, startedAt y las entregas en enRuta, con evento', () async {
      await RouteRepository(firestore: db).activate(routeId: 'r1', firstStart: true, pendingDeliveryIds: ['d1', 'd2']);

      final r = await ruta();
      expect(r['status'], 'active');
      expect(r['startedAt'], isNotNull);
      expect(r['resumedAt'], isNull);
      expect((r['events'] as List).single['tipo'], 'iniciado');
      expect(await estadoEntrega('d1'), 'enRuta');
      expect(await estadoEntrega('d2'), 'enRuta');
    });

    test('pausar deja paused con motivo y regresa las entregas a pendiente conservando la ruta', () async {
      final repo = RouteRepository(firestore: db);
      await repo.activate(routeId: 'r1', firstStart: true, pendingDeliveryIds: ['d1', 'd2']);
      await repo.pause(routeId: 'r1', reason: PauseReason.conductor, enRouteDeliveryIds: ['d1', 'd2']);

      final r = await ruta();
      expect(r['status'], 'paused');
      expect(r['pauseReason'], 'conductor');
      expect(r['pausedAt'], isNotNull);
      expect(await estadoEntrega('d1'), 'pendiente');
      final d1 = (await db.collection('deliveries').doc('d1').get()).data()!;
      expect(d1['routeId'], 'r1');
      expect(d1['routeOrder'], 1);
      expect((r['events'] as List).map((e) => e['tipo']), ['iniciado', 'pausado']);
    });

    test('continuar no cambia startedAt: marca resumedAt y quita el motivo de pausa', () async {
      final repo = RouteRepository(firestore: db);
      await repo.activate(routeId: 'r1', firstStart: true, pendingDeliveryIds: ['d1']);
      final inicio = (await ruta())['startedAt'];
      await repo.pause(routeId: 'r1', reason: PauseReason.sinSenal, enRouteDeliveryIds: ['d1']);
      await repo.activate(routeId: 'r1', firstStart: false, pendingDeliveryIds: ['d1']);

      final r = await ruta();
      expect(r['status'], 'active');
      expect(r['startedAt'], inicio);
      expect(r['resumedAt'], isNotNull);
      expect(r.containsKey('pauseReason'), isFalse);
      expect(await estadoEntrega('d1'), 'enRuta');
    });

    test('completar deja completed con completedAt y evento', () async {
      final repo = RouteRepository(firestore: db);
      await repo.activate(routeId: 'r1', firstStart: true, pendingDeliveryIds: const []);
      await repo.complete('r1');

      final r = await ruta();
      expect(r['status'], 'completed');
      expect(r['completedAt'], isNotNull);
      expect((r['events'] as List).last['tipo'], 'completado');
    });
  });

  group('RouteStatus.parse', () {
    test('reconoce los estados conocidos', () {
      expect(RouteStatus.parse('paused'), RouteStatus.paused);
      expect(RouteStatus.parse('reemplazada'), RouteStatus.reemplazada);
    });

    test('un valor desconocido no se trata como plan vigente', () {
      expect(RouteStatus.parse('abandoned'), RouteStatus.unknown);
      expect(RouteStatus.parse(null).isOpen, isFalse);
      expect(RouteStatus.paused.isOpen, isTrue);
    });
  });
}
