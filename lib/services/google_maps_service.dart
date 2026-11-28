import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../config/firebase_config.dart';
import '../utils/android_signature.dart';

/// Servicio para interactuar con Google Maps APIs (Directions, Distance Matrix, etc.)
///
/// Características principales:
/// - Cálculo de distancia de ruta real (siguiendo calles y carreteras)
/// - Duración estimada con tráfico en tiempo real (departure_time=now)
/// - Diferentes modos de viaje: driving, walking, bicycling, transit
/// - Traffic model: best_guess (predicción óptima), pessimistic, optimistic
///
/// Nota: El tráfico en tiempo real solo está disponible para modo 'driving'
class GoogleMapsService {
  // Agrega X-Android-Package / X-Android-Cert: la API key está restringida a la app.
  final Dio _dio = Dio()
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          options.headers.addAll(await AndroidSignature.mapsHeaders());
          handler.next(options);
        },
      ),
    );

  /// Obtiene la API Key según la plataforma
  String get _apiKey {
    return Platform.isAndroid ? FirebaseConfig.googleMapsAndroidApiKey : FirebaseConfig.googleMapsIosApiKey;
  }

  /// Calcula la distancia de ruta real entre dos puntos usando Directions API
  /// Retorna distancia en metros, o null si hay error
  Future<double?> calculateRouteDistance({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    String travelMode = 'driving', // driving, walking, bicycling, transit
    bool considerTraffic = true, // Considerar tráfico en tiempo real
  }) async {
    try {
      final origin = '$fromLat,$fromLng';
      final destination = '$toLat,$toLng';

      // Parámetros base
      final Map<String, dynamic> queryParams = {
        'origin': origin,
        'destination': destination,
        'mode': travelMode,
        'key': _apiKey,
      };

      // Agregar tráfico en tiempo real si está habilitado
      if (considerTraffic && travelMode == 'driving') {
        queryParams['departure_time'] = 'now';
        queryParams['traffic_model'] = 'best_guess'; // best_guess, pessimistic, optimistic
      }

      final response = await _dio.get(
        'https://maps.googleapis.com/maps/api/directions/json',
        queryParameters: queryParams,
        options: Options(validateStatus: (status) => status != null && status < 500),
      );

      if (response.statusCode == 200) {
        final data = response.data;

        // Validar respuesta
        if (data['status'] != 'OK') {
          debugPrint('⚠️ Google Directions API error: ${data['status']}');
          if (data['error_message'] != null) {
            debugPrint('   Message: ${data['error_message']}');
          }
          return null;
        }

        // Extraer distancia de la primera ruta
        if (data['routes'] != null && (data['routes'] as List).isNotEmpty) {
          final route = data['routes'][0];

          // Sumar todas las legs (segmentos) de la ruta
          double totalDistanceMeters = 0;
          if (route['legs'] != null) {
            for (var leg in route['legs']) {
              if (leg['distance'] != null && leg['distance']['value'] != null) {
                totalDistanceMeters += (leg['distance']['value'] as num).toDouble();
              }
            }
          }

          return totalDistanceMeters;
        }
      } else {
        debugPrint('⚠️ Google Directions API HTTP error: ${response.statusCode}');
      }

      return null;
    } catch (e) {
      debugPrint('❌ Error al calcular distancia de ruta: $e');
      return null;
    }
  }

  /// Calcula la duración de ruta real entre dos puntos usando Directions API
  /// Retorna duración en segundos, o null si hay error
  Future<int?> calculateRouteDuration({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    String travelMode = 'driving',
    bool considerTraffic = true,
  }) async {
    try {
      final origin = '$fromLat,$fromLng';
      final destination = '$toLat,$toLng';

      // Parámetros base
      final Map<String, dynamic> queryParams = {
        'origin': origin,
        'destination': destination,
        'mode': travelMode,
        'key': _apiKey,
      };

      // Agregar tráfico en tiempo real si está habilitado
      if (considerTraffic && travelMode == 'driving') {
        queryParams['departure_time'] = 'now';
        queryParams['traffic_model'] = 'best_guess';
      }

      final response = await _dio.get(
        'https://maps.googleapis.com/maps/api/directions/json',
        queryParameters: queryParams,
        options: Options(validateStatus: (status) => status != null && status < 500),
      );

      if (response.statusCode == 200) {
        final data = response.data;

        if (data['status'] != 'OK') {
          debugPrint('⚠️ Google Directions API error: ${data['status']}');
          return null;
        }

        // Extraer duración de la primera ruta
        if (data['routes'] != null && (data['routes'] as List).isNotEmpty) {
          final route = data['routes'][0];

          // Sumar todas las legs (segmentos) de la ruta
          int totalDurationSeconds = 0;
          if (route['legs'] != null) {
            for (var leg in route['legs']) {
              // Usar duration_in_traffic si está disponible (con tráfico), sino duration normal
              if (considerTraffic &&
                  leg['duration_in_traffic'] != null &&
                  leg['duration_in_traffic']['value'] != null) {
                totalDurationSeconds += (leg['duration_in_traffic']['value'] as num).toInt();
              } else if (leg['duration'] != null && leg['duration']['value'] != null) {
                totalDurationSeconds += (leg['duration']['value'] as num).toInt();
              }
            }
          }

          return totalDurationSeconds;
        }
      }

      return null;
    } catch (e) {
      debugPrint('❌ Error al calcular duración de ruta: $e');
      return null;
    }
  }

  /// Obtiene información completa de la ruta (distancia, duración, polyline)
  Future<Map<String, dynamic>?> getRouteInfo({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    String travelMode = 'driving',
    bool considerTraffic = true,
  }) async {
    try {
      final origin = '$fromLat,$fromLng';
      final destination = '$toLat,$toLng';

      // Parámetros base
      final Map<String, dynamic> queryParams = {
        'origin': origin,
        'destination': destination,
        'mode': travelMode,
        'key': _apiKey,
      };

      // Agregar tráfico en tiempo real si está habilitado
      if (considerTraffic && travelMode == 'driving') {
        queryParams['departure_time'] = 'now';
        queryParams['traffic_model'] = 'best_guess';
      }

      final response = await _dio.get(
        'https://maps.googleapis.com/maps/api/directions/json',
        queryParameters: queryParams,
        options: Options(validateStatus: (status) => status != null && status < 500),
      );

      if (response.statusCode == 200) {
        final data = response.data;

        if (data['status'] != 'OK') {
          debugPrint('⚠️ Google Directions API error: ${data['status']}');
          return null;
        }

        if (data['routes'] != null && (data['routes'] as List).isNotEmpty) {
          final route = data['routes'][0];

          double totalDistanceMeters = 0;
          int totalDurationSeconds = 0;

          if (route['legs'] != null) {
            for (var leg in route['legs']) {
              if (leg['distance'] != null && leg['distance']['value'] != null) {
                totalDistanceMeters += (leg['distance']['value'] as num).toDouble();
              }
              // Usar duration_in_traffic si está disponible (con tráfico), sino duration normal
              if (considerTraffic &&
                  leg['duration_in_traffic'] != null &&
                  leg['duration_in_traffic']['value'] != null) {
                totalDurationSeconds += (leg['duration_in_traffic']['value'] as num).toInt();
              } else if (leg['duration'] != null && leg['duration']['value'] != null) {
                totalDurationSeconds += (leg['duration']['value'] as num).toInt();
              }
            }
          }

          return {
            'distance_meters': totalDistanceMeters,
            'duration_seconds': totalDurationSeconds,
            'duration_in_traffic_seconds': totalDurationSeconds, // Con tráfico si está disponible
            'polyline': route['overview_polyline']?['points'],
            'has_traffic_data': considerTraffic,
          };
        }
      }

      return null;
    } catch (e) {
      debugPrint('❌ Error al obtener información de ruta: $e');
      return null;
    }
  }

  /// Obtiene y decodifica la polyline de ruta real entre dos puntos.
  ///
  /// Retorna [List<LatLng>] con los puntos de la ruta siguiendo calles,
  /// o `null` si hay error o no se obtiene respuesta de la API.
  Future<List<LatLng>?> getDecodedRoutePolyline(LatLng origin, LatLng destination) async {
    try {
      final routeInfo = await getRouteInfo(
        fromLat: origin.latitude,
        fromLng: origin.longitude,
        toLat: destination.latitude,
        toLng: destination.longitude,
      );

      if (routeInfo == null || routeInfo['polyline'] == null) return null;

      final encodedPolyline = routeInfo['polyline'] as String;
      final decodedPoints = PolylinePoints().decodePolyline(encodedPolyline);
      if (decodedPoints.isEmpty) return null;

      return decodedPoints.map((p) => LatLng(p.latitude, p.longitude)).toList();
    } catch (e) {
      debugPrint('❌ Error decodificando polyline: $e');
      return null;
    }
  }
}
