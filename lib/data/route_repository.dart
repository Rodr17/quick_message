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

  /// Plan vigente (planned/active, versión del servidor) más reciente, o null.
  Stream<DriverRoute?> watchCurrentPlan(String driverId) => _routes
      .where('driverId', isEqualTo: driverId)
      .where('status', whereIn: [RouteStatus.planned.name, RouteStatus.active.name])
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

  /// Marca la ruta activa y pasa sus entregas `pendiente` a `enRuta`, en una
  /// sola escritura agrupada.
  Future<void> start({required String routeId, required Iterable<String> pendingDeliveryIds}) async {
    final batch = _db.batch()
      ..update(_routes.doc(routeId), {
        'status': RouteStatus.active.name,
        'startedAt': FieldValue.serverTimestamp(),
      });
    for (final id in pendingDeliveryIds) {
      batch.update(_db.collection('deliveries').doc(id), {'status': DeliveryStatus.enRuta.name});
    }
    await batch.commit();
  }

  /// Índice de la siguiente parada (lo lee el panel en "Rutas en vivo").
  Future<void> saveProgress(String routeId, int currentDeliveryIndex) =>
      _routes.doc(routeId).update({'currentDeliveryIndex': currentDeliveryIndex});

  Future<void> complete(String routeId) => _routes.doc(routeId).update({
    'status': RouteStatus.completed.name,
    'completedAt': FieldValue.serverTimestamp(),
  });
}
