import 'package:cloud_firestore/cloud_firestore.dart';

enum DeliveryStatus { disponible, pendiente, enRuta, entregada }

enum Priority { alta, media, baja }

class Delivery {
  final String id;
  final String debtorName;
  final String address;
  final double latitude;
  final double longitude;
  final Priority priority;
  final DeliveryStatus status;
  final String? driverId;
  final DateTime? assignedAt;
  final DateTime? acceptedAt;
  final DateTime? completedAt;
  final DeliveryCompletion? completion;
  final String? qrCode;
  final String documentType;
  final DateTime deadline;
  final double payment;
  final double? distance;
  final DateTime createdAt;
  final int? routeOrder;
  final String? routeId;

  Delivery({
    required this.id,
    required this.debtorName,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.priority,
    required this.status,
    this.driverId,
    this.assignedAt,
    this.acceptedAt,
    this.completedAt,
    this.completion,
    this.qrCode,
    this.documentType = 'Contrato',
    required this.deadline,
    this.payment = 10.0,
    this.distance,
    required this.createdAt,
    this.routeOrder,
    this.routeId,
  });

  factory Delivery.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    print('Delivery ID: ${doc.id}');
    return Delivery(
      id: doc.id,
      debtorName: data['debtorName'] ?? '',
      address: data['address'] ?? '',
      latitude: (data['latitude'] ?? 0).toDouble(),
      longitude: (data['longitude'] ?? 0).toDouble(),
      priority: Priority.values.firstWhere((e) => e.name == data['priority'], orElse: () => Priority.media),
      status: DeliveryStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => DeliveryStatus.disponible,
      ),
      driverId: data['driverId'],
      assignedAt: data['assignedAt'] != null ? (data['assignedAt'] as Timestamp).toDate() : null,
      acceptedAt: data['acceptedAt'] != null ? (data['acceptedAt'] as Timestamp).toDate() : null,
      completedAt: data['completedAt'] != null ? (data['completedAt'] as Timestamp).toDate() : null,
      completion: data['completion'] != null ? DeliveryCompletion.fromMap(data['completion']) : null,
      qrCode: data['qrCode'],
      documentType: data['documentType'] ?? 'Contrato',
      deadline: data['deadline'] != null ? (data['deadline'] as Timestamp).toDate() : DateTime.parse('0000-01-01'),
      payment: (data['payment'] ?? 00.0).toDouble(),
      distance: data['distance'] != null ? (data['distance'] as num).toDouble() : null,
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      routeOrder: data['routeOrder'],
      routeId: data['routeId'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'debtorName': debtorName,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'priority': priority.name,
      'status': status.name,
      'driverId': driverId,
      'assignedAt': assignedAt != null ? Timestamp.fromDate(assignedAt!) : null,
      'acceptedAt': acceptedAt != null ? Timestamp.fromDate(acceptedAt!) : null,
      'completedAt': completedAt != null ? Timestamp.fromDate(completedAt!) : null,
      'completion': completion?.toMap(),
      'qrCode': qrCode,
      'documentType': documentType,
      'deadline': Timestamp.fromDate(deadline),
      'payment': payment,
      'distance': distance,
      'createdAt': Timestamp.fromDate(createdAt),
      'routeOrder': routeOrder,
      'routeId': routeId,
    };
  }

  Delivery copyWith({
    String? id,
    String? debtorName,
    String? address,
    double? latitude,
    double? longitude,
    Priority? priority,
    DeliveryStatus? status,
    String? driverId,
    DateTime? assignedAt,
    DateTime? acceptedAt,
    DateTime? completedAt,
    DeliveryCompletion? completion,
    String? qrCode,
    String? documentType,
    DateTime? deadline,
    double? payment,
    double? distance,
    DateTime? createdAt,
    int? routeOrder,
    String? routeId,
  }) {
    return Delivery(
      id: id ?? this.id,
      debtorName: debtorName ?? this.debtorName,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      driverId: driverId ?? this.driverId,
      assignedAt: assignedAt ?? this.assignedAt,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      completedAt: completedAt ?? this.completedAt,
      completion: completion ?? this.completion,
      qrCode: qrCode ?? this.qrCode,
      documentType: documentType ?? this.documentType,
      deadline: deadline ?? this.deadline,
      payment: payment ?? this.payment,
      distance: distance ?? this.distance,
      createdAt: createdAt ?? this.createdAt,
      routeOrder: routeOrder ?? this.routeOrder,
      routeId: routeId ?? this.routeId,
    );
  }
}

class DeliveryCompletion {
  final String attendedBy;
  final String phoneNumber;
  final String notes;
  final String? photoEvidenceUrl;
  final String? qrScanned;

  DeliveryCompletion({
    required this.attendedBy,
    required this.phoneNumber,
    required this.notes,
    this.photoEvidenceUrl,
    this.qrScanned,
  });

  factory DeliveryCompletion.fromMap(Map<String, dynamic> map) {
    return DeliveryCompletion(
      attendedBy: map['attendedBy'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      notes: map['notes'] ?? '',
      photoEvidenceUrl: map['photoEvidenceUrl'],
      qrScanned: map['qrScanned'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'attendedBy': attendedBy,
      'phoneNumber': phoneNumber,
      'notes': notes,
      'photoEvidenceUrl': photoEvidenceUrl,
      'qrScanned': qrScanned,
    };
  }
}
