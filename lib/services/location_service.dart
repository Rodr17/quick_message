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
