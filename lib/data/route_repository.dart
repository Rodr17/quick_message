import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/delivery.dart';
import '../models/driver_route.dart';
import '../utils/firestore_client.dart';

/// Acceso a `driver_routes`. Los planes (versión 2) los crea la Cloud Function
/// `planificarRuta`; la app solo los lee, los inicia y registra el avance.
class RouteRepository {
  RouteRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirestoreClient.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _routes => _db.collection('driver_routes');

  /// Plan vigente (planned/active/paused, versión del servidor) más reciente, o null.
  Stream<DriverRoute?> watchCurrentPlan(String driverId) => _routes
      .where('driverId', isEqualTo: driverId)
      .where('status', whereIn: [RouteStatus.planned.name, RouteStatus.active.name, RouteStatus.paused.name])
      .snapshots()
      .map((snapshot) {
        final plans = snapshot.docs.map(DriverRoute.fromFirestore).where((r) => r.isServerPlan).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return plans.isEmpty ? null : plans.first;
      });

  Future<DriverRoute?> getById(String routeId) async {
    final doc = await _routes.doc(routeId).get();
    return doc.exists ? DriverRoute.fromFirestore(doc) : null;
  }

  /// Evento de la bitácora `events` del recorrido. Firestore no admite la
  /// hora del servidor dentro de arreglos: se usa la del teléfono, y las horas
  /// oficiales quedan en `startedAt`/`pausedAt`/`resumedAt`.
  static Map<String, Object?> _event(String type, {String? reason}) => {
    'tipo': type,
    'en': Timestamp.now(),
    'motivo': ?reason,
    'origen': 'app',
  };

  /// Conecta el recorrido (botón "Iniciar navegación" / "Continuar recorrido"):
  /// `active`, `startedAt` solo la primera vez (si no, `resumedAt`) y las
  /// entregas restantes de `pendiente` a `enRuta`, en un solo lote.
  Future<void> activate({
    required String routeId,
    required bool firstStart,
    required Iterable<String> pendingDeliveryIds,
  }) async {
    final batch = _db.batch()
      ..update(_routes.doc(routeId), {
        'status': RouteStatus.active.name,
        if (firstStart) 'startedAt': FieldValue.serverTimestamp() else 'resumedAt': FieldValue.serverTimestamp(),
        'lastActivityAt': FieldValue.serverTimestamp(),
        'pauseReason': FieldValue.delete(),
        'events': FieldValue.arrayUnion([_event(firstStart ? 'iniciado' : 'reanudado')]),
      });
    for (final id in pendingDeliveryIds) {
      batch.update(_db.collection('deliveries').doc(id), {'status': DeliveryStatus.enRuta.name});
    }
    await batch.commit();
  }

  /// Desconecta el recorrido: `paused` con motivo y las entregas que seguían
  /// `enRuta` regresan a `pendiente` (conservan `routeId`/`routeOrder` para
  /// continuar sin recalcular), en un solo lote.
  Future<void> pause({
    required String routeId,
    required PauseReason reason,
    required Iterable<String> enRouteDeliveryIds,
  }) async {
    final batch = _db.batch()
      ..update(_routes.doc(routeId), {
        'status': RouteStatus.paused.name,
        'pausedAt': FieldValue.serverTimestamp(),
        'pauseReason': reason.value,
        'lastActivityAt': FieldValue.serverTimestamp(),
        'events': FieldValue.arrayUnion([_event('pausado', reason: reason.value)]),
      });
    for (final id in enRouteDeliveryIds) {
      batch.update(_db.collection('deliveries').doc(id), {'status': DeliveryStatus.pendiente.name});
    }
    await batch.commit();
  }

  /// Índice de la siguiente parada (lo lee el panel en "Rutas en vivo").
  Future<void> saveProgress(String routeId, int currentDeliveryIndex) => _routes.doc(routeId).update({
    'currentDeliveryIndex': currentDeliveryIndex,
    'lastActivityAt': FieldValue.serverTimestamp(),
  });

  Future<void> complete(String routeId) => _routes.doc(routeId).update({
    'status': RouteStatus.completed.name,
    'completedAt': FieldValue.serverTimestamp(),
    'lastActivityAt': FieldValue.serverTimestamp(),
    'events': FieldValue.arrayUnion([_event('completado')]),
  });
}
