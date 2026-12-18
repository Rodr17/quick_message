import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_parsing.dart';

enum DeliveryStatus {
  disponible,
  pendiente,
  enRuta,
  entregada;

  /// Texto que ve el conductor.
  String get label => switch (this) {
    DeliveryStatus.disponible => 'Disponible',
    DeliveryStatus.pendiente => 'Pendiente',
    DeliveryStatus.enRuta => 'En progreso',
    DeliveryStatus.entregada => 'Entregado',
  };
}

enum Priority { alta, media, baja }

enum DeliveryType {
  visita,
  cobranza;

  String get label => switch (this) {
    DeliveryType.visita => 'Visita',
    DeliveryType.cobranza => 'Cobranza',
  };
}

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
  final DeliveryType deliveryType;
  final DateTime? deadline; // null si la entrega no trae fecha límite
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
    this.deliveryType = DeliveryType.visita,
    this.deadline,
    this.payment = 10.0,
    this.distance,
    required this.createdAt,
    this.routeOrder,
    this.routeId,
  });

  factory Delivery.fromFirestore(DocumentSnapshot doc) {
    final data = fsData(doc);
    return Delivery(
      id: doc.id,
      debtorName: fsString(data['debtorName']),
      address: fsString(data['address']),
      latitude: fsDouble(data['latitude']),
      longitude: fsDouble(data['longitude']),
      priority: Priority.values.firstWhere((e) => e.name == data['priority'], orElse: () => Priority.media),
      status: DeliveryStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => DeliveryStatus.disponible,
      ),
      driverId: fsStringOrNull(data['driverId']),
      assignedAt: fsDate(data['assignedAt']),
      acceptedAt: fsDate(data['acceptedAt']),
      completedAt: fsDate(data['completedAt']),
      completion: fsMap(data['completion']) != null ? DeliveryCompletion.fromMap(fsMap(data['completion'])!) : null,
      qrCode: fsStringOrNull(data['qrCode']),
      deliveryType: DeliveryType.values.firstWhere(
        (e) => e.name == (data['deliveryType'] as String?)?.toLowerCase(),
        orElse: () => DeliveryType.visita,
      ),
      deadline: fsDate(data['deadline']),
      payment: fsDouble(data['payment']),
      distance: fsDoubleOrNull(data['distance']),
      // El importador del panel aún no escribe createdAt: se usa la fecha de
      // aceptación/asignación como respaldo para no inventar "ahora".
      createdAt:
          _fecha(data['createdAt']) ?? _fecha(data['acceptedAt']) ?? _fecha(data['assignedAt']) ?? DateTime.now(),
      routeOrder: fsIntOrNull(data['routeOrder']),
      routeId: fsStringOrNull(data['routeId']),
    );
  }

  static DateTime? _fecha(dynamic valor) => valor is Timestamp ? valor.toDate() : null;

  /// Cuándo quedó asignada al conductor: aceptación en la app o asignación
  /// desde el panel; si no hay ninguna, la fecha de creación.
  DateTime get assignedDate => acceptedAt ?? assignedAt ?? createdAt;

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
      'deliveryType': deliveryType.name,
      'deadline': deadline != null ? Timestamp.fromDate(deadline!) : null,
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
    DeliveryType? deliveryType,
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
      deliveryType: deliveryType ?? this.deliveryType,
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
  final VisitResult? visitResult;

  /// Dónde estaba el teléfono al registrar (auditoría de visitas lejos del
  /// domicilio). `null` si no hubo GPS: la visita se registra igual.
  final CapturaVisita? captura;

  DeliveryCompletion({
    required this.attendedBy,
    required this.phoneNumber,
    required this.notes,
    this.photoEvidenceUrl,
    this.qrScanned,
    this.visitResult,
    this.captura,
  });

  DeliveryCompletion conCaptura(CapturaVisita? captura) => DeliveryCompletion(
    attendedBy: attendedBy,
    phoneNumber: phoneNumber,
    notes: notes,
    photoEvidenceUrl: photoEvidenceUrl,
    qrScanned: qrScanned,
    visitResult: visitResult,
    captura: captura,
  );

  factory DeliveryCompletion.fromMap(Map<String, dynamic> map) {
    return DeliveryCompletion(
      attendedBy: map['attendedBy'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      notes: map['notes'] ?? '',
      photoEvidenceUrl: map['photoEvidenceUrl'],
      qrScanned: map['qrScanned'],
      visitResult: fsMap(map['visitResult']) != null ? VisitResult.fromMap(fsMap(map['visitResult'])!) : null,
      captura: fsMap(map['captura']) != null ? CapturaVisita.fromMap(fsMap(map['captura'])!) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'attendedBy': attendedBy,
      'phoneNumber': phoneNumber,
      'notes': notes,
      'photoEvidenceUrl': photoEvidenceUrl,
      'qrScanned': qrScanned,
      'visitResult': visitResult?.toMap(),
      if (captura != null) 'captura': captura!.toMap(),
    };
  }
}

/// `completion.captura`: posición del teléfono al registrar la visita.
class CapturaVisita {
  final double lat;
  final double lng;
  final double accuracy; // metros
  final DateTime capturedAt; // hora del dispositivo
  final double? distanciaDomicilioMetros; // null si no se conoce el domicilio

  const CapturaVisita({
    required this.lat,
    required this.lng,
    required this.accuracy,
    required this.capturedAt,
    this.distanciaDomicilioMetros,
  });

  factory CapturaVisita.fromMap(Map<String, dynamic> map) => CapturaVisita(
    lat: fsDouble(map['lat']),
    lng: fsDouble(map['lng']),
    accuracy: fsDouble(map['accuracy']),
    capturedAt: fsDate(map['capturedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    distanciaDomicilioMetros: fsDoubleOrNull(map['distanciaDomicilioMetros']),
  );

  Map<String, dynamic> toMap() => {
    'lat': lat,
    'lng': lng,
    'accuracy': accuracy,
    'capturedAt': Timestamp.fromDate(capturedAt),
    'distanciaDomicilioMetros': distanciaDomicilioMetros?.roundToDouble(),
  };
}

class VisitResult {
  final String mainResult;
  final String? subResult;
  final String? alternatePhone;
  final DateTime? paymentDate;
  final double? paymentAmount;

  VisitResult({required this.mainResult, this.subResult, this.alternatePhone, this.paymentDate, this.paymentAmount});

  factory VisitResult.fromMap(Map<String, dynamic> map) {
    return VisitResult(
      mainResult: map['mainResult'] ?? '',
      subResult: map['subResult'],
      alternatePhone: map['alternatePhone'],
      paymentDate: fsDate(map['paymentDate']),
      paymentAmount: fsDoubleOrNull(map['paymentAmount']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'mainResult': mainResult,
      'subResult': subResult,
      'alternatePhone': alternatePhone,
      'paymentDate': paymentDate != null ? Timestamp.fromDate(paymentDate!) : null,
      'paymentAmount': paymentAmount,
    };
  }
}
