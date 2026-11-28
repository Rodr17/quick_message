import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/delivery.dart';
import '../models/payment.dart';
import '../utils/firestore_client.dart';
import 'analytics_service.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirestoreClient.instance;

  // ==================== DELIVERIES ====================

  // Get available deliveries (status = disponible)
  Stream<List<Delivery>> getAvailableDeliveries() {
    return _firestore
        .collection('deliveries')
        .where('status', isEqualTo: 'disponible')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => Delivery.fromFirestore(doc)).toList());
  }

  // Get driver's assigned deliveries (pendiente + enRuta)
  Stream<List<Delivery>> getDriverDeliveries(String driverId) {
    return _firestore
        .collection('deliveries')
        .where('driverId', isEqualTo: driverId)
        .where('status', whereIn: ['pendiente', 'enRuta'])
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => Delivery.fromFirestore(doc)).toList());
  }

  // Get driver's completed deliveries
  Stream<List<Delivery>> getDriverCompletedDeliveries(String driverId) {
    return _firestore
        .collection('deliveries')
        .where('driverId', isEqualTo: driverId)
        .where('status', isEqualTo: 'entregada')
        .orderBy('completedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => Delivery.fromFirestore(doc)).toList());
  }

  // Get ALL driver deliveries regardless of status (for history screen)
  Stream<List<Delivery>> getAllDriverDeliveries(String driverId) {
    return _firestore.collection('deliveries').where('driverId', isEqualTo: driverId).snapshots().map((snapshot) {
      final deliveries = snapshot.docs.map((doc) => Delivery.fromFirestore(doc)).toList();
      deliveries.sort((a, b) {
        final dateA = a.completedAt ?? a.createdAt;
        final dateB = b.completedAt ?? b.createdAt;
        return dateB.compareTo(dateA);
      });
      return deliveries;
    });
  }

  // Assign delivery to driver (deprecated - usar acceptDelivery en DeliveryProvider)
  Future<void> assignDelivery(String deliveryId, String driverId) async {
    try {
      await _firestore.collection('deliveries').doc(deliveryId).update({
        'status': DeliveryStatus.pendiente.name,
        'driverId': driverId,
        'assignedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Error al asignar la entrega: $e');
    }
  }

  // Complete delivery
  Future<void> completeDelivery(String deliveryId, DeliveryCompletion completion) async {
    final trace = await AnalyticsService.instance.startTrace('complete_delivery');
    try {
      await _firestore.collection('deliveries').doc(deliveryId).update({
        'status': DeliveryStatus.entregada.name,
        'completedAt': FieldValue.serverTimestamp(),
        'completion': completion.toMap(),
      });
      await trace?.stop();
    } catch (e) {
      await trace?.stop();
      throw Exception('Error al completar la entrega: $e');
    }
  }

  // Get single delivery
  Future<Delivery?> getDelivery(String deliveryId) async {
    try {
      final doc = await _firestore.collection('deliveries').doc(deliveryId).get();
      if (doc.exists) {
        return Delivery.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Error al obtener la entrega: $e');
    }
  }

  // Release expired deliveries (pendiente > 24 hours ago, not started)
  Future<void> releaseExpiredDeliveries() async {
    try {
      final cutoffTime = DateTime.now().subtract(const Duration(hours: 24));
      final expiredDeliveries = await _firestore
          .collection('deliveries')
          .where('status', isEqualTo: 'pendiente')
          .where('acceptedAt', isLessThan: Timestamp.fromDate(cutoffTime))
          .get();

      for (var doc in expiredDeliveries.docs) {
        await doc.reference.update({
          'status': DeliveryStatus.disponible.name,
          'driverId': null,
          'acceptedAt': null,
          'routeId': null,
          'routeOrder': null,
        });
      }
    } catch (e) {
      throw Exception('Error al liberar entregas expiradas: $e');
    }
  }

  // ==================== PAYMENTS ====================

  // Create payment record
  Future<void> createPayment({
    required String deliveryId,
    required String driverId,
    required double amount,
    required DeliveryType deliveryType,
  }) async {
    final trace = await AnalyticsService.instance.startTrace('create_payment');
    try {
      await _firestore.collection('payments').add({
        'deliveryId': deliveryId,
        'driverId': driverId,
        'amount': amount,
        'deliveryType': deliveryType.name,
        'status': PaymentStatus.pending.name,
        'createdAt': FieldValue.serverTimestamp(),
        'paidAt': null,
      });
      await trace?.stop();
    } catch (e) {
      await trace?.stop();
      throw Exception('Error al crear el registro de pago: $e');
    }
  }

  // Get driver's payments
  Stream<List<Payment>> getDriverPayments(String driverId) {
    return _firestore
        .collection('payments')
        .where('driverId', isEqualTo: driverId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => Payment.fromFirestore(doc)).toList());
  }

  // Update payment status
  Future<void> updatePaymentStatus(String paymentId, PaymentStatus status) async {
    try {
      final updateData = <String, dynamic>{'status': status.name};

      if (status == PaymentStatus.paid) {
        updateData['paidAt'] = FieldValue.serverTimestamp();
      }

      await _firestore.collection('payments').doc(paymentId).update(updateData);
    } catch (e) {
      throw Exception('Error al actualizar el estado del pago: $e');
    }
  }
}
