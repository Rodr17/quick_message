import 'dart:async';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../utils/firestore_client.dart';
import 'location_service.dart';
import 'politica_envio_ubicacion.dart';

/// Nivel de batería (0–100) y si está cargando.
typedef EstadoBateria = ({int nivel, bool cargando});

/// Avance del recorrido conectado, para el panel (`driver_tracking`).
class ContextoRecorrido {
  const ContextoRecorrido({
    required this.routeStatus,
    required this.visited,
    required this.total,
    this.nextDeliveryId,
    this.lastVisitAt,
  });

  final String routeStatus;
  final int visited;
  final int total;
  final String? nextDeliveryId;
  final DateTime? lastVisitAt;

  Map<String, Object?> toMap() => {
    'routeStatus': routeStatus,
    'progress': {'visited': visited, 'total': total},
    'nextDeliveryId': nextDeliveryId,
    if (lastVisitAt != null) 'lastVisitAt': Timestamp.fromDate(lastVisitAt!),
  };
}

/// Seguimiento en vivo del conductor (`driver_tracking/{driverId}`).
///
/// Debe existir UNA sola instancia (la de `DeliveryProvider`): es la dueña de
/// la suscripción al GPS (servicio en primer plano) y de la señal de vida.
/// Qué y cuándo se escribe lo decide [PoliticaEnvioUbicacion].
class TrackingService {
  TrackingService({
    FirebaseFirestore? firestore,
    LocationService? location,
    Future<EstadoBateria?> Function()? leerBateria,
    Future<String?> Function()? leerVersionApp,
    DateTime Function()? reloj,
    PoliticaEnvioUbicacion politica = const PoliticaEnvioUbicacion(),
  }) : _firestore = firestore ?? FirestoreClient.instance,
       _locationService = location ?? LocationService(),
       _leerBateria = leerBateria ?? _bateriaDelSistema,
       _leerVersionApp = leerVersionApp ?? _versionInstalada,
       _reloj = reloj ?? DateTime.now,
       _politica = politica;

  final FirebaseFirestore _firestore;
  final LocationService _locationService;
  final Future<EstadoBateria?> Function() _leerBateria;
  final Future<String?> Function() _leerVersionApp;
  final DateTime Function() _reloj;
  final PoliticaEnvioUbicacion _politica;

  static Future<EstadoBateria?> _bateriaDelSistema() async {
    try {
      final battery = Battery();
      final nivel = await battery.batteryLevel;
      final estado = await battery.batteryState;
      return (nivel: nivel, cargando: estado == BatteryState.charging || estado == BatteryState.full);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _versionInstalada() async {
    try {
      return (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      return null;
    }
  }

  StreamSubscription<Position>? _locationSubscription;
  String? _activeRouteId;
  String? _driverId;

  /// La señal de vida la revisa un temporizador (cada 10 s) aunque el GPS no
  /// entregue posiciones nuevas: detenido, se escribe cada 50–60 s.
  Timer? _heartbeat;
  Position? _lastPosition;

  DateTime? _ultimoEnvio;
  Position? _ultimaPosicionEnviada;

  ContextoRecorrido? _contexto;
  EstadoBateria? _bateria;
  DateTime? _bateriaLeidaEn;
  String? _appVersion;

  /// Inicia el seguimiento del recorrido conectado: servicio en primer plano
  /// con el GPS, señal de vida y los datos del recorrido.
  ///
  /// Si ya está siguiendo ese mismo recorrido (p. ej. reconexión tras una
  /// pausa por falta de señal), no reinicia el GPS: Android no permite volver
  /// a iniciar el servicio en primer plano con la app en segundo plano.
  Future<void> startTracking({required String driverId, required String routeId}) async {
    if (_locationSubscription != null && _activeRouteId == routeId && _driverId == driverId) {
      await _enviar();
      return;
    }

    // Cancelar tracking anterior si existe (limpia _activeRouteId, por eso
    // se asigna después).
    await stopTracking();
    _activeRouteId = routeId;
    _driverId = driverId;
    _appVersion ??= await _leerVersionApp();

    _locationSubscription = _locationService.getTrackingStream().listen(
      _alRecibirPosicion,
      onError: (error) {
        debugPrint('Error en tracking: $error');
      },
    );

    // Primera escritura inmediata y luego la revisión periódica.
    await _enviar();
    _heartbeat = Timer.periodic(PoliticaEnvioUbicacion.revisionSenalDeVida, (_) {
      if (_politica.debeEnviarSenalDeVida(ahora: _reloj(), ultimoEnvio: _ultimoEnvio)) _enviar();
    });
  }

  void _alRecibirPosicion(Position position) {
    _lastPosition = position;
    final anterior = _ultimaPosicionEnviada;
    final metros = anterior == null
        ? null
        : _locationService.calculateDistance(
            anterior.latitude,
            anterior.longitude,
            position.latitude,
            position.longitude,
          );
    final bateria = _bateria;
    if (_politica.debeEnviarPosicion(
      ahora: _reloj(),
      ultimoEnvio: _ultimoEnvio,
      metrosDesdeUltimoEnvio: metros,
      velocidad: position.speed,
      bateriaBaja: bateria != null && _politica.bateriaBaja(nivel: bateria.nivel, cargando: bateria.cargando),
    )) {
      _enviar();
    }
  }

  /// Actualiza el avance del recorrido y lo escribe de inmediato.
  Future<void> actualizarRecorrido(ContextoRecorrido contexto) async {
    _contexto = contexto;
    if (_activeRouteId != null) await _enviar();
  }

  /// La batería se lee como máximo una vez por minuto.
  Future<void> _refrescarBateria() async {
    final ahora = _reloj();
    if (_bateriaLeidaEn != null && ahora.difference(_bateriaLeidaEn!) < PoliticaEnvioUbicacion.senalDeVida) return;
    _bateriaLeidaEn = ahora;
    _bateria = await _leerBateria() ?? _bateria;
  }

  /// Escribe `driver_tracking/{driverId}` con la última posición (o solo la
  /// hora si aún no hay GPS) y el avance del recorrido.
  Future<void> _enviar() async {
    final driverId = _driverId;
    final routeId = _activeRouteId;
    if (driverId == null || routeId == null) return;
    _ultimoEnvio = _reloj();
    final position = _lastPosition;
    if (position != null) _ultimaPosicionEnviada = position;
    await _refrescarBateria();
    try {
      await _firestore.collection('driver_tracking').doc(driverId).set({
        'driverId': driverId,
        'routeId': routeId,
        if (position != null) ...{
          'latitude': position.latitude,
          'longitude': position.longitude,
          'heading': position.heading,
          'speed': position.speed,
          'accuracy': position.accuracy,
        },
        'timestamp': FieldValue.serverTimestamp(),
        'lastUpdated': _reloj().toUtc().toIso8601String(), // UTC explícito (sufijo Z)
        ...?_contexto?.toMap(),
        if (_bateria != null) 'battery': _bateria!.nivel,
        if (_appVersion != null) 'appVersion': _appVersion,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error actualizando ubicación: $e');
    }
  }

  /// Detiene el tracking en tiempo real
  Future<void> stopTracking() async {
    _heartbeat?.cancel();
    _heartbeat = null;
    _lastPosition = null;
    await _locationSubscription?.cancel(); // detiene el servicio y su notificación
    _locationSubscription = null;
    _ultimoEnvio = null;
    _ultimaPosicionEnviada = null;
    _activeRouteId = null;
    _driverId = null;
    _contexto = null;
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
