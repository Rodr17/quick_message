import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:quick_message/data/delivery_repository.dart';
import 'package:quick_message/data/payment_repository.dart';
import 'package:quick_message/data/route_repository.dart';
import 'package:quick_message/models/delivery.dart';
import 'package:quick_message/models/driver_route.dart';
import 'package:quick_message/providers/delivery_provider.dart';
import 'package:quick_message/services/location_service.dart';
import 'package:quick_message/services/route_planning_service.dart';
import 'package:quick_message/services/tracking_service.dart';

const conductor = 'c1';

Position posicion(double lat, double lng, {double speed = 0, double accuracy = 6}) => Position(
  latitude: lat,
  longitude: lng,
  timestamp: DateTime(2026, 12, 17),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 90,
  headingAccuracy: 0,
  speed: speed,
  speedAccuracy: 0,
);

/// GPS simulado: las posiciones se empujan a mano.
class GpsFalso extends LocationService {
  final gps = StreamController<Position>.broadcast();
  int streamsAbiertos = 0;
  Position? posicionVisita = posicion(25.6701, -100.3001, accuracy: 9);

  @override
  Stream<Position> getTrackingStream() {
    streamsAbiertos++;
    return gps.stream;
  }

  @override
  Future<Position?> getPositionForVisit() async => posicionVisita;

  @override
  Future<void> requestNotificationPermission() async {}
}

/// Reloj controlable para la política de envío.
class Reloj {
  DateTime ahora = DateTime(2026, 12, 17, 9);
  void avanzar(int segundos) => ahora = ahora.add(Duration(seconds: segundos));
}

Map<String, dynamic> entrega(String status, {String? routeId}) => {
  'debtorName': 'Deudor QA',
  'address': 'Calle 1',
  'latitude': 25.67,
  'longitude': -100.30,
  'priority': 'media',
  'deliveryType': 'visita',
  'payment': 10.0,
  'status': status,
  'driverId': conductor,
  'routeId': ?routeId,
  'createdAt': Timestamp.fromDate(DateTime(2026, 12, 15)),
};

Map<String, dynamic> ruta(String status, {String? pauseReason, List<String> ids = const ['d1', 'd2']}) => {
  'driverId': conductor,
  'deliveryIds': ids,
  'status': status,
  'pauseReason': ?pauseReason,
  'version': 2,
  'createdAt': Timestamp.fromDate(DateTime(2026, 12, 17, 8)),
  'totalDistance': 0,
  'estimatedTime': 0,
};

DeliveryCompletion visita() => DeliveryCompletion(
  attendedBy: 'Ana',
  phoneNumber: '8111111111',
  notes: '',
  qrScanned: 'QA-1',
  visitResult: VisitResult(mainResult: 'SI VIVE'),
);

void main() {
  late FakeFirebaseFirestore db;
  late GpsFalso gps;
  late Reloj reloj;
  late TrackingService tracking;
  late DeliveryProvider provider;
  // La batería se puede cambiar por prueba (p. ej. para retrasar un envío).
  late Future<EstadoBateria?> Function() bateria;

  setUp(() async {
    bateria = () async => (nivel: 55, cargando: false);
    db = FakeFirebaseFirestore();
    gps = GpsFalso();
    reloj = Reloj();
    tracking = TrackingService(
      firestore: db,
      location: gps,
      leerBateria: () => bateria(),
      leerVersionApp: () async => '1.4.0',
      reloj: () => reloj.ahora,
    );
    provider = DeliveryProvider(
      deliveries: DeliveryRepository(firestore: db),
      routes: RouteRepository(firestore: db),
      payments: PaymentRepository(firestore: db),
      tracking: tracking,
      location: gps,
      planning: RoutePlanningService(),
    );
    await db.collection('deliveries').doc('d1').set(entrega('pendiente', routeId: 'r1'));
    await db.collection('deliveries').doc('d2').set(entrega('pendiente', routeId: 'r1'));
    await db.collection('driver_routes').doc('r1').set(ruta('planned'));
  });

  tearDown(() async {
    await tracking.stopTracking();
    await gps.gps.close();
  });

  Future<DriverRoute> conectar() async {
    provider.listenToPendingDeliveries(conductor);
    provider.listenToCurrentPlan(conductor);
    await pumpEventQueue();
    final plan = provider.currentPlan!;
    expect(await provider.connectRoute(plan, conductor), isTrue);
    await pumpEventQueue();
    return plan;
  }

  Future<Map<String, dynamic>> leer(String ruta) async => (await db.doc(ruta).get()).data() ?? {};

  group('registrar la visita exige estar conectado', () {
    test('sin "Iniciar navegación" no escribe nada y avisa', () async {
      provider.listenToPendingDeliveries(conductor);
      await pumpEventQueue();

      expect(await provider.completeDelivery('d1', visita()), isFalse);
      expect(provider.errorMessage, 'Inicia navegación para registrar visitas');
      expect((await leer('deliveries/d1'))['status'], 'pendiente');
      expect((await db.collection('payments').get()).docs, isEmpty);
    });

    test('conectado registra y guarda completion.captura', () async {
      await conectar();

      expect(await provider.completeDelivery('d1', visita()), isTrue);

      final d1 = await leer('deliveries/d1');
      expect(d1['status'], 'entregada');
      final captura = (d1['completion'] as Map)['captura'] as Map;
      expect(captura['lat'], 25.6701);
      expect(captura['lng'], -100.3001);
      expect(captura['accuracy'], 9);
      expect(captura['capturedAt'], isA<Timestamp>());
      // 25.6701,-100.3001 → 25.67,-100.30: ~15 m en línea recta.
      expect(captura['distanciaDomicilioMetros'], inInclusiveRange(10, 20));
    });

    test('sin GPS la visita se registra igual, sin captura', () async {
      await conectar();
      gps.posicionVisita = null;

      expect(await provider.completeDelivery('d1', visita()), isTrue);
      expect((await leer('deliveries/d1'))['completion'], isNot(contains('captura')));
    });

    test('después de "Desconectarme" ya no puede registrar', () async {
      await conectar();
      await provider.disconnectRoute(PauseReason.conductor);

      expect(await provider.completeDelivery('d1', visita()), isFalse);
      expect((await leer('driver_routes/r1'))['status'], 'paused');
      expect((await leer('driver_routes/r1'))['pauseReason'], 'conductor');
      final t = await leer('driver_tracking/$conductor');
      expect(t['connected'], isFalse, reason: 'Desconectarme ya no borra driver_tracking: lo cierra');
      expect(t['timestamp'], isNotNull);
    });
  });

  group('DeliveryRepository.complete (defensa en profundidad)', () {
    Future<void> completar(String ruta) =>
        DeliveryRepository(firestore: db).complete('d1', visita(), routeId: ruta, driverId: conductor);

    test('rechaza un recorrido pausado por el conductor, completado, ajeno o que no incluye la entrega', () async {
      for (final datos in [
        ruta('paused', pauseReason: 'conductor'),
        ruta('completed'),
        {...ruta('active'), 'driverId': 'otro'},
        ruta('active', ids: ['d2']),
      ]) {
        await db.collection('driver_routes').doc('r1').set(datos);
        await expectLater(completar('r1'), throwsA(isA<RegistroSinConexionException>()), reason: '$datos');
      }
      expect((await leer('deliveries/d1'))['status'], 'pendiente');
    });

    test('acepta active y paused por sin_senal (visita guardada sin red)', () async {
      await db.collection('driver_routes').doc('r1').set(ruta('paused', pauseReason: 'sin_senal'));
      await completar('r1');
      expect((await leer('deliveries/d1'))['status'], 'entregada');
    });

    test('rechaza si la entrega pertenece a otro recorrido', () async {
      await db.collection('driver_routes').doc('r2').set(ruta('active'));
      await expectLater(completar('r2'), throwsA(isA<RegistroSinConexionException>()));
    });
  });

  group('driver_tracking', () {
    test('conservar el contrato y agregar avance, batería, versión y última visita', () async {
      await conectar();
      gps.gps.add(posicion(25.6705, -100.3005, speed: 6));
      await pumpEventQueue();
      reloj.avanzar(30);
      expect(await provider.completeDelivery('d1', visita()), isTrue);
      await pumpEventQueue();

      final t = await leer('driver_tracking/$conductor');
      // contrato que lee el panel
      expect(t['routeId'], 'r1');
      expect(t['latitude'], 25.6705);
      expect(t['longitude'], -100.3005);
      expect(t['heading'], 90);
      expect(t['speed'], 6);
      expect(t['accuracy'], 6);
      expect(t['status'], 'en_route');
      expect(t['timestamp'], isNotNull);
      expect(t['lastUpdated'], endsWith('Z'));
      // campos nuevos (fase 2)
      expect(t['routeStatus'], 'active');
      expect(t['progress'], {'visited': 1, 'total': 2});
      expect(t['nextDeliveryId'], 'd2');
      expect(t['battery'], 55);
      expect(t['appVersion'], '1.4.0');
      expect(t['lastVisitAt'], isA<Timestamp>());
      expect(t['connected'], isTrue, reason: 'toda escritura normal lleva connected: true');
    });

    test('detenido no escribe en cada posición del GPS; en movimiento sí cada 10 s', () async {
      await conectar();
      final escrituras = <String?>[];
      final sub = db.doc('driver_tracking/$conductor').snapshots().listen((s) => escrituras.add(s.data()?['lastUpdated']));
      await pumpEventQueue();
      // La primera posición del GPS sí se escribe (el documento aún no tiene coordenadas).
      reloj.avanzar(5);
      gps.gps.add(posicion(25.6701, -100.3001));
      await pumpEventQueue();
      expect(escrituras.last, isNotNull);
      escrituras.clear();

      // Detenido: 4 posiciones en 20 s, sin moverse → ninguna escritura.
      for (var i = 0; i < 4; i++) {
        reloj.avanzar(5);
        gps.gps.add(posicion(25.6701, -100.3001));
        await pumpEventQueue();
      }
      expect(escrituras, isEmpty);

      // En movimiento: a los 10 s o más del último envío, sí.
      reloj.avanzar(10);
      gps.gps.add(posicion(25.6702, -100.3001, speed: 5));
      await pumpEventQueue();
      expect(escrituras, hasLength(1));
      await sub.cancel();
    });

    test('reconectar el mismo recorrido (sin_senal) no reinicia el GPS ni el servicio', () async {
      final plan = await conectar();
      expect(gps.streamsAbiertos, 1);
      await db.collection('driver_routes').doc('r1').update({'status': 'paused', 'pauseReason': 'sin_senal'});
      await pumpEventQueue();
      expect(await provider.connectRoute(plan, conductor), isTrue);
      expect(gps.streamsAbiertos, 1);
    });
  });

  group('driver_tracking al desconectarse (1.5.0: se cierra, no se borra)', () {
    /// Conecta y envía una posición en movimiento; devuelve la hora del envío.
    Future<DateTime> conectarYMoverse() async {
      await conectar();
      reloj.avanzar(5);
      gps.gps.add(posicion(25.6705, -100.3005, speed: 6));
      await pumpEventQueue();
      expect((await leer('driver_tracking/$conductor'))['speed'], 6);
      return reloj.ahora;
    }

    test('"Desconectarme" deja el documento de cierre con la última posición', () async {
      final enviadaEn = await conectarYMoverse();
      reloj.avanzar(40);
      await provider.disconnectRoute(PauseReason.conductor);

      final t = await leer('driver_tracking/$conductor');
      expect(t['connected'], isFalse);
      expect(t['routeStatus'], 'paused');
      expect(t['disconnectReason'], 'conductor');
      expect(t['disconnectedAt'], isNotNull);
      expect(t['timestamp'], isNotNull);
      expect(t['lastPositionAt'], Timestamp.fromDate(enviadaEn));
      expect(t, isNot(contains('speed')));
      expect(t, isNot(contains('heading')));
      // Se conserva la última posición conocida y sus datos.
      expect(t['latitude'], 25.6705);
      expect(t['longitude'], -100.3005);
      expect(t['routeId'], 'r1');
      expect(t['battery'], 55);
      expect(t['appVersion'], '1.4.0');
      expect(tracking.isTrackingActive, isFalse);
    });

    test('cerrar sesión lo cierra con cierre_sesion (antes del signOut)', () async {
      await conectarYMoverse();
      await provider.resetForSignOut();

      final t = await leer('driver_tracking/$conductor');
      expect(t['connected'], isFalse);
      expect(t['routeStatus'], 'paused');
      expect(t['disconnectReason'], 'cierre_sesion');
      expect((await leer('driver_routes/r1'))['pauseReason'], 'cierre_sesion');
    });

    test('terminar el recorrido lo cierra como completed', () async {
      await conectarYMoverse();
      await provider.finishRoute('r1', conductor);

      final t = await leer('driver_tracking/$conductor');
      expect(t['connected'], isFalse);
      expect(t['routeStatus'], 'completed');
      expect(t['disconnectReason'], 'completado');
      expect(t['status'], 'completed', reason: 'contrato del panel');
      expect(t['latitude'], 25.6705);
    });

    test('reconectar reabre: connected true y sin los datos de la desconexión', () async {
      await conectarYMoverse();
      await provider.disconnectRoute(PauseReason.conductor);
      final pausado = (await provider.loadRoute('r1'))!;
      expect(pausado.status, RouteStatus.paused);

      expect(await provider.connectRoute(pausado, conductor), isTrue);
      await pumpEventQueue();

      final t = await leer('driver_tracking/$conductor');
      expect(t['connected'], isTrue);
      expect(t['routeStatus'], 'active');
      expect(t['status'], 'en_route');
      expect(t, isNot(contains('disconnectedAt')));
      expect(t, isNot(contains('disconnectReason')));
      expect(t, isNot(contains('lastPositionAt')));
    });

    test('un envío que estaba en curso al cerrar no reabre el documento', () async {
      await conectarYMoverse();
      // El siguiente envío se queda esperando la lectura de batería.
      final lectura = Completer<EstadoBateria?>();
      bateria = () => lectura.future;
      reloj.avanzar(61); // fuerza a volver a leer la batería
      gps.gps.add(posicion(25.6710, -100.3010, speed: 6));
      await pumpEventQueue();

      await provider.disconnectRoute(PauseReason.conductor);
      lectura.complete((nivel: 50, cargando: false));
      await pumpEventQueue();

      final t = await leer('driver_tracking/$conductor');
      expect(t['connected'], isFalse);
      expect(t['latitude'], 25.6705, reason: 'la posición en curso no se escribió');
    });
  });
}
