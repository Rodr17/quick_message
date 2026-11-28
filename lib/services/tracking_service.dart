import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import '../utils/firestore_client.dart';
import 'location_service.dart';

/// Servicio para tracking en tiempo real de conductores (tipo Uber)
class TrackingService {
  final FirebaseFirestore _firestore = FirestoreClient.instance;
  final LocationService _locationService = LocationService();

  StreamSubscription<Position>? _locationSubscription;
  String? _activeRouteId;

  /// Mínimo entre escrituras de ubicación. El panel consulta cada 5 s, así que
  /// escribir más seguido solo genera costo en Firestore (a 50 km/h el GPS
  /// reporta más de una posición por segundo).
  static const Duration _intervaloMinimoEscritura = Duration(seconds: 5);
  DateTime? _ultimaEscritura;

  /// Inicia el tracking en tiempo real para un conductor
  /// Actualiza su ubicación en Firestore cada vez que se mueve
  Future<void> startTracking({required String driverId, required String routeId}) async {
    // Cancelar tracking anterior si existe (limpia _activeRouteId, por eso
    // se asigna después).
    await stopTracking();
    _activeRouteId = routeId;

    // Escuchar cambios de ubicación
    _locationSubscription = _locationService.getLocationStream().listen(
      (Position position) {
        final ahora = DateTime.now();
        if (_ultimaEscritura != null && ahora.difference(_ultimaEscritura!) < _intervaloMinimoEscritura) {
          return;
        }
        _ultimaEscritura = ahora;
        _updateDriverLocation(driverId: driverId, routeId: routeId, position: position);
      },
      onError: (error) {
        debugPrint('Error en tracking: $error');
      },
    );
  }

  /// Actualiza la ubicación del conductor en Firestore
  Future<void> _updateDriverLocation({
    required String driverId,
    required String routeId,
    required Position position,
  }) async {
    try {
      await _firestore.collection('driver_tracking').doc(driverId).set({
        'driverId': driverId,
        'routeId': routeId,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'heading': position.heading,
        'speed': position.speed,
        'accuracy': position.accuracy,
        'timestamp': FieldValue.serverTimestamp(),
        'lastUpdated': DateTime.now().toUtc().toIso8601String(), // UTC explícito (sufijo Z)
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error actualizando ubicación: $e');
    }
  }

  /// Detiene el tracking en tiempo real
  Future<void> stopTracking() async {
    await _locationSubscription?.cancel();
    _locationSubscription = null;
    _ultimaEscritura = null;
    _activeRouteId = null;
  }

  /// Obtiene el stream de ubicación de un conductor específico
  Stream<DocumentSnapshot> getDriverLocationStream(String driverId) {
    return _firestore.collection('driver_tracking').doc(driverId).snapshots();
  }

  /// Obtiene la última ubicación conocida de un conductor
  Future<Map<String, dynamic>?> getLastKnownLocation(String driverId) async {
    try {
      final doc = await _firestore.collection('driver_tracking').doc(driverId).get();

      if (!doc.exists) return null;

      return doc.data();
    } catch (e) {
      debugPrint('Error obteniendo última ubicación: $e');
      return null;
    }
  }

  /// Marca que el conductor llegó a un destino.
  ///
  /// Si se pasan las coordenadas de la entrega, también las guarda en el
  /// doc de tracking para que el panel web muestre al conductor EN la
  /// entrega (no donde estaba el GPS antes de llegar). Esto es importante
  /// porque la Navigation SDK de Google detecta la llegada por la ruta
  /// (no por GPS exacto), y el GPS puede tener 30-50m de error.
  Future<void> markArrival({
    required String driverId,
    required String deliveryId,
    double? deliveryLat,
    double? deliveryLng,
  }) async {
    try {
      final update = <String, dynamic>{
        'currentDeliveryId': deliveryId,
        'status': 'arrived',
        'arrivedAt': FieldValue.serverTimestamp(),
      };
      // Si tenemos las coordenadas de la entrega, sobrescribimos la
      // posición GPS con la posición exacta de la entrega para que
      // el panel web muestre al conductor exactamente ahí.
      if (deliveryLat != null && deliveryLng != null) {
        update['latitude'] = deliveryLat;
        update['longitude'] = deliveryLng;
      }
      await _firestore.collection('driver_tracking').doc(driverId).update(update);
    } catch (e) {
      debugPrint('Error marcando llegada: $e');
    }
  }

  /// Marca que el conductor salió de un destino (completó entrega).
  /// Si se pasan coordenadas de la siguiente entrega, las guarda como
  /// posición actual para que el panel muestre la transición.
  Future<void> markDeparture({
    required String driverId,
    required String deliveryId,
    double? nextLat,
    double? nextLng,
  }) async {
    try {
      final update = <String, dynamic>{
        'lastDeliveryId': deliveryId,
        'currentDeliveryId': null,
        'status': 'en_route',
        'departedAt': FieldValue.serverTimestamp(),
      };
      if (nextLat != null && nextLng != null) {
        update['latitude'] = nextLat;
        update['longitude'] = nextLng;
      }
      await _firestore.collection('driver_tracking').doc(driverId).update(update);
    } catch (e) {
      debugPrint('Error marcando salida: $e');
    }
  }

  /// Marca que el ruta está activa
  Future<void> setRouteActive({required String driverId, required String routeId}) async {
    try {
      await _firestore.collection('driver_tracking').doc(driverId).set({
        'driverId': driverId,
        'routeId': routeId,
        'status': 'en_route',
        'routeStartedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error activando ruta: $e');
    }
  }

  /// Marca que la ruta fue completada
  Future<void> setRouteCompleted({required String driverId, required String routeId}) async {
    try {
      await _firestore.collection('driver_tracking').doc(driverId).update({
        'status': 'completed',
        'routeCompletedAt': FieldValue.serverTimestamp(),
      });

      // Detener tracking
      await stopTracking();
    } catch (e) {
      debugPrint('Error completando ruta: $e');
    }
  }

  /// Verifica si hay un tracking activo
  bool get isTrackingActive => _locationSubscription != null;

  /// Obtiene el ID de la ruta activa
  String? get activeRouteId => _activeRouteId;

  /// Limpia los datos de tracking al cerrar sesión
  Future<void> clearTracking(String driverId) async {
    try {
      await stopTracking();
      await _firestore.collection('driver_tracking').doc(driverId).delete();
    } catch (e) {
      debugPrint('Error limpiando tracking: $e');
    }
  }
}
