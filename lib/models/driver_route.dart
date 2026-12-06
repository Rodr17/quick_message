import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_parsing.dart';
import 'delivery.dart';

/// Estado del recorrido (`driver_routes.status`).
///
/// El botón "Iniciar navegación" es el de conectarse: `active` significa que
/// el conductor está navegando AHORA. Salir de la navegación, cerrar sesión o
/// perder la señal lo deja en `paused`, con sus entregas de vuelta a
/// `pendiente`; "Continuar recorrido" lo reactiva sin recalcular el plan.
enum RouteStatus {
  planned, // plan calculado, aún no iniciado
  active, // conectado: navegando y enviando ubicación
  paused, // desconectado: se puede continuar sin recalcular
  completed, // todas las paradas visitadas
  reemplazada, // lo sustituyó un plan nuevo (lo marca el servidor)
  unknown; // valor no reconocido: nunca se trata como vigente

  /// Un plan que el conductor puede iniciar o continuar.
  bool get isOpen => this == planned || this == active || this == paused;

  static RouteStatus parse(Object? value) =>
      RouteStatus.values.firstWhere((s) => s != unknown && s.name == value, orElse: () => RouteStatus.unknown);
}

/// Motivo por el que un recorrido quedó en pausa (`pauseReason`).
enum PauseReason {
  conductor, // el conductor eligió desconectarse
  cierreSesion, // cerró sesión con el recorrido activo
  sinSenal; // el servidor dejó de recibir la señal de vida

  String get value => switch (this) {
    conductor => 'conductor',
    cierreSesion => 'cierre_sesion',
    sinSenal => 'sin_senal',
  };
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
  final DateTime? startedAt; // primera vez que se conectó (no cambia al continuar)
  final DateTime? pausedAt;
  final String? pauseReason;
  final DateTime? resumedAt;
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
    this.pausedAt,
    this.pauseReason,
    this.resumedAt,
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
    final data = fsData(doc);

    return DriverRoute(
      routeId: doc.id,
      driverId: fsString(data['driverId']),
      deliveryIds: List<String>.from(data['deliveryIds'] ?? []),
      deliveries: [], // Se cargarán por separado
      status: RouteStatus.parse(data['status']),
      createdAt: fsDate(data['createdAt']) ?? DateTime.now(),
      startedAt: fsDate(data['startedAt']),
      pausedAt: fsDate(data['pausedAt']),
      pauseReason: fsStringOrNull(data['pauseReason']),
      resumedAt: fsDate(data['resumedAt']),
      completedAt: fsDate(data['completedAt']),
      totalDistance: fsDouble(data['totalDistance']),
      estimatedTime: fsDouble(data['estimatedTime']),
      currentDeliveryIndex: (data['currentDeliveryIndex'] as num?)?.toInt() ?? 0,
      version: (data['version'] as num?)?.toInt() ?? 1,
      stops: (data['paradas'] as List? ?? [])
          .whereType<Map>()
          .map((m) => RouteStop.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      encodedPolylines: (data['trazos'] is List ? data['trazos'] as List : const []).map((t) => t is String ? t : null).toList(),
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
      pausedAt: pausedAt,
      pauseReason: pauseReason,
      resumedAt: resumedAt,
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
