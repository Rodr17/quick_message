import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/delivery.dart';
import '../models/driver_route.dart';
import '../services/analytics_service.dart';
import '../utils/firestore_client.dart';

/// La entrega ya no está disponible (otro conductor la aceptó o se reasignó).
class DeliveryUnavailableException implements Exception {
  const DeliveryUnavailableException();
  String get message => 'Esta entrega ya no está disponible: otro conductor la aceptó.';
}

/// Se intentó registrar una visita sin estar conectado a un recorrido que la
/// incluya ("Iniciar navegación" es conectarse).
class RegistroSinConexionException implements Exception {
  const RegistroSinConexionException();
  static const message = 'Inicia navegación para registrar visitas';
  @override
  String toString() => message;
}

/// Acceso a `deliveries`. Las transiciones de estado que hace aquí son las
/// mismas que permiten las reglas de Firestore (ver firestore.rules).
class DeliveryRepository {
  DeliveryRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirestoreClient.instance;

  final FirebaseFirestore _db;

  static const activeStatuses = ['pendiente', 'enRuta'];

  CollectionReference<Map<String, dynamic>> get _collection => _db.collection('deliveries');

  static List<Delivery> _toList(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      snapshot.docs.map(Delivery.fromFirestore).toList();

  /// Entregas sin conductor (`disponible`).
  Stream<List<Delivery>> watchAvailable() =>
      _collection.where('status', isEqualTo: DeliveryStatus.disponible.name).snapshots().map(_toList);

  /// Entregas del conductor por hacer (`pendiente` o `enRuta`).
  Stream<List<Delivery>> watchActiveForDriver(String driverId) => _collection
      .where('driverId', isEqualTo: driverId)
      .where('status', whereIn: activeStatuses)
      .snapshots()
      .map(_toList);

  Stream<List<Delivery>> watchCompletedForDriver(String driverId) => _collection
      .where('driverId', isEqualTo: driverId)
      .where('status', isEqualTo: DeliveryStatus.entregada.name)
      .orderBy('completedAt', descending: true)
      .snapshots()
      .map(_toList);

  /// Todas las entregas del conductor, la más reciente primero (historial).
  Stream<List<Delivery>> watchAllForDriver(String driverId) =>
      _collection.where('driverId', isEqualTo: driverId).snapshots().map((snapshot) {
        final deliveries = _toList(snapshot)
          ..sort((a, b) => (b.completedAt ?? b.createdAt).compareTo(a.completedAt ?? a.createdAt));
        return deliveries;
      });

  Future<Delivery?> getById(String id) async {
    final doc = await _collection.doc(id).get();
    return doc.exists ? Delivery.fromFirestore(doc) : null;
  }

  /// Lee varias entregas en paralelo; las que no existen se omiten.
  Future<Map<String, Delivery>> getByIds(Iterable<String> ids) async {
    final docs = await Future.wait(ids.map((id) => _collection.doc(id).get()));
    return {for (final doc in docs.where((d) => d.exists)) doc.id: Delivery.fromFirestore(doc)};
  }

  /// `disponible → pendiente` en una transacción. Lanza
  /// [DeliveryUnavailableException] si otro conductor la tomó antes.
  Future<void> accept({required String deliveryId, required String driverId}) async {
    final ref = _collection.doc(deliveryId);
    await _db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      if (!snapshot.exists || snapshot.data()?['status'] != DeliveryStatus.disponible.name) {
        throw const DeliveryUnavailableException();
      }
      tx.update(ref, {
        'status': DeliveryStatus.pendiente.name,
        'driverId': driverId,
        'acceptedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Un recorrido permite registrar visitas si es del conductor, contiene la
  /// entrega y está conectado (`active`), o en pausa por falta de señal
  /// (`sin_senal`): una visita guardada sin red se envía al recuperarla, antes
  /// de que el teléfono reconecte, y no debe perderse. Lo mismo exigen las
  /// reglas de Firestore.
  static bool recorridoPermiteRegistrar(Map<String, dynamic>? ruta, {required String deliveryId, required String driverId}) {
    if (ruta == null || ruta['driverId'] != driverId) return false;
    final ids = ruta['deliveryIds'];
    if (ids is! List || !ids.contains(deliveryId)) return false;
    final status = ruta['status'];
    return status == RouteStatus.active.name ||
        (status == RouteStatus.paused.name && ruta['pauseReason'] == PauseReason.sinSenal.value);
  }

  /// `pendiente|enRuta → entregada` con los datos de la visita, solo si la
  /// entrega pertenece al recorrido conectado (ver [recorridoPermiteRegistrar]).
  ///
  /// Sin transacción a propósito: sin red, las lecturas salen de la caché y la
  /// escritura queda en cola (una transacción fallaría y se perdería la visita).
  Future<void> complete(
    String deliveryId,
    DeliveryCompletion completion, {
    required String routeId,
    required String driverId,
  }) async {
    final trace = await AnalyticsService.instance.startTrace('complete_delivery');
    try {
      final ruta = (await _db.collection('driver_routes').doc(routeId).get()).data();
      final entrega = (await _collection.doc(deliveryId).get()).data();
      final estado = entrega?['status'];
      if (!recorridoPermiteRegistrar(ruta, deliveryId: deliveryId, driverId: driverId) ||
          entrega?['driverId'] != driverId ||
          entrega?['routeId'] != routeId ||
          !activeStatuses.contains(estado)) {
        throw const RegistroSinConexionException();
      }
      await _collection.doc(deliveryId).update({
        'status': DeliveryStatus.entregada.name,
        'completedAt': FieldValue.serverTimestamp(),
        'completion': completion.toMap(),
      });
    } finally {
      await trace?.stop();
    }
  }
}
