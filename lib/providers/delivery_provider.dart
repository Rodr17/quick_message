import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:async';
import '../models/delivery.dart';
import '../models/driver_route.dart';
import '../models/payment.dart';
import '../services/firestore_service.dart';
import '../services/location_service.dart';
import '../services/route_planning_service.dart';
import '../services/tracking_service.dart';
import '../services/analytics_service.dart';
import '../utils/firestore_client.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class DeliveryProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  final LocationService _locationService = LocationService();
  final RoutePlanningService _routePlanningService = RoutePlanningService();
  final TrackingService _trackingService = TrackingService();
  final FirebaseFirestore _firestore = FirestoreClient.instance;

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

  StreamSubscription<QuerySnapshot>? _pendingDeliveriesSubscription;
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
      onError: (error) {
        // Un stream de Firestore que emite error queda cerrado: se descarta
        // para que la siguiente llamada cree uno nuevo.
        _subscriptions.remove(key)?.cancel();
        _errorMessage = '$errorPrefix: $error';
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
    _listen('available', _firestoreService.getAvailableDeliveries, (List<Delivery> deliveries) {
      _availableDeliveries = deliveries;
      notifyListeners();
    }, 'Error al cargar entregas');
  }

  // Listen to driver's assigned deliveries
  void listenToDriverDeliveries(String driverId) {
    _listen('assigned:$driverId', () => _firestoreService.getDriverDeliveries(driverId), (List<Delivery> deliveries) {
      _assignedDeliveries = deliveries;
      notifyListeners();
    }, 'Error al cargar tus entregas');
  }

  // Listen to driver's completed deliveries
  void listenToCompletedDeliveries(String driverId) {
    _listen('completed:$driverId', () => _firestoreService.getDriverCompletedDeliveries(driverId), (List<Delivery> deliveries) {
      _completedDeliveries = deliveries;
      notifyListeners();
    }, 'Error al cargar entregas completadas');
  }

  // Listen to driver's payment records
  void listenToDriverPayments(String driverId) {
    _listen('payments:$driverId', () => _firestoreService.getDriverPayments(driverId), (List<Payment> payments) {
      _driverPayments = payments;
      notifyListeners();
    }, 'Error al cargar pagos');
  }

  // Listen to ALL driver deliveries (for history screen)
  void listenToAllDriverDeliveries(String driverId) {
    _listen('history:$driverId', () => _firestoreService.getAllDriverDeliveries(driverId), (List<Delivery> deliveries) {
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
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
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

  // Assign delivery to driver
  Future<bool> assignDelivery(String deliveryId, String driverId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _firestoreService.assignDelivery(deliveryId, driverId);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  // Complete delivery
  Future<bool> completeDelivery(String deliveryId, DeliveryCompletion completion) async {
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

      await _firestoreService.completeDelivery(deliveryId, completion);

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
        _firestoreService
            .createPayment(
              deliveryId: deliveryId,
              driverId: delivery.driverId!,
              amount: delivery.payment,
              deliveryType: delivery.deliveryType,
            )
            .catchError((e) {
              debugPrint('Error al crear registro de pago: $e');
            });
      }

      _isLoading = false;
      _selectedDelivery = null;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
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
      // Transacción: confirma en el servidor que sigue disponible antes de
      // tomarla. Si otro conductor la aceptó un instante antes, el conductor
      // ve un mensaje claro en vez de un error de permisos.
      final ref = _firestore.collection('deliveries').doc(deliveryId);
      await _firestore.runTransaction((tx) async {
        final snapshot = await tx.get(ref);
        if (!snapshot.exists || snapshot.data()?['status'] != DeliveryStatus.disponible.name) {
          throw const DeliveryUnavailableException();
        }
        tx.update(ref, {
          'status': DeliveryStatus.pendiente.name,
          'driverId': driverId,
          'acceptedAt': FieldValue.serverTimestamp(),
        });
      });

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
    debugPrint('🔍 DEBUG: Iniciando listener para driverId: $driverId');

    // Si ya hay un listener para este mismo conductor, no crear otro
    if (_currentDriverId == driverId && _pendingDeliveriesSubscription != null) {
      debugPrint('⚠️ Ya existe un listener activo para este conductor');
      return;
    }

    // Cancelar listener anterior si existe
    _pendingDeliveriesSubscription?.cancel();
    _currentDriverId = driverId;

    _pendingDeliveriesSubscription = _firestore
        .collection('deliveries')
        .where('driverId', isEqualTo: driverId)
        .where('status', whereIn: [DeliveryStatus.pendiente.name, DeliveryStatus.enRuta.name])
        .snapshots()
        .listen(
          (snapshot) {
            debugPrint('🔍 DEBUG: Recibido snapshot con ${snapshot.docs.length} documentos');

            for (var doc in snapshot.docs) {
              final data = doc.data();
              debugPrint('📦 Entrega: ${doc.id}');
              debugPrint('  - status: ${data['status']}');
              debugPrint('  - driverId: ${data['driverId']}');
              debugPrint('  - debtorName: ${data['debtorName']}');
            }

            _pendingDeliveries = snapshot.docs.map((doc) => Delivery.fromFirestore(doc)).toList();

            debugPrint('✅ Total entregas pendientes cargadas: ${_pendingDeliveries.length}');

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
            } else {
              debugPrint('⚠️ No hay ubicación actual para ordenar');
            }

            notifyListeners();
          },
          onError: (error) {
            debugPrint('❌ ERROR al cargar entregas pendientes: $error');
            // Un stream de Firestore que emite error queda cerrado. Se descarta
            // para que la siguiente llamada (p. ej. tras volver a iniciar
            // sesión) cree uno nuevo en lugar de reutilizar uno muerto.
            _pendingDeliveriesSubscription?.cancel();
            _pendingDeliveriesSubscription = null;
            _currentDriverId = null;
            _errorMessage = 'Error al cargar entregas pendientes: $error';
            notifyListeners();
          },
        );
  }

  /// Limpia el estado del conductor al cerrar sesión: cancela listeners y
  /// borra listas para que el siguiente usuario no vea datos del anterior.
  Future<void> resetForSignOut() async {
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
    _listen(
      'plan:$driverId',
      () => _firestore
          .collection('driver_routes')
          .where('driverId', isEqualTo: driverId)
          .where('status', whereIn: [RouteStatus.planned.name, RouteStatus.active.name])
          .snapshots(),
      (QuerySnapshot<Map<String, dynamic>> snapshot) {
        final plans = snapshot.docs.map(DriverRoute.fromFirestore).where((r) => r.isServerPlan).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _currentPlan = plans.isEmpty ? null : plans.first;
        notifyListeners();
      },
      'Error al cargar el plan de ruta',
    );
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
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Iniciar ruta activa con tracking
  Future<bool> startRoute(String routeId, String driverId, {required List<String> deliveryIds}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Ruta activa y entregas "en ruta" en una sola escritura agrupada
      // (antes: una escritura por entrega, en serie).
      final batch = _firestore.batch();
      batch.update(_firestore.collection('driver_routes').doc(routeId), {
        'status': RouteStatus.active.name,
        'startedAt': FieldValue.serverTimestamp(),
      });
      final pendingIds = _pendingDeliveries
          .where((d) => d.status == DeliveryStatus.pendiente)
          .map((d) => d.id)
          .toSet();
      for (final id in deliveryIds.where(pendingIds.contains)) {
        batch.update(_firestore.collection('deliveries').doc(id), {'status': DeliveryStatus.enRuta.name});
      }
      await batch.commit();

      // Iniciar tracking en tiempo real con estado "en ruta" desde el inicio.
      await _trackingService.setRouteActive(driverId: driverId, routeId: routeId);
      await _trackingService.startTracking(driverId: driverId, routeId: routeId);

      AnalyticsService.instance.logRouteStarted(deliveryId: routeId);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Error al iniciar ruta: $e';
      notifyListeners();
      return false;
    }
  }

  // Detener tracking de ruta
  Future<void> stopRouteTracking() async {
    await _trackingService.stopTracking();
    _activeRoute = null;
    notifyListeners();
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
    } catch (e) {
      _errorMessage = 'Error al marcar llegada: $e';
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
    } catch (e) {
      _errorMessage = 'Error al marcar salida: $e';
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

/// La entrega ya no está disponible (otro conductor la aceptó o se reasignó).
class DeliveryUnavailableException implements Exception {
  const DeliveryUnavailableException();
  String get message => 'Esta entrega ya no está disponible: otro conductor la aceptó.';
}
