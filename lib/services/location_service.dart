import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class LocationService {
  // Check if location services are enabled
  Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  // Check location permission
  Future<bool> hasLocationPermission() async {
    final status = await Permission.location.status;
    return status.isGranted;
  }

  // Request location permission
  Future<bool> requestLocationPermission() async {
    final status = await Permission.location.request();
    return status.isGranted;
  }

  // Get current location
  Future<Position> getCurrentLocation() async {
    // Check if location service is enabled
    bool serviceEnabled = await isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Los servicios de ubicación están desactivados. Por favor, actívalos.');
    }

    // Check permission
    bool hasPermission = await hasLocationPermission();
    if (!hasPermission) {
      bool granted = await requestLocationPermission();
      if (!granted) {
        throw Exception('Permiso de ubicación denegado.');
      }
    }

    // Get position
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 5),
      );
    } catch (e) {
      throw Exception('Error al obtener la ubicación: $e');
    }
  }

  // Get location stream
  Stream<Position> getLocationStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10),
    );
  }

  /// Ubicación del recorrido conectado. En Android corre en un servicio en
  /// primer plano (notificación fija "Quick Message · En servicio") con
  /// wake lock: sigue aunque el conductor abra Google Maps o apague la
  /// pantalla, sin pedir ubicación "todo el tiempo" (el servicio se inicia con
  /// la app a la vista, con el permiso "mientras se usa"). Entrega una
  /// posición cada 5 s; qué se escribe lo decide `PoliticaEnvioUbicacion`.
  Stream<Position> getTrackingStream() {
    final LocationSettings settings = switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 5),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Quick Message · En servicio',
          notificationText: 'Compartiendo tu ubicación mientras estás conectado al recorrido',
          notificationChannelName: 'Recorrido en servicio',
          enableWakeLock: true,
          setOngoing: true,
        ),
      ),
      TargetPlatform.iOS => AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      ),
      _ => const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 0),
    };
    return Geolocator.getPositionStream(locationSettings: settings);
  }

  /// Android 13+: permiso para mostrar la notificación del servicio. Si lo
  /// niegan, el servicio funciona igual (la notificación no se ve).
  Future<void> requestNotificationPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Permission.notification.request();
    } catch (e) {
      debugPrint('No se pudo pedir el permiso de notificaciones: $e');
    }
  }

  /// Posición para auditar una visita: la actual (hasta 8 s) o, si no hay
  /// GPS a tiempo, la última conocida. `null` si no hay ninguna.
  Future<Position?> getPositionForVisit() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 8)),
      );
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  // Calculate distance between two points (in meters)
  double calculateDistance(double startLatitude, double startLongitude, double endLatitude, double endLongitude) {
    return Geolocator.distanceBetween(startLatitude, startLongitude, endLatitude, endLongitude);
  }

  // Check if user is near destination (within 50 meters)
  bool isNearDestination(Position currentPosition, double destLat, double destLng) {
    final distance = calculateDistance(currentPosition.latitude, currentPosition.longitude, destLat, destLng);
    return distance <= 50; // 50 meters threshold
  }
}
