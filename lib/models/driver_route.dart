import 'package:cloud_firestore/cloud_firestore.dart';
import 'delivery.dart';

enum RouteStatus {
  planned, // Ruta generada pero no iniciada
  active, // Ruta en progreso
  completed, // Ruta completada
}

class DriverRoute {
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
  });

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
      currentDeliveryIndex: data['currentDeliveryIndex'] ?? 0,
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
