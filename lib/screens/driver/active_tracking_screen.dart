import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:quick_message/config/app_spacing.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../utils/firestore_client.dart';
import '../../providers/delivery_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/delivery.dart';
import '../../models/driver_route.dart';
import '../../services/analytics_service.dart';
import '../../services/tracking_service.dart';
import '../delivery/delivery_details_screen.dart';

class ActiveTrackingScreen extends StatefulWidget {
  final String routeId;

  const ActiveTrackingScreen({super.key, required this.routeId});

  @override
  State<ActiveTrackingScreen> createState() => _ActiveTrackingScreenState();
}

class _ActiveTrackingScreenState extends State<ActiveTrackingScreen> {
  DriverRoute? _activeRoute;
  Delivery? _currentDelivery;
  bool _isInitialized = false;
  bool _isCompletingDelivery = false;
  String? _errorMessage;

  // ── Simulador de ruta (sólo en debug) ───────────────────────────────────
  bool _isSimulating = false;
  double _simSpeed = 5.0;

  // ── Proximidad al destino ──────────────────────────────────────────────────
  bool _isNearDestination = false;
  StreamSubscription<RemainingTimeOrDistanceChangedEvent>? _distanceSub;

  // ── Control de limpieza del SDK ───────────────────────────────────────────
  bool _navigatorCleaned = false;
  bool _isTransitioning = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeRoute();
    });
  }

  Future<void> _initializeRoute() async {
    final authProvider = context.read<AuthProvider>();
    final deliveryProvider = context.read<DeliveryProvider>();
    final driverId = authProvider.firebaseUser!.uid;

    try {
      // 1. Cargar ruta desde Firestore
      final routeDoc = await FirestoreClient.instance.collection('driver_routes').doc(widget.routeId).get();

      if (!routeDoc.exists || !mounted) {
        if (mounted) Navigator.pop(context);
        return;
      }

      final route = DriverRoute.fromFirestore(routeDoc);

      // 2. Entregas del plan en su orden. Se toman de las que la app ya tiene
      //    en memoria (listener de pendientes); solo se leen de Firestore las
      //    que falten (p. ej. ya entregadas en esta misma ruta).
      final known = {for (final d in deliveryProvider.pendingDeliveries) d.id: d};
      final missingIds = route.deliveryIds.where((id) => !known.containsKey(id)).toList();
      final missingDocs = await Future.wait(
        missingIds.map((id) => FirestoreClient.instance.collection('deliveries').doc(id).get()),
      );
      for (final doc in missingDocs.where((d) => d.exists)) {
        known[doc.id] = Delivery.fromFirestore(doc);
      }
      final allDeliveries = route.deliveryIds.where(known.containsKey).map((id) => known[id]!).toList();

      // Solo las pendientes/en ruta (no entregadas aún)
      final pendingDeliveries = allDeliveries.where((d) => d.status != DeliveryStatus.entregada).toList();

      if (pendingDeliveries.isEmpty) {
        if (mounted) Navigator.pop(context);
        return;
      }

      // 3. Mostrar ToS de Navigation SDK si no ha sido aceptado aún
      if (!await GoogleMapsNavigator.areTermsAccepted()) {
        if (!mounted) return;
        final accepted = await GoogleMapsNavigator.showTermsAndConditionsDialog(
          'Quick Message D2D',
          'Condiciones de Servicio - Navegación',
        );
        if (!accepted) {
          if (mounted) {
            setState(() => _errorMessage = 'Debes aceptar las condiciones de servicio para usar la navegación.');
          }
          return;
        }
      }

      // 4. Inicializar sesión de navegación (Navigation SDK)
      await GoogleMapsNavigator.initializeNavigationSession();

      // 5. Navegar solo a la siguiente parada. El SDK admite máx. 25 paradas
      //    por llamada y cobra por parada: una a la vez nunca toca el límite
      //    y es el cobro mínimo. Al terminar cada entrega se carga la siguiente.
      final routeStatus = await _setDestination(pendingDeliveries.first);
      if (routeStatus != NavigationRouteStatus.statusOk) {
        throw Exception(_routeStatusMessage(routeStatus));
      }

      // 6. Iniciar guía de giro a giro
      await GoogleMapsNavigator.startGuidance();

      // 7. Iniciar tracking en Firebase
      await deliveryProvider.startRoute(widget.routeId, driverId, deliveryIds: route.deliveryIds);
      AnalyticsService.instance.logDeliveryStarted(
        deliveryId: widget.routeId,
        deliveryType: pendingDeliveries.isNotEmpty ? pendingDeliveries.first.deliveryType.name : 'unknown',
      );

      // 8. Escuchar llegadas a cada parada
      GoogleMapsNavigator.setOnArrivalListener(_onArrival);

      // 9. Escuchar distancia restante del SDK para detectar proximidad (50 m)
      _distanceSub = GoogleMapsNavigator.setOnRemainingTimeOrDistanceChangedListener(
        _onRemainingDistanceChanged,
        remainingDistanceThresholdMeters: 50,
      );

      if (!mounted) return;
      setState(() {
        _activeRoute = route.copyWith(deliveries: allDeliveries);
        _currentDelivery = pendingDeliveries.first;
        _isInitialized = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.toString());
      }
    }
  }

  /// Carga una sola parada como destino del Navigation SDK.
  Future<NavigationRouteStatus> _setDestination(Delivery delivery) {
    return GoogleMapsNavigator.setDestinations(
      Destinations(
        waypoints: [
          NavigationWaypoint.withLatLngTarget(
            title: delivery.debtorName,
            target: LatLng(latitude: delivery.latitude, longitude: delivery.longitude),
          ),
        ],
        displayOptions: NavigationDisplayOptions(
          showStopSigns: true,
          showTrafficLights: true,
          showDestinationMarkers: true,
        ),
        routingOptions: RoutingOptions(travelMode: NavigationTravelMode.driving, avoidFerries: true),
      ),
    );
  }

  /// Mensaje para el conductor según la causa real (antes todo se reportaba
  /// como "verifica tu conexión y el API key").
  String _routeStatusMessage(NavigationRouteStatus status) => switch (status) {
    NavigationRouteStatus.networkError => 'Sin conexión para calcular la ruta. Verifica tu internet e intenta de nuevo.',
    NavigationRouteStatus.routeNotFound => 'No se encontró un camino en auto hacia esta entrega.',
    NavigationRouteStatus.locationUnavailable ||
    NavigationRouteStatus.locationUnknown => 'No se pudo obtener tu ubicación. Activa el GPS e intenta de nuevo.',
    NavigationRouteStatus.quotaExceeded ||
    NavigationRouteStatus.quotaCheckFailed => 'El servicio de navegación está saturado. Intenta en unos minutos.',
    NavigationRouteStatus.apiKeyNotAuthorized => 'La navegación no está autorizada para esta app. Contacta a soporte.',
    NavigationRouteStatus.waypointError ||
    NavigationRouteStatus.duplicateWaypointsError ||
    NavigationRouteStatus.noWaypointsError => 'La ubicación de la entrega no es válida. Repórtala a soporte.',
    _ => 'No se pudo calcular la ruta (${status.name}). Intenta de nuevo.',
  };

  void _onRemainingDistanceChanged(RemainingTimeOrDistanceChangedEvent event) {
    if (!mounted || _isNearDestination) return;
    if (event.remainingDistance <= 50) {
      setState(() => _isNearDestination = true);
    }
  }

  /// Se llama automáticamente al llegar a cada parada
  void _onArrival(OnArrivalEvent event) {
    if (!mounted || _currentDelivery == null) return;
    // El SDK confirma la llegada → mostrar el botón de registro
    setState(() => _isNearDestination = true);

    // Actualizar tracking en Firestore con las coordenadas de la entrega
    // para que el panel web muestre al conductor exactamente en el domicilio
    // (no en la última posición GPS antes de llegar, que puede tener 30-50m
    // de error).
    final delivery = _currentDelivery!;
    TrackingService().markArrival(
      driverId: context.read<AuthProvider>().firebaseUser!.uid,
      deliveryId: delivery.id,
      deliveryLat: delivery.latitude,
      deliveryLng: delivery.longitude,
    );
  }

  Future<void> _completeCurrentDelivery() async {
    if (_currentDelivery == null || _isCompletingDelivery) return;

    // Captura local para evitar null check si el estado cambia durante awaits
    final delivery = _currentDelivery!;

    // Activar overlay ANTES de navegar: cuando el usuario regrese con pop,
    // el widget tree ya tiene el ColoredBox blanco sobre el NavigationView,
    // evitando el destello negro del SDK al revelar la pantalla de fondo.
    setState(() {
      _isCompletingDelivery = true;
      _isTransitioning = true;
    });

    // Pausar guía de voz mientras se captura evidencia
    await GoogleMapsNavigator.setAudioGuidance(
      NavigationAudioGuidanceSettings(
        isBluetoothAudioEnabled: false,
        isVibrationEnabled: false,
        guidanceType: NavigationAudioGuidanceType.silent,
      ),
    );

    if (!mounted) return;

    final completed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => DeliveryDetailsScreen(deliveryId: delivery.id)),
    );

    if (!mounted) return;

    // Reanudar guía de voz
    await GoogleMapsNavigator.setAudioGuidance(
      NavigationAudioGuidanceSettings(
        isBluetoothAudioEnabled: true,
        isVibrationEnabled: true,
        guidanceType: NavigationAudioGuidanceType.alertsAndGuidance,
      ),
    );

    if (completed == true) {
      await _advanceToNextDelivery();
    } else {
      // Usuario canceló: quitar overlay y resetear estado
      setState(() {
        _isCompletingDelivery = false;
        _isTransitioning = false;
      });
    }
  }

  Future<void> _advanceToNextDelivery() async {
    if (_activeRoute == null || _currentDelivery == null) {
      if (mounted) setState(() => _isTransitioning = false);
      return;
    }

    try {
      final currentId = _currentDelivery!.id;
      final currentIndex = _activeRoute!.deliveries.indexWhere((d) => d.id == currentId);
      final driverId = context.read<AuthProvider>().firebaseUser!.uid;

      // Marcar como entregada localmente
      final updatedDeliveries = _activeRoute!.deliveries.map((d) {
        if (d.id == currentId) {
          return d.copyWith(status: DeliveryStatus.entregada, completedAt: DateTime.now());
        }
        return d;
      }).toList();

      // Avanzar al siguiente waypoint en el Navigation SDK
      final isLastStop = currentIndex == _activeRoute!.deliveries.length - 1;
      final nextDelivery = updatedDeliveries.where((d) => d.status != DeliveryStatus.entregada).firstOrNull;
      if (!isLastStop && nextDelivery != null) {
        final status = await _setDestination(nextDelivery);
        if (status == NavigationRouteStatus.statusOk) {
          await GoogleMapsNavigator.startGuidance();
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_routeStatusMessage(status)), backgroundColor: AppColors.errorRed),
          );
        }
        // La nueva ruta termina la simulación anterior: si estaba activa,
        // se reanuda sobre el siguiente tramo (antes el conductor "se quedaba
        // quieto" aunque el botón indicara que seguía simulando).
        if (_isSimulating) {
          await GoogleMapsNavigator.simulator.simulateLocationsAlongExistingRouteWithOptions(
            SimulationOptions(speedMultiplier: _simSpeed),
          );
        }
      }

      // Persistir el avance de la ruta y regresar el seguimiento a "en ruta"
      // (no se espera: un fallo de red no debe bloquear al conductor).
      FirestoreClient.instance
          .collection('driver_routes')
          .doc(widget.routeId)
          .update({'currentDeliveryIndex': currentIndex + 1})
          .catchError((Object e) => debugPrint('No se pudo guardar el avance de la ruta: $e'));
      TrackingService().markDeparture(driverId: driverId, deliveryId: currentId);

      final remainingDeliveries = updatedDeliveries.where((d) => d.status != DeliveryStatus.entregada).toList();

      if (!mounted) return;
      setState(() {
        _activeRoute = _activeRoute!.copyWith(deliveries: updatedDeliveries, currentDeliveryIndex: currentIndex + 1);
        _currentDelivery = remainingDeliveries.isEmpty ? null : remainingDeliveries.first;
        _isCompletingDelivery = false;
        _isNearDestination = false;
        // Si hay más entregas, quitar overlay. Si es la última, _completeRoute lo cierra.
        if (remainingDeliveries.isNotEmpty) _isTransitioning = false;
      });

      if (remainingDeliveries.isEmpty) {
        await _completeRoute();
      }
    } finally {
      // Garantizar que el overlay nunca quede atascado
      if (mounted && _isTransitioning) {
        setState(() => _isTransitioning = false);
      }
    }
  }

  // ── Métodos del simulador ──────────────────────────────────────────────

  Future<void> _toggleSimulation() async {
    if (_isSimulating) {
      await GoogleMapsNavigator.simulator.pauseSimulation();
      setState(() => _isSimulating = false);
    } else {
      await GoogleMapsNavigator.simulator.simulateLocationsAlongExistingRouteWithOptions(
        SimulationOptions(speedMultiplier: _simSpeed),
      );
      setState(() => _isSimulating = true);
    }
  }

  Future<void> _changeSimSpeed(double speed) async {
    setState(() => _simSpeed = speed);
    if (_isSimulating) {
      await GoogleMapsNavigator.simulator.pauseSimulation();
      await GoogleMapsNavigator.simulator.simulateLocationsAlongExistingRouteWithOptions(
        SimulationOptions(speedMultiplier: speed),
      );
    }
  }

  Future<void> _completeRoute() async {
    final deliveryProvider = context.read<DeliveryProvider>();
    final authProvider = context.read<AuthProvider>();
    final driverId = authProvider.firebaseUser!.uid;

    // Cancelar streams antes del cleanup para evitar errores en listeners
    await _distanceSub?.cancel();
    _distanceSub = null;

    await FirestoreClient.instance.collection('driver_routes').doc(widget.routeId).update({
      'status': RouteStatus.completed.name,
      'completedAt': FieldValue.serverTimestamp(),
    });

    // Marcar `status='completed'` y limpiar el doc `driver_tracking/{driverId}`
    // para que el panel web deje de mostrar al conductor en vivo.
    final trackingService = TrackingService();
    await trackingService.setRouteCompleted(driverId: driverId, routeId: widget.routeId);
    await trackingService.clearTracking(driverId);

    await deliveryProvider.stopRouteTracking();
    if (!_navigatorCleaned) {
      _navigatorCleaned = true;
      await GoogleMapsNavigator.stopGuidance();
      await GoogleMapsNavigator.cleanup();
    }

    if (!mounted) return;

    // Quitar el overlay blanco DESPUÉS del cleanup — ya no hay pantalla negra del SDK
    setState(() => _isTransitioning = false);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: AppColors.primaryGreen, size: 32),
            SizedBox(width: 12),
            Text('¡Ruta Completada!'),
          ],
        ),
        content: const Text('Has completado todas las entregas de esta ruta. ¡Excelente trabajo!'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context); // cerrar diálogo
              Navigator.pop(context); // volver al mapa
            },
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }

  // ─── BUILD ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_errorMessage != null) return _buildErrorState();
    if (!_isInitialized) return _buildLoadingState();

    final completedCount = _activeRoute!.deliveries.where((d) => d.status == DeliveryStatus.entregada).length;
    final totalCount = _activeRoute!.deliveries.length;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // Vista de navegación embebida (ocupa toda la pantalla)
            Column(
              children: [
                Expanded(
                  child: GoogleMapsNavigationView(
                    initialNavigationUIEnabledPreference: NavigationUIEnabledPreference.automatic,
                    onViewCreated: (GoogleNavigationViewController controller) async {
                      await controller.setMyLocationEnabled(true);
                      await controller.setSpeedLimitIconEnabled(true);
                      await controller.setSpeedometerEnabled(true);
                    },
                  ),
                ),
                // Panel inferior anclado fuera del Stack para que no flote
                _buildDeliveryPanel(completedCount, totalCount),
              ],
            ),

            // ── Panel de simulación (sólo en debug) ──────────────────────────
            if (kDebugMode)
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                right: 8,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FloatingActionButton.small(
                      heroTag: 'sim_toggle',
                      backgroundColor: _isSimulating ? Colors.orange.shade700 : AppColors.primaryGreen,
                      onPressed: _isInitialized ? _toggleSimulation : null,
                      child: Icon(_isSimulating ? Icons.pause : Icons.play_arrow, color: Colors.white),
                    ),
                    if (_isSimulating) ...[
                      SizedBox(height: 6.h),
                      ...[1.0, 2.0, 5.0, 10.0].map((speed) {
                        final selected = _simSpeed == speed;
                        return Padding(
                          padding: EdgeInsets.only(bottom: 4.h),
                          child: FloatingActionButton.small(
                            heroTag: 'sim_speed_$speed',
                            backgroundColor: selected ? AppColors.primaryGreen : Colors.white,
                            elevation: selected ? 4 : 2,
                            onPressed: () => _changeSimSpeed(speed),
                            child: Text(
                              '${speed.toInt()}×',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                color: selected ? Colors.white : Colors.black87,
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),

            // ── Overlay de transición entre paradas ──────────────────────────
            if (_isTransitioning)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.white,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(AppColors.primaryGreen)),
                        SizedBox(height: 16.h),
                        Text('Actualizando ruta…', style: AppTextStyles.bodyMedium),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Iniciando navegación…'),
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
      ),
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(AppColors.primaryGreen)),
            SizedBox(height: 16),
            Text('Calculando ruta óptima…'),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Error de navegación'),
        backgroundColor: AppColors.errorRed,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24.r),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AppColors.errorRed, size: 64),
              SizedBox(height: 16.h),
              Text(_errorMessage ?? 'Error desconocido', textAlign: TextAlign.center, style: AppTextStyles.bodyMedium),
              SizedBox(height: 24.h),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Volver'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeliveryPanel(int completedCount, int totalCount) {
    return Container(
      padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 20.h),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .1), blurRadius: 8.r, offset: const Offset(0, -2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Barra de progreso con degradado
          Row(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Container(
                      height: 6.h,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD9D9D9),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: totalCount > 0 ? completedCount / totalCount : 0),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.bounceInOut,
                      builder: (_, value, _) => FractionallySizedBox(
                        widthFactor: value,
                        child: Container(
                          height: 6.h,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.centerRight,
                              end: Alignment.centerLeft,
                              colors: [AppColors.primaryGreen, AppColors.secondaryYellow],
                            ),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                '$completedCount/$totalCount entregas',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.primaryGreen, fontWeight: FontWeight.bold),
              ),
            ],
          ),

          if (_currentDelivery != null) ...[
            SizedBox(height: 10.h),

            // Info de la entrega actual
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.r),
                  decoration: BoxDecoration(
                    color: AppColors.primaryGreen.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: const Icon(Icons.location_on, color: AppColors.primaryGreen, size: 20),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _currentDelivery!.debtorName,
                        style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        _currentDelivery!.address,
                        style: AppTextStyles.bodySmall.copyWith(color: Colors.grey[600]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            SizedBox(height: AppSpacing.lg),

            // Botón registrar entrega (solo visible a ≤50 m del domicilio)
            if (_isNearDestination)
              SizedBox(
                width: double.infinity,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: _isCompletingDelivery
                        ? const LinearGradient(colors: [Colors.grey, Colors.grey])
                        : const LinearGradient(
                            colors: [AppColors.primaryGreen, AppColors.secondaryYellow],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: ElevatedButton(
                    onPressed: _isCompletingDelivery ? null : _completeCurrentDelivery,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                    child: _isCompletingDelivery
                        ? SizedBox(
                            height: 20.h,
                            width: 20.w,
                            child: CircularProgressIndicator(strokeWidth: 2.w, color: Colors.white),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Icon(Icons.assignment_turned_in_outlined, size: 20.r),
                              SizedBox(width: 8.w),
                              Text(
                                'Registrar entrega',
                                style: AppTextStyles.bodyLarge.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  @override
  void dispose() {
    _distanceSub?.cancel();
    if (!_navigatorCleaned) {
      _navigatorCleaned = true;
      GoogleMapsNavigator.stopGuidance();
      GoogleMapsNavigator.cleanup();
    }
    // Limpiar el documento de tracking de Firestore al salir de la pantalla
    // (por pop, back, kill, etc.) para que el panel web deje de mostrar
    // al conductor como "en vivo".
    // Es idempotente: si ya se llamó a setRouteCompleted() o clearTracking()
    // no causa error en Firestore.
    _limpiarTrackingAlSalir();
    super.dispose();
  }

  /// Borra el doc `driver_tracking/{driverId}` de Firestore como red de
  /// seguridad al descartar esta pantalla. Se ejecuta en `dispose()` para
  /// cubrir los tres caminos:
  ///   1. Usuario termina la ruta con `_completeRoute()` → ya marcó
  ///      `status='completed'`, aquí lo borramos definitivamente.
  ///   2. Usuario hace pop/back antes de completar → el doc queda con
  ///      location + routeId sin status, aquí lo borramos.
  ///   3. La app se cierra por OS (kill, low memory) → dispose() no se
  ///      llama en ese caso; el panel web lo cubre con el filtro de
  ///      tracking obsoleto (>5 min sin actualización).
  Future<void> _limpiarTrackingAlSalir() async {
    try {
      final authProvider = context.read<AuthProvider>();
      final driverId = authProvider.firebaseUser?.uid;
      if (driverId == null || driverId.isEmpty) return;

      final trackingService = TrackingService();
      await trackingService.clearTracking(driverId);
    } catch (e) {
      // En dispose() no podemos mostrar UI; el fallo queda en logs.
      debugPrint('No se pudo limpiar driver_tracking al salir: $e');
    }
  }
}
