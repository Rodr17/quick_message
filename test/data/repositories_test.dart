import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_message/data/delivery_repository.dart';
import 'package:quick_message/data/route_repository.dart';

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

      final plan = await RouteRepository(firestore: db).watchCurrentPlan('c1').first;

      expect(plan?.routeId, 'plan-actual');
    });

    test('devuelve null si el conductor no tiene plan vigente', () async {
      expect(await RouteRepository(firestore: db).watchCurrentPlan('sin-plan').first, isNull);
    });
  });

  test('RouteRepository.start activa la ruta y pasa las pendientes a enRuta en un lote', () async {
    await db.collection('driver_routes').doc('r1').set({'status': 'planned', 'driverId': 'c1'});
    await db.collection('deliveries').doc('d1').set({'status': 'pendiente'});
    await db.collection('deliveries').doc('d2').set({'status': 'pendiente'});

    await RouteRepository(firestore: db).start(routeId: 'r1', pendingDeliveryIds: ['d1', 'd2']);

    expect((await db.collection('driver_routes').doc('r1').get()).data()!['status'], 'active');
    expect((await db.collection('deliveries').doc('d1').get()).data()!['status'], 'enRuta');
    expect((await db.collection('deliveries').doc('d2').get()).data()!['status'], 'enRuta');
  });
}
