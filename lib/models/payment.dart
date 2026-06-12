import 'package:cloud_firestore/cloud_firestore.dart';

enum PaymentStatus {
  pending,
  paid,
  rejected;

  String get label => switch (this) {
    PaymentStatus.pending => 'Pendiente',
    PaymentStatus.paid => 'Pagado',
    PaymentStatus.rejected => 'Rechazado',
  };
}

class Payment {
  final String id;
  final String deliveryId;
  final String driverId;
  final double amount;
  final PaymentStatus status;
  final DateTime createdAt;
  final DateTime? paidAt;

  Payment({
    required this.id,
    required this.deliveryId,
    required this.driverId,
    required this.amount,
    required this.status,
    required this.createdAt,
    this.paidAt,
  });

  factory Payment.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    
    return Payment(
      id: doc.id,
      deliveryId: data['deliveryId'] ?? '',
      driverId: data['driverId'] ?? '',
      amount: (data['amount'] ?? 0).toDouble(),
      status: PaymentStatus.values.firstWhere(
        (e) => e.name == (data['status'] as String?)?.toLowerCase(),
        orElse: () => PaymentStatus.pending,
      ),
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      paidAt: data['paidAt'] != null ? (data['paidAt'] as Timestamp).toDate() : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'deliveryId': deliveryId,
      'driverId': driverId,
      'amount': amount,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'paidAt': paidAt != null ? Timestamp.fromDate(paidAt!) : null,
    };
  }
}
