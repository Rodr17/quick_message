import 'package:geolocator/geolocator.dart';
import '../models/delivery.dart';

/// Servicio para optimizar rutas de entregas usando algoritmo Nearest Neighbor
/// (Vecino más cercano) - Versión simplificada del TSP (Traveling Salesman Problem)
class RouteOptimizationService {
  /// Calcula la distancia en metros entre dos puntos geográficos
  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }

  /// Encuentra el índice de la entrega más cercana a una ubicación dada
  int _findNearestDelivery(double currentLat, double currentLon, List<Delivery> remainingDeliveries) {
    if (remainingDeliveries.isEmpty) return -1;

    int nearestIndex = 0;
    double minDistance = _calculateDistance(
      currentLat,
      currentLon,
      remainingDeliveries[0].latitude,
      remainingDeliveries[0].longitude,
    );

    for (int i = 1; i < remainingDeliveries.length; i++) {
      final distance = _calculateDistance(
        currentLat,
        currentLon,
        remainingDeliveries[i].latitude,
        remainingDeliveries[i].longitude,
      );

      if (distance < minDistance) {
        minDistance = distance;
        nearestIndex = i;
      }
    }

    return nearestIndex;
  }

  /// Optimiza la ruta de entregas empezando desde la ubicación del conductor
  /// Retorna una lista de entregas ordenadas óptimamente
  List<Delivery> optimizeRoute({
    required double startLat,
    required double startLon,
    required List<Delivery> deliveries,
  }) {
    if (deliveries.isEmpty) return [];
    if (deliveries.length == 1) return deliveries;

    List<Delivery> optimizedRoute = [];
    List<Delivery> remaining = List.from(deliveries);

    double currentLat = startLat;
    double currentLon = startLon;

    // Algoritmo Greedy: siempre elegir la entrega más cercana
    while (remaining.isNotEmpty) {
      final nearestIndex = _findNearestDelivery(currentLat, currentLon, remaining);

      if (nearestIndex == -1) break;

      final nearest = remaining.removeAt(nearestIndex);
      optimizedRoute.add(nearest);

      // Actualizar posición actual
      currentLat = nearest.latitude;
      currentLon = nearest.longitude;
    }

    return optimizedRoute;
  }

  /// Calcula la distancia total de una ruta en metros
  double calculateTotalDistance({required double startLat, required double startLon, required List<Delivery> route}) {
    if (route.isEmpty) return 0;

    double totalDistance = 0;
    double currentLat = startLat;
    double currentLon = startLon;

    for (final delivery in route) {
      totalDistance += _calculateDistance(currentLat, currentLon, delivery.latitude, delivery.longitude);
      currentLat = delivery.latitude;
      currentLon = delivery.longitude;
    }

    return totalDistance;
  }

  /// Estima el tiempo total de viaje en minutos (asumiendo velocidad promedio de 30 km/h en ciudad)
  double estimateTravelTime({required double startLat, required double startLon, required List<Delivery> route}) {
    final distanceMeters = calculateTotalDistance(startLat: startLat, startLon: startLon, route: route);

    // Velocidad promedio: 30 km/h = 500 metros/minuto
    const double speedMetersPerMinute = 500;

    // Tiempo de viaje + 5 minutos por entrega (tiempo de estacionamiento y entrega)
    final travelTimeMinutes = (distanceMeters / speedMetersPerMinute);
    final deliveryTimeMinutes = route.length * 5.0;

    return travelTimeMinutes + deliveryTimeMinutes;
  }

  /// Agrupa entregas por prioridad y luego optimiza cada grupo
  Map<Priority, List<Delivery>> groupByPriority(List<Delivery> deliveries) {
    Map<Priority, List<Delivery>> grouped = {Priority.alta: [], Priority.media: [], Priority.baja: []};

    for (final delivery in deliveries) {
      grouped[delivery.priority]!.add(delivery);
    }

    return grouped;
  }

  /// Optimiza ruta considerando prioridades (alta primero, luego media, luego baja)
  /// pero dentro de cada grupo de prioridad, usa el algoritmo de vecino más cercano
  List<Delivery> optimizeRouteWithPriority({
    required double startLat,
    required double startLon,
    required List<Delivery> deliveries,
  }) {
    final grouped = groupByPriority(deliveries);
    List<Delivery> optimizedRoute = [];

    double currentLat = startLat;
    double currentLon = startLon;

    // Procesar alta prioridad primero
    if (grouped[Priority.alta]!.isNotEmpty) {
      final highPriorityRoute = optimizeRoute(
        startLat: currentLat,
        startLon: currentLon,
        deliveries: grouped[Priority.alta]!,
      );
      optimizedRoute.addAll(highPriorityRoute);

      if (highPriorityRoute.isNotEmpty) {
        final last = highPriorityRoute.last;
        currentLat = last.latitude;
        currentLon = last.longitude;
      }
    }

    // Luego media prioridad
    if (grouped[Priority.media]!.isNotEmpty) {
      final mediumPriorityRoute = optimizeRoute(
        startLat: currentLat,
        startLon: currentLon,
        deliveries: grouped[Priority.media]!,
      );
      optimizedRoute.addAll(mediumPriorityRoute);

      if (mediumPriorityRoute.isNotEmpty) {
        final last = mediumPriorityRoute.last;
        currentLat = last.latitude;
        currentLon = last.longitude;
      }
    }

    // Finalmente baja prioridad
    if (grouped[Priority.baja]!.isNotEmpty) {
      final lowPriorityRoute = optimizeRoute(
        startLat: currentLat,
        startLon: currentLon,
        deliveries: grouped[Priority.baja]!,
      );
      optimizedRoute.addAll(lowPriorityRoute);
    }

    return optimizedRoute;
  }

  /// Reoptimiza la ruta si el conductor se desvía
  /// Recalcula desde la posición actual excluyendo las entregas ya completadas
  List<Delivery> reoptimizeFromCurrentPosition({
    required double currentLat,
    required double currentLon,
    required List<Delivery> remainingDeliveries,
  }) {
    return optimizeRoute(startLat: currentLat, startLon: currentLon, deliveries: remainingDeliveries);
  }
}
