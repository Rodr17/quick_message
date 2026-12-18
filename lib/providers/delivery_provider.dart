import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:async';
import '../models/delivery.dart';
import '../models/driver_route.dart';
import '../models/payment.dart';
import '../data/delivery_repository.dart';
import '../data/payment_repository.dart';
import '../data/route_repository.dart';
import '../services/location_service.dart';
import '../services/route_planning_service.dart';
import '../services/tracking_service.dart';
import '../services/analytics_service.dart';
import '../utils/user_facing_error.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show DocumentSnapshot;

export '../data/delivery_repository.dart' show DeliveryUnavailableException, RegistroSinConexionException;

/// Estado de entregas, plan de ruta y seguimiento del conductor.
///
/// No accede a Firestore directamente: usa los repositorios de `lib/data/`,
/// que se inyectan desde `main.dart` (o dobles de prueba en tests).
class DeliveryProvider extends ChangeNotifier {
  DeliveryProvider({
    DeliveryRepository? deliveries,
    RouteRepository? routes,
    PaymentRepository? payments,
    TrackingService? tracking,
    LocationService? location,
    RoutePlanningService? planning,
  }) : _deliveries = deliveries ?? DeliveryRepository(),
       _routes = routes ?? RouteRepository(),
       _payments = payments ?? PaymentRepository(),
       _trackingService = tracking ?? TrackingService(),
       _locationService = location ?? LocationService(),
       _routePlanningService = planning ?? RoutePlanningService();

  final DeliveryRepository _deliveries;
  final RouteRepository _routes;
  final PaymentRepository _payments;
  final TrackingService _trackingService;
  final LocationService _locationService;
  final RoutePlanningService _routePlanningService;

  List<Delivery> _availableDeliveries = [];
  List<Delivery> _assignedDeliveries = [];
  List<Delivery> _completedDeliveries = [];
  List<Delivery> _pendingDeliveries = []; // Entregas aceptadas pero no entregadas
  List<Delivery> _allDriverDeliveries = [];
  List<Payment> _driverPayments = [];
  Delivery? _selectedDelivery;
  Position? _currentPosition;
  DriverRoute? _activeRoute; // Ruta activa del conductor
  bool _isLoading = false;
  String? _errorMessage;

  StreamSubscription<List<Delivery>>? _pendingDeliveriesSubscription;
  String? _currentDriverId;

  List<Delivery> get availableDeliveries => _availableDeliveries;
  List<Delivery> get assignedDeliveries => _assignedDeliveries;
  List<Delivery> get completedDeliveries => _completedDeliveries;
  List<Delivery> get pendingDeliveries => _pendingDeliveries;
  List<Delivery> get allDriverDeliveries => _allDriverDeliveries;
  List<Payment> get driverPayments => _driverPayments;
  Delivery? get selectedDelivery => _selectedDelivery;
  Position? get currentPosition => _currentPosition;
  DriverRoute? get activeRoute => _activeRoute;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Suscripciones activas por tipo de escucha (y conductor). Evita acumular
  /// listeners —cada uno cuesta lecturas en Firestore— y permite cancelarlos
  /// todos al cerrar sesión.
  final Map<String, StreamSubscription<dynamic>> _subscriptions = {};

  /// Si ya hay una suscripción activa con la misma clave (tipo + conductor),
  /// se reutiliza: cambiar de pestaña no vuelve a leer toda la colección.
  void _listen<T>(String key, Stream<T> Function() stream, void Function(T data) onData, String errorPrefix) {
    if (_subscriptions.containsKey(key)) return;
    _subscriptions[key] = stream().listen(
      onData,
      onError: (Object error, StackTrace stack) {
        // Un stream de Firestore que emite error queda cerrado: se descarta
        // para que la siguiente llamada cree uno nuevo.
        _subscriptions.remove(key)?.cancel();
        _errorMessage = UserFacingError.report(error, stack, AppAction.cargarEntregas);
        notifyListeners();
      },
    );
  }

  Future<void> _cancelAllSubscriptions() async {
    final activas = _subscriptions.values.toList();
    _subscriptions.clear();
    for (final sub in activas) {
      await sub.cancel();
    }
  }

  // Listen to available deliveries
  void listenToAvailableDeliveries() {
    _listen('available', _deliveries.watchAvailable, (List<Delivery> deliveries) {
      _availableDeliveries = deliveries;
      notifyListeners();
    }, 'Error al cargar entregas');
  }

  // Listen to driver's assigned deliveries
  void listenToDriverDeliveries(String driverId) {
    _listen('assigned:$driverId', () => _deliveries.watchActiveForDriver(driverId), (List<Delivery> deliveries) {
      _assignedDeliveries = deliveries;
      notifyListeners();
    }, 'Error al cargar tus entregas');
  }

  // Listen to driver's completed deliveries
  void listenToCompletedDeliveries(String driverId) {
    _listen('completed:$driverId', () => _deliveries.watchCompletedForDriver(driverId), (List<Delivery> deliveries) {
      _completedDeliveries = deliveries;
      notifyListeners();
    }, 'Error al cargar entregas completadas');
  }

  // Listen to driver's payment records
  void listenToDriverPayments(String driverId) {
    _listen('payments:$driverId', () => _payments.watchForDriver(driverId), (List<Payment> payments) {
      _driverPayments = payments;
      notifyListeners();
    }, 'Error al cargar pagos');
  }

  // Listen to ALL driver deliveries (for history screen)
  void listenToAllDriverDeliveries(String driverId) {
    _listen('history:$driverId', () => _deliveries.watchAllForDriver(driverId), (List<Delivery> deliveries) {
      _allDriverDeliveries = deliveries;
      notifyListeners();
    }, 'Error al cargar historial de entregas');
  }

  // Get current location
  Future<void> getCurrentLocation() async {
    _isLoading = true;
    notifyListeners();

    try {
      _currentPosition = await _locationService.getCurrentLocation();
      _isLoading = false;
      notifyListeners();
    } catch (e, st) {
      _isLoading = false;
      _errorMessage = UserFacingError.report(e, st, AppAction.ubicacion);
      notifyListeners();
    }
  }

  // Select delivery
  void selectDelivery(Delivery delivery) {
    _selectedDelivery = delivery;
    notifyListeners();
  }

  // Clear selected delivery
  void clearSelectedDelivery() {
    _selectedDelivery = null;
    notifyListeners();
  }

  /// Registra la visita. Solo con el recorrido conectado en este teléfono y
  /// que incluya la entrega ("Iniciar navegación" = conectarse); el
  /// repositorio lo vuelve a comprobar contra Firestore antes de escribir.
  /// Guarda en `completion.captura` dónde estaba el teléfono.
  Future<bool> completeDelivery(String deliveryId, DeliveryCompletion completion) async {
    final routeId = _connectedRouteId;
    final driverId = _connectedDriverId;
    if (routeId == null || driverId == null) {
      _errorMessage = RegistroSinConexionException.message;
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Buscar la entrega en las listas activas antes de completarla
      Delivery? delivery;
      for (final d in [..._pendingDeliveries, ..._assignedDeliveries]) {
        if (d.id == deliveryId) {
          delivery = d;
          break;
        }
      }

      final conCaptura = completion.conCaptura(await _capturaVisita(delivery));
      await _deliveries.complete(deliveryId, conCaptura, routeId: routeId, driverId: driverId);
      completion = conCaptura;
      _ultimaVisitaEn = DateTime.now();
      _actualizarContextoTracking(recienEntregada: deliveryId);

      // Evento Analytics
      AnalyticsService.instance.logDeliveryCompleted(
        deliveryId: deliveryId,
        deliveryType: delivery?.deliveryType.name ?? 'unknown',
        amount: delivery?.payment ?? 0,
        hasPhoto: completion.photoEvidenceUrl != null,
        hasSignature: completion.visitResult != null,
        hasQr: completion.qrScanned != null,
      );

      // Fire-and-forget: crear registro de pago sin bloquear la navegación
      if (delivery != null && delivery.driverId != null) {
        _payments
            .createPending(
              deliveryId: deliveryId,
              driverId: delivery.driverId!,
              amount: delivery.payment,
              deliveryType: delivery.deliveryType,
            )
            .catchError((Object e, StackTrace st) {
              // No se le muestra al conductor (la visita sí quedó), pero se reporta.
              debugPrint('Error al crear registro de pago: $e');
              AnalyticsService.instance.logAppError(
                action: 'crearPago',
                code: UserFacingError.codeOf(e),
                error: e,
                stack: st,
              );
            });
      }

      _isLoading = false;
      _selectedDelivery = null;
      notifyListeners();
      return true;
    } on RegistroSinConexionException {
      _isLoading = false;
      _errorMessage = RegistroSinConexionException.message;
      notifyListeners();
      return false;
    } catch (e, st) {
      _isLoading = false;
      _errorMessage = UserFacingError.report(e, st, AppAction.registrarVisita);
      notifyListeners();
      return false;
    }
  }

  /// Posición del teléfono al registrar y su distancia en línea recta al
  /// domicilio. `null` si no hay GPS: la visita se registra igual.
  Future<CapturaVisita?> _capturaVisita(Delivery? delivery) async {
    final position = await _locationService.getPositionForVisit() ?? _currentPosition;
    if (position == null) return null;
    return CapturaVisita(
      lat: position.latitude,
      lng: position.longitude,
      accuracy: position.accuracy,
      capturedAt: DateTime.now(),
      distanciaDomicilioMetros: delivery == null
          ? null
          : _locationService.calculateDistance(
              position.latitude,
              position.longitude,
              delivery.latitude,
              delivery.longitude,
            ),
    );
  }

  DateTime? _ultimaVisitaEn;

  /// Avance del recorrido conectado para el panel: visitadas/total y la
  /// siguiente parada, según el plan y las entregas pendientes en memoria.
  void _actualizarContextoTracking({String? recienEntregada}) {
    final plan = _currentPlan;
    if (_connectedRouteId == null || plan == null || plan.routeId != _connectedRouteId) return;
    final pendientes = _pendingDeliveries.map((d) => d.id).toSet()..remove(recienEntregada);
    final restantes = plan.deliveryIds.where(pendientes.contains).toList();
    _trackingService
        .actualizarRecorrido(
          ContextoRecorrido(
            routeStatus: RouteStatus.active.name,
            visited: plan.deliveryIds.length - restantes.length,
            total: plan.deliveryIds.length,
            nextDeliveryId: restantes.firstOrNull,
            lastVisitAt: _ultimaVisitaEn,
          ),
        )
        .catchError((Object e) => debugPrint('No se pudo actualizar el avance en el seguimiento: $e'));
  }

  // Check if near destination
  bool isNearDestination(Delivery delivery) {
    if (_currentPosition == null) return false;
    return _locationService.isNearDestination(_currentPosition!, delivery.latitude, delivery.longitude);
  }

  // Calculate distance to delivery
  double? getDistanceToDelivery(Delivery delivery) {
    if (_currentPosition == null) return null;
    return _locationService.calculateDistance(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      delivery.latitude,
      delivery.longitude,
    );
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // ============ MÉTODOS PARA TRACKING Y RUTAS ============

  // Aceptar entrega (cambiar estado de disponible a pendiente)
  Future<bool> acceptDelivery(String deliveryId, String driverId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Transacción en el repositorio: si otro conductor la tomó un instante
      // antes, lanza DeliveryUnavailableException con un mensaje claro.
      await _deliveries.accept(deliveryId: deliveryId, driverId: driverId);

      AnalyticsService.instance.logDeliveryAccepted(
        deliveryId: deliveryId,
        deliveryType:
            ([
              ..._availableDeliveries,
              ..._pendingDeliveries,
            ].where((d) => d.id == deliveryId).firstOrNull)?.deliveryType.name ??
            'unknown',
      );

      _isLoading = false;
      notifyListeners();
      return true;
    } on DeliveryUnavailableException catch (e) {
      _isLoading = false;
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'No se pudo aceptar la entrega. Verifica tu conexión e intenta de nuevo.';
      notifyListeners();
      return false;
    }
  }

  // Obtener entregas pendientes del conductor (aceptadas pero no entregadas)
  void listenToPendingDeliveries(String driverId) {
    // Si ya hay un listener para este mismo conductor, no crear otro
    if (_currentDriverId == driverId && _pendingDeliveriesSubscription != null) {
      return;
    }

    // Cancelar listener anterior si existe
    _pendingDeliveriesSubscription?.cancel();
    _currentDriverId = driverId;

    _pendingDeliveriesSubscription = _deliveries.watchActiveForDriver(driverId).listen(
          (deliveries) {
            _pendingDeliveries = deliveries;

            // Ordenar por proximidad a la ubicación actual
            if (_currentPosition != null) {
              debugPrint(
                '📍 Ordenando por proximidad desde: ${_currentPosition!.latitude}, ${_currentPosition!.longitude}',
              );
              _pendingDeliveries.sort((a, b) {
                final distA = _locationService.calculateDistance(
                  _currentPosition!.latitude,
                  _currentPosition!.longitude,
                  a.latitude,
                  a.longitude,
                );
                final distB = _locationService.calculateDistance(
                  _currentPosition!.latitude,
                  _currentPosition!.longitude,
                  b.latitude,
                  b.longitude,
                );
                return distA.compareTo(distB);
              });
            }

            notifyListeners();
          },
          onError: (Object error, StackTrace stack) {
            debugPrint('❌ ERROR al cargar entregas pendientes: $error');
            // Un stream de Firestore que emite error queda cerrado. Se descarta
            // para que la siguiente llamada (p. ej. tras volver a iniciar
            // sesión) cree uno nuevo en lugar de reutilizar uno muerto.
            _pendingDeliveriesSubscription?.cancel();
            _pendingDeliveriesSubscription = null;
            _currentDriverId = null;
            _errorMessage = UserFacingError.report(error, stack, AppAction.cargarEntregas);
            notifyListeners();
          },
        );
  }

  /// Limpia el estado del conductor al cerrar sesión: cancela listeners y
  /// borra listas para que el siguiente usuario no vea datos del anterior.
  Future<void> resetForSignOut() async {
    // Cerrar sesión con el recorrido conectado lo deja en pausa (con sesión,
    // antes de que las reglas dejen de permitir escribir).
    await disconnectRoute(PauseReason.cierreSesion);
    await _cancelAllSubscriptions();
    await _pendingDeliveriesSubscription?.cancel();
    _pendingDeliveriesSubscription = null;
    _currentDriverId = null;
    await _trackingService.stopTracking();
    _availableDeliveries = [];
    _assignedDeliveries = [];
    _completedDeliveries = [];
    _pendingDeliveries = [];
    _allDriverDeliveries = [];
    _driverPayments = [];
    _selectedDelivery = null;
    _activeRoute = null;
    _currentPlan = null;
    _errorMessage = null;
    notifyListeners();
  }

  // ============ PLAN DE RUTA (calculado en el servidor) ============

  DriverRoute? _currentPlan; // plan vigente (planned/active) del conductor
  DriverRoute? get currentPlan => _currentPlan;

  /// Escucha el plan vigente del conductor. Es la única fuente del mapa: el
  /// trazo ya viene calculado, así que dibujar no hace llamadas a Google.
  void listenToCurrentPlan(String driverId) {
    _listen('plan:$driverId', () => _routes.watchCurrentPlan(driverId), (DriverRoute? plan) {
      _currentPlan = plan;
      _reconnectIfPausedBySignalLoss(plan);
      notifyListeners();
    }, 'Error al cargar el plan de ruta');
  }

  /// El plan vigente sirve mientras sus paradas restantes sigan entre las
  /// pendientes del conductor (comprobación local, sin lecturas).
  bool get isCurrentPlanValid {
    final plan = _currentPlan;
    if (plan == null) return false;
    final remaining = plan.deliveryIds.skip(plan.currentDeliveryIndex).toList();
    if (remaining.isEmpty) return false;
    final pendingIds = _pendingDeliveries.map((d) => d.id).toSet();
    return remaining.every(pendingIds.contains);
  }

  /// Devuelve el ID del plan a navegar. Reutiliza el vigente si sigue válido;
  /// si no, lo pide al servidor, que elige hasta 40 paradas, las ordena,
  /// calcula el trazo y lo guarda.
  Future<String?> planRoute({bool force = false}) async {
    if (!force && isCurrentPlanValid) return _currentPlan!.routeId;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      if (_currentPosition == null) await getCurrentLocation();
      if (_currentPosition == null) {
        throw RoutePlanningException('No se pudo obtener tu ubicación. Activa el GPS e intenta de nuevo.');
      }
      final result = await _routePlanningService.planRoute(
        latitude: _currentPosition!.latitude,
        longitude: _currentPosition!.longitude,
        force: force,
      );
      return result.routeId;
    } catch (e, st) {
      _errorMessage = UserFacingError.report(e, st, AppAction.planearRuta);
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ============ CONEXIÓN DEL RECORRIDO ============
  //
  // "Iniciar navegación" = conectarse. Mientras está conectado, el recorrido
  // está `active` y se envía ubicación + señal de vida. Salir (con
  // confirmación), cerrar sesión o perder la señal lo deja `paused` y sus
  // entregas vuelven a `pendiente`.

  String? _connectedRouteId; // recorrido conectado en este teléfono
  String? _connectedDriverId;
  String? get connectedRouteId => _connectedRouteId;

  /// Conecta el recorrido: lo activa (startedAt solo la primera vez), pasa sus
  /// entregas pendientes a `enRuta` y empieza la ubicación + señal de vida.
  Future<bool> connectRoute(DriverRoute route, String driverId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final planIds = route.deliveryIds.toSet();
      // Todas las no entregadas del plan (pendiente o enRuta): si la lista
      // local aún no refleja que el servidor las regresó a pendiente, se
      // escriben igual y no quedan desfasadas.
      final toEnRoute = _pendingDeliveries
          .where((d) => d.status != DeliveryStatus.entregada && planIds.contains(d.id))
          .map((d) => d.id);
      await _routes.activate(routeId: route.routeId, firstStart: route.startedAt == null, pendingDeliveryIds: toEnRoute);

      await _locationService.requestNotificationPermission();
      await _trackingService.setRouteActive(driverId: driverId, routeId: route.routeId);
      await _trackingService.startTracking(driverId: driverId, routeId: route.routeId);
      _connectedRouteId = route.routeId;
      _connectedDriverId = driverId;
      _actualizarContextoTracking();

      AnalyticsService.instance.logRouteStarted(deliveryId: route.routeId);
      return true;
    } catch (e, st) {
      _errorMessage = UserFacingError.report(e, st, AppAction.conectarRecorrido);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Desconecta el recorrido conectado (si hay): `paused` con motivo, entregas
  /// `enRuta` de vuelta a `pendiente`, y se detienen y borran la ubicación y
  /// la señal de vida. Idempotente.
  Future<void> disconnectRoute(PauseReason reason) async {
    final routeId = _connectedRouteId;
    final driverId = _connectedDriverId;
    _connectedRouteId = null;
    _connectedDriverId = null;
    if (routeId == null || driverId == null) return;

    try {
      await _trackingService.clearTracking(driverId);
      final enRoute = _pendingDeliveries
          .where((d) => d.status == DeliveryStatus.enRuta && d.routeId == routeId)
          .map((d) => d.id);
      await _routes.pause(routeId: routeId, reason: reason, enRouteDeliveryIds: enRoute);
    } catch (e) {
      // Si falla la red, el servidor lo pausa al dejar de recibir la señal.
      debugPrint('No se pudo pausar el recorrido $routeId: $e');
    }
    _activeRoute = null;
    notifyListeners();
  }

  bool _reconnecting = false;

  /// El servidor pausa el recorrido si deja de recibir la señal de vida (p. ej.
  /// una zona sin cobertura). Si este teléfono sigue conectado a ese recorrido,
  /// en cuanto vuelve a recibir el cambio, lo reactiva solo: el conductor
  /// nunca dejó de navegar.
  Future<void> _reconnectIfPausedBySignalLoss(DriverRoute? plan) async {
    final driverId = _connectedDriverId;
    if (_reconnecting ||
        plan == null ||
        driverId == null ||
        plan.routeId != _connectedRouteId ||
        plan.status != RouteStatus.paused ||
        plan.pauseReason != PauseReason.sinSenal.value) {
      return;
    }
    _reconnecting = true;
    try {
      await connectRoute(plan, driverId);
    } finally {
      _reconnecting = false;
    }
  }

  /// Completa el recorrido y desconecta (ubicación y señal se detienen y borran).
  Future<void> finishRoute(String routeId, String driverId) async {
    await _routes.complete(routeId);
    await _trackingService.setRouteCompleted(driverId: driverId, routeId: routeId);
    await _trackingService.clearTracking(driverId);
    _connectedRouteId = null;
    _connectedDriverId = null;
    _activeRoute = null;
    notifyListeners();
  }

  /// Ruta por ID (la pantalla de navegación no accede a Firestore).
  Future<DriverRoute?> loadRoute(String routeId) => _routes.getById(routeId);

  /// Entregas del plan en su orden: usa las que ya están en memoria y solo
  /// lee de Firestore las que falten (p. ej. ya entregadas en esta ruta).
  Future<List<Delivery>> loadRouteDeliveries(DriverRoute route) async {
    final known = {for (final d in _pendingDeliveries) d.id: d};
    final missing = route.deliveryIds.where((id) => !known.containsKey(id)).toList();
    if (missing.isNotEmpty) known.addAll(await _deliveries.getByIds(missing));
    return route.deliveryIds.where(known.containsKey).map((id) => known[id]!).toList();
  }

  /// Guarda el avance sin bloquear al conductor si falla la red.
  void saveRouteProgress(String routeId, int currentDeliveryIndex) {
    _actualizarContextoTracking();
    _routes
        .saveProgress(routeId, currentDeliveryIndex)
        .catchError((Object e) => debugPrint('No se pudo guardar el avance de la ruta: $e'));
  }


  // Stream de ubicación del conductor para el tracking
  Stream<DocumentSnapshot> getDriverLocationStream(String driverId) {
    return _trackingService.getDriverLocationStream(driverId);
  }

  // Marcar llegada a una entrega.
  //
  // Acepta las coordenadas de la entrega para que el panel web muestre
  // al conductor exactamente ahí (no donde estaba el GPS antes).
  Future<bool> markArrival(
    String driverId,
    String deliveryId, {
    double? lat,
    double? lng,
  }) async {
    try {
      await _trackingService.markArrival(
        driverId: driverId,
        deliveryId: deliveryId,
        deliveryLat: lat,
        deliveryLng: lng,
      );
      notifyListeners();
      return true;
    } catch (e, st) {
      _errorMessage = UserFacingError.report(e, st, AppAction.registrarLlegada);
      notifyListeners();
      return false;
    }
  }

  // Marcar salida de una entrega.
  //
  // Si se pasa la siguiente entrega, actualiza la posición GPS para que
  // el panel muestre al conductor moviéndose hacia el siguiente destino.
  Future<bool> markDeparture(
    String driverId,
    String deliveryId, {
    double? nextLat,
    double? nextLng,
  }) async {
    try {
      await _trackingService.markDeparture(
        driverId: driverId,
        deliveryId: deliveryId,
        nextLat: nextLat,
        nextLng: nextLng,
      );
      notifyListeners();
      return true;
    } catch (e, st) {
      _errorMessage = UserFacingError.report(e, st, AppAction.registrarSalida);
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _cancelAllSubscriptions();
    _pendingDeliveriesSubscription?.cancel();
    super.dispose();
  }
}
