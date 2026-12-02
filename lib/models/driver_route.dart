import 'package:cloud_firestore/cloud_firestore.dart';
import 'delivery.dart';

enum RouteStatus {
  planned, // Ruta generada pero no iniciada
  active, // Ruta en progreso
  completed, // Ruta completada
}

/// Parada de un plan calculado en el servidor (versión 2).
class RouteStop {
  final String deliveryId;
  final double latitude;
  final double longitude;
  final int distanceMeters; // del tramo que llega a esta parada
  final int arrivalMinutes; // minutos estimados desde el inicio de la ruta

  const RouteStop({
    required this.deliveryId,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.arrivalMinutes,
  });

  factory RouteStop.fromMap(Map<String, dynamic> map) => RouteStop(
    deliveryId: map['deliveryId'] as String? ?? '',
    latitude: (map['lat'] as num?)?.toDouble() ?? 0,
    longitude: (map['lng'] as num?)?.toDouble() ?? 0,
    distanceMeters: (map['distanciaM'] as num?)?.toInt() ?? 0,
    arrivalMinutes: (map['llegadaMin'] as num?)?.toInt() ?? 0,
  );
}

class DriverRoute {
  /// Versión del plan: 2 = calculado en el servidor (con paradas y trazos).
  static const int serverPlanVersion = 2;

  final String routeId;
  final String driverId;
  final List<String> deliveryIds; // IDs ordenados según optimización
  final List<Delivery> deliveries; // Entregas ordenadas
  final RouteStatus status;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final double totalDistance; // En metros
  final double estimatedTime; // En minutos
  final int currentDeliveryIndex; // Índice de la entrega actual en la ruta
  final int version;
  final List<RouteStop> stops; // orden y llegada estimada (plan del servidor)
  final List<String?> encodedPolylines; // trazo por calles, un bloque por elemento
  final int stopsPerPolyline; // paradas que cubre cada bloque de trazo
  final int pendingOutsidePlan; // entregas que quedaron para el siguiente plan

  DriverRoute({
    required this.routeId,
    required this.driverId,
    required this.deliveryIds,
    required this.deliveries,
    required this.status,
    required this.createdAt,
    this.startedAt,
    this.completedAt,
    required this.totalDistance,
    required this.estimatedTime,
    this.currentDeliveryIndex = 0,
    this.version = 1,
    this.stops = const [],
    this.encodedPolylines = const [],
    this.stopsPerPolyline = 11,
    this.pendingOutsidePlan = 0,
  });

  bool get isServerPlan => version >= serverPlanVersion;

  // Factory constructor desde Firestore
  factory DriverRoute.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    return DriverRoute(
      routeId: doc.id,
      driverId: data['driverId'] ?? '',
      deliveryIds: List<String>.from(data['deliveryIds'] ?? []),
      deliveries: [], // Se cargarán por separado
      status: RouteStatus.values.firstWhere((e) => e.name == data['status'], orElse: () => RouteStatus.planned),
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      startedAt: data['startedAt'] != null ? (data['startedAt'] as Timestamp).toDate() : null,
      completedAt: data['completedAt'] != null ? (data['completedAt'] as Timestamp).toDate() : null,
      totalDistance: (data['totalDistance'] ?? 0).toDouble(),
      estimatedTime: (data['estimatedTime'] ?? 0).toDouble(),
      currentDeliveryIndex: (data['currentDeliveryIndex'] as num?)?.toInt() ?? 0,
      version: (data['version'] as num?)?.toInt() ?? 1,
      stops: (data['paradas'] as List? ?? [])
          .whereType<Map>()
          .map((m) => RouteStop.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      encodedPolylines: (data['trazos'] as List? ?? []).map((t) => t as String?).toList(),
      stopsPerPolyline: (data['paradasPorTrazo'] as num?)?.toInt() ?? 11,
      pendingOutsidePlan: (data['pendientesFueraDelPlan'] as num?)?.toInt() ?? 0,
    );
  }

  // Convertir a Map para Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'driverId': driverId,
      'deliveryIds': deliveryIds,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'startedAt': startedAt != null ? Timestamp.fromDate(startedAt!) : null,
      'completedAt': completedAt != null ? Timestamp.fromDate(completedAt!) : null,
      'totalDistance': totalDistance,
      'estimatedTime': estimatedTime,
      'currentDeliveryIndex': currentDeliveryIndex,
    };
  }

  // Método para copiar con cambios
  DriverRoute copyWith({
    String? routeId,
    String? driverId,
    List<String>? deliveryIds,
    List<Delivery>? deliveries,
    RouteStatus? status,
    DateTime? createdAt,
    DateTime? startedAt,
    DateTime? completedAt,
    double? totalDistance,
    double? estimatedTime,
    int? currentDeliveryIndex,
  }) {
    return DriverRoute(
      routeId: routeId ?? this.routeId,
      driverId: driverId ?? this.driverId,
      deliveryIds: deliveryIds ?? this.deliveryIds,
      deliveries: deliveries ?? this.deliveries,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      totalDistance: totalDistance ?? this.totalDistance,
      estimatedTime: estimatedTime ?? this.estimatedTime,
      currentDeliveryIndex: currentDeliveryIndex ?? this.currentDeliveryIndex,
      version: version,
      stops: stops,
      encodedPolylines: encodedPolylines,
      stopsPerPolyline: stopsPerPolyline,
      pendingOutsidePlan: pendingOutsidePlan,
    );
  }

  // Obtener la siguiente entrega en la ruta
  Delivery? getNextDelivery() {
    if (currentDeliveryIndex >= deliveries.length) {
      return null; // No hay más entregas
    }
    return deliveries[currentDeliveryIndex];
  }

  // Obtener entregas restantes
  List<Delivery> getRemainingDeliveries() {
    if (currentDeliveryIndex >= deliveries.length) {
      return [];
    }
    return deliveries.sublist(currentDeliveryIndex);
  }

  // Verificar si la ruta está completada
  bool isCompleted() {
    return status == RouteStatus.completed || currentDeliveryIndex >= deliveries.length;
  }

  // Calcular progreso de la ruta (0.0 a 1.0)
  double getProgress() {
    if (deliveries.isEmpty) return 0.0;
    return currentDeliveryIndex / deliveries.length;
  }

  // Obtener número de entregas completadas
  int getCompletedDeliveriesCount() {
    return deliveries.where((d) => d.status == DeliveryStatus.entregada).length;
  }

  // Obtener número de entregas pendientes
  int getPendingDeliveriesCount() {
    return deliveries.where((d) => d.status == DeliveryStatus.pendiente || d.status == DeliveryStatus.enRuta).length;
  }
}
