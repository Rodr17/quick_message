import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/delivery.dart';
import '../models/payment.dart';
import '../services/analytics_service.dart';
import '../utils/firestore_client.dart';

/// Acceso a `payments`. Pendiente de definición del cliente (tarifa): hoy la app
/// registra un pago `pending` con el monto de la entrega y las reglas validan
/// que coincida.
class PaymentRepository {
  PaymentRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirestoreClient.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _payments => _db.collection('payments');

  Stream<List<Payment>> watchForDriver(String driverId) => _payments
      .where('driverId', isEqualTo: driverId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(Payment.fromFirestore).toList());

  Future<void> createPending({
    required String deliveryId,
    required String driverId,
    required double amount,
    required DeliveryType deliveryType,
  }) async {
    final trace = await AnalyticsService.instance.startTrace('create_payment');
    try {
      await _payments.add({
        'deliveryId': deliveryId,
        'driverId': driverId,
        'amount': amount,
        'deliveryType': deliveryType.name,
        'status': PaymentStatus.pending.name,
        'createdAt': FieldValue.serverTimestamp(),
        'paidAt': null,
      });
    } finally {
      await trace?.stop();
    }
  }
}
