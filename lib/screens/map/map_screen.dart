import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
// import 'package:quick_message/utils/upload_test_data.dart';
import 'package:quick_message/widgets/common/gradient_button.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/delivery_provider.dart';
import '../../models/delivery.dart';
import '../../services/google_maps_service.dart';
import '../../utils/polyline_utils.dart';
import '../../services/analytics_service.dart';
import '../driver/active_tracking_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  Set<Marker> _markers = {};
  GoogleMapController? _mapController;
  Set<Polyline> _routePolylines = {};
  bool _isLoadingRoute = false;
  String _lastPendingIds = '';
  String _lastAllDeliveryIds = '';
  DeliveryType? _deliveryTypeFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeMap();
    });
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _initializeMap() async {
    try {
      final deliveryProvider = context.read<DeliveryProvider>();
      final authProvider = context.read<AuthProvider>();

      // Get current location
      await deliveryProvider.getCurrentLocation();

      // Listen to available deliveries
      deliveryProvider.listenToAvailableDeliveries();

      // Listen to driver's deliveries
      if (authProvider.firebaseUser != null) {
        final uid = authProvider.firebaseUser!.uid;
        developer.log('Listening to driver deliveries for user: $uid');
        deliveryProvider.listenToDriverDeliveries(uid);
        deliveryProvider.listenToPendingDeliveries(uid);
      }
    } catch (e) {
      developer.log('Error initializing map: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al inicializar el mapa: $e'),
            backgroundColor: AppColors.errorRed,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  void _updateMarkers(List<Delivery> availableDeliveries, {List<Delivery> pendingDeliveries = const []}) {
    final newMarkers = <Marker>{};
    final bool filtering = _deliveryTypeFilter != null;

    // Marcadores de entregas disponibles (sin aceptar)
    for (var delivery in availableDeliveries) {
      final bool matches = !filtering || delivery.deliveryType == _deliveryTypeFilter;
      newMarkers.add(
        Marker(
          markerId: MarkerId(delivery.id),
          position: LatLng(delivery.latitude, delivery.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(_getMarkerColor(delivery.priority)),
          alpha: matches ? 1.0 : 0.4,
          infoWindow: InfoWindow(title: _maskName(delivery.debtorName), snippet: delivery.address),
          onTap: () {
            context.read<DeliveryProvider>().selectDelivery(delivery);
          },
        ),
      );
    }

    // Marcadores de entregas pendientes (aceptadas): paradas de la ruta
    for (int i = 0; i < pendingDeliveries.length; i++) {
      final delivery = pendingDeliveries[i];
      final bool matches = !filtering || delivery.deliveryType == _deliveryTypeFilter;
      newMarkers.add(
        Marker(
          markerId: MarkerId('pending_${delivery.id}'),
          position: LatLng(delivery.latitude, delivery.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          alpha: matches ? 1.0 : 0.4,
          infoWindow: InfoWindow(title: 'Parada ${i + 1}: ${delivery.debtorName}', snippet: delivery.address),
        ),
      );
    }

    setState(() {
      _markers = newMarkers;
    });
  }

  double _getMarkerColor(Priority priority) {
    switch (priority) {
      case Priority.alta:
        return BitmapDescriptor.hueRed;
      case Priority.media:
        return BitmapDescriptor.hueYellow;
      case Priority.baja:
        return BitmapDescriptor.hueGreen;
    }
  }

  /// Oculta parcialmente el nombre para proteger privacidad
  /// Ejemplo: "Jairo Andrade" -> "J*** A******"
  String _maskName(String fullName) {
    final parts = fullName.trim().split(' ');

    if (parts.isEmpty) return '****';

    return parts
        .map((part) {
          if (part.isEmpty) return '';

          // Mostrar primera letra + asteriscos por el resto
          final firstChar = part[0];
          final maskedChars = '*' * (part.length - 1);

          return '$firstChar$maskedChars';
        })
        .join(' ');
  }

  Future<void> _acceptDelivery() async {
    final deliveryProvider = context.read<DeliveryProvider>();
    final authProvider = context.read<AuthProvider>();
    final delivery = deliveryProvider.selectedDelivery;

    if (delivery == null || authProvider.firebaseUser == null) return;

    final success = await deliveryProvider.acceptDelivery(delivery.id, authProvider.firebaseUser!.uid);

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Entrega aceptada correctamente'), backgroundColor: AppColors.primaryGreen),
      );
      deliveryProvider.clearSelectedDelivery();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(deliveryProvider.errorMessage ?? 'Error al asignar entrega'),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  /// Actualiza las polylines de la ruta a través de las entregas pendientes
  Future<void> _updateRoutePolylines(List<Delivery> deliveries) async {
    if (!mounted) return;
    if (deliveries.isEmpty) {
      setState(() => _routePolylines = {});
      return;
    }

    final deliveryProvider = context.read<DeliveryProvider>();
    if (deliveryProvider.currentPosition == null) return;

    final googleMapsService = GoogleMapsService();
    final List<LatLng> allPoints = [];
    LatLng prevWaypoint = LatLng(
      deliveryProvider.currentPosition!.latitude,
      deliveryProvider.currentPosition!.longitude,
    );

    for (final delivery in deliveries) {
      final deliveryLatLng = LatLng(delivery.latitude, delivery.longitude);
      final segmentPoints = await googleMapsService.getDecodedRoutePolyline(prevWaypoint, deliveryLatLng);

      if (segmentPoints != null && segmentPoints.length > 1) {
        if (allPoints.isEmpty) {
          allPoints.addAll(segmentPoints);
        } else {
          allPoints.addAll(segmentPoints.skip(1));
        }
      } else {
        // Fallback: línea recta
        if (allPoints.isEmpty) allPoints.add(prevWaypoint);
        allPoints.add(deliveryLatLng);
      }

      prevWaypoint = deliveryLatLng;
    }

    if (!mounted) return;
    setState(() {
      _routePolylines = PolylineUtils.buildGradientPolylines(points: allPoints);
    });
  }

  /// Genera la ruta optimizada (si no existe) y abre ActiveTrackingScreen.
  /// El arranque del tracking lo maneja ActiveTrackingScreen para evitar doble inicio.
  Future<void> _startNavigation() async {
    final deliveryProvider = context.read<DeliveryProvider>();
    final authProvider = context.read<AuthProvider>();

    if (authProvider.firebaseUser == null) return;
    setState(() => _isLoadingRoute = true);

    try {
      final driverId = authProvider.firebaseUser!.uid;
      var route = deliveryProvider.activeRoute;

      route ??= await deliveryProvider.generateOptimizedRoute(driverId);

      if (!mounted) return;

      if (route == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(deliveryProvider.errorMessage ?? 'No se pudo generar la ruta'),
            backgroundColor: AppColors.errorRed,
          ),
        );
        return;
      }

      Navigator.push(context, MaterialPageRoute(builder: (_) => ActiveTrackingScreen(routeId: route!.routeId)));
    } catch (e) {
      developer.log('Error iniciando navegación: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al iniciar la navegación: $e'), backgroundColor: AppColors.errorRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingRoute = false);
    }
  }

  /// Centra la cámara del mapa en la ubicación actual del usuario
  Future<void> _goToCurrentLocation() async {
    try {
      final deliveryProvider = context.read<DeliveryProvider>();

      // Actualizar ubicación actual
      await deliveryProvider.getCurrentLocation();

      // Si tenemos la ubicación y el controller del mapa
      if (deliveryProvider.currentPosition != null && _mapController != null) {
        final currentPosition = deliveryProvider.currentPosition!;

        // Animar la cámara a la ubicación actual
        await _mapController!.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: LatLng(currentPosition.latitude, currentPosition.longitude), zoom: 17.5),
          ),
        );

        developer.log('Cámara centrada en ubicación actual: ${currentPosition.latitude}, ${currentPosition.longitude}');
      }
    } catch (e) {
      developer.log('Error al ir a ubicación actual: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al obtener ubicación actual'), backgroundColor: AppColors.errorRed),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer<DeliveryProvider>(
        builder: (context, deliveryProvider, child) {
          if (deliveryProvider.currentPosition == null) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen));
          }

          // Actualizar markers cuando cambian las entregas (disponibles o pendientes)
          final currentAllIds = [
            ...deliveryProvider.availableDeliveries.map((d) => 'a_${d.id}'),
            ...deliveryProvider.pendingDeliveries.map((d) => 'p_${d.id}'),
          ].join(',');
          if (currentAllIds != _lastAllDeliveryIds) {
            _lastAllDeliveryIds = currentAllIds;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _updateMarkers(
                  deliveryProvider.availableDeliveries,
                  pendingDeliveries: deliveryProvider.pendingDeliveries,
                );
              }
            });
          }

          // Actualizar polylines cuando cambian las entregas pendientes
          final currentPendingIds = deliveryProvider.pendingDeliveries.map((d) => d.id).join(',');
          if (currentPendingIds != _lastPendingIds) {
            _lastPendingIds = currentPendingIds;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _updateRoutePolylines(deliveryProvider.pendingDeliveries);
            });
          }

          return Stack(
            children: [
              // Map
              GoogleMap(
                onMapCreated: (controller) {
                  _mapController = controller;
                },
                initialCameraPosition: CameraPosition(
                  target: LatLng(
                    deliveryProvider.currentPosition!.latitude,
                    deliveryProvider.currentPosition!.longitude,
                  ),
                  zoom: 17.5,
                ),
                markers: _markers,
                polylines: _routePolylines,
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
              ),

              SafeArea(
                child: Stack(
                  children: [
                    // Botón de Mí Ubicación (arriba derecha)
                    Positioned(
                      top: 16.h,
                      right: 16.w,
                      child: GestureDetector(
                        onTap: () async {
                          await _goToCurrentLocation();
                        },
                        child: Container(
                          width: 40.w,
                          height: 40.h,
                          padding: EdgeInsets.all(5.r),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0779BE),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 8,
                                offset: const Offset(2, 5),
                              ),
                            ],
                          ),
                          child: Image.asset('assets/icons/common/pin.png', width: 30.w, height: 30.h),
                        ),
                      ),
                    ),

                    // Botón de filtrar por tipo de entrega
                    Positioned(
                      top: 65.h,
                      right: 16.w,
                      child: GestureDetector(
                        onTap: () {
                          final deliveryProvider = context.read<DeliveryProvider>();
                          DeliveryType? newFilter;
                          if (_deliveryTypeFilter == null) {
                            newFilter = DeliveryType.visita;
                          } else if (_deliveryTypeFilter == DeliveryType.visita) {
                            newFilter = DeliveryType.cobranza;
                          } else {
                            newFilter = null;
                          }
                          setState(() => _deliveryTypeFilter = newFilter);
                          AnalyticsService.instance.logMapFilterApplied(filterType: newFilter?.name ?? 'todos');
                          _updateMarkers(
                            deliveryProvider.availableDeliveries,
                            pendingDeliveries: deliveryProvider.pendingDeliveries,
                          );
                        },
                        child: Container(
                          width: 40.w,
                          height: 40.h,
                          padding: EdgeInsets.all(5.r),
                          decoration: BoxDecoration(
                            color: _deliveryTypeFilter != null ? AppColors.primaryGreen : const Color(0xFF0779BE),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 8,
                                offset: const Offset(2, 5),
                              ),
                            ],
                          ),
                          child: Image.asset('assets/icons/common/documents.png', width: 30.w, height: 30.h),
                        ),
                      ),
                    ),

                    // Chip indicador del filtro activo
                    if (_deliveryTypeFilter != null)
                      Positioned(
                        top: 73.h,
                        right: 62.w,
                        child: GestureDetector(
                          onTap: () {
                            final deliveryProvider = context.read<DeliveryProvider>();
                            setState(() => _deliveryTypeFilter = null);
                            _updateMarkers(
                              deliveryProvider.availableDeliveries,
                              pendingDeliveries: deliveryProvider.pendingDeliveries,
                            );
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              color: AppColors.primaryGreen,
                              borderRadius: BorderRadius.circular(20.r),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _deliveryTypeFilter!.label,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(width: 4.w),
                                Icon(Icons.close, size: 12.sp, color: Colors.white),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // FAB Iniciar navegación (visible cuando hay entregas pendientes)
              if (deliveryProvider.pendingDeliveries.isNotEmpty && deliveryProvider.selectedDelivery == null)
                Positioned(
                  bottom: 20.h,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: SizedBox(
                      width: 300.w,
                      height: 47.h,
                      child: GradientButton(
                        text: 'Iniciar navegación',
                        onPressed: _isLoadingRoute ? null : _startNavigation,
                        isLoading: _isLoadingRoute,
                      ),
                    ),
                  ),
                ),

              // Bottom sheet for selected delivery
              if (deliveryProvider.selectedDelivery != null) _buildBottomSheet(deliveryProvider.selectedDelivery!),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBottomSheet(Delivery delivery) {
    return DraggableScrollableSheet(
      initialChildSize: 0.38,
      minChildSize: 0.12,
      maxChildSize: 0.38,
      builder: (context, scrollController) {
        return Container(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.pagePaddingHorizontal),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(topLeft: Radius.circular(20.r), topRight: Radius.circular(20.r)),
            boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, -2))],
          ),
          child: ListView(
            controller: scrollController,
            padding: EdgeInsets.zero,
            children: [
              SizedBox(height: AppSpacing.pagePaddingVertical),

              // Handle
              Center(
                child: Container(
                  width: 47.w,
                  height: 4.h,
                  decoration: BoxDecoration(color: Color(0xFFD9D9D9), borderRadius: BorderRadius.circular(2.r)),
                ),
              ),
              SizedBox(height: 9.h),

              // Nombre conductor (parcialmente oculto)
              Text(_maskName(delivery.debtorName), style: AppTextStyles.heading4),

              SizedBox(height: AppSpacing.sm),

              // Prioridad
              Row(
                spacing: 10.w,
                children: [
                  Text('Prioridad: ', style: AppTextStyles.bodyMedium.copyWith(fontSize: 16.sp)),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 2.h),
                    decoration: BoxDecoration(
                      color: _getPriorityColor(delivery.priority),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Text(
                      delivery.priority.name.toUpperCase(),
                      style: AppTextStyles.bodySmall.copyWith(
                        fontSize: 16.sp,
                        color: AppColors.backgroundWhite,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),

              SizedBox(height: AppSpacing.md),

              // Dirección
              Row(
                spacing: 5.w,
                children: [
                  Image.asset('assets/icons/common/pin.png', width: 20.w, height: 20.h),
                  Expanded(
                    child: Text(
                      delivery.address,
                      style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w300),
                    ),
                  ),
                ],
              ),

              SizedBox(height: AppSpacing.sm),

              // Tipo Carta
              Row(
                spacing: 5.w,
                children: [
                  Image.asset('assets/icons/common/documents.png', width: 20.w, height: 20.h),
                  Text(
                    delivery.deliveryType.label,
                    style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w300),
                  ),
                ],
              ),

              SizedBox(height: AppSpacing.sm),

              // Fecha límite
              Row(
                spacing: 5.w,
                children: [
                  Image.asset('assets/icons/common/clock.png', width: 20.w, height: 20.h),
                  Text(
                    'Fecha límite: ${_formatDate(delivery.deadline)}',
                    style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w300),
                  ),
                ],
              ),

              SizedBox(height: AppSpacing.sm),

              // Pago por entrega
              Row(
                spacing: 5.w,
                children: [
                  Image.asset('assets/icons/common/money.png', width: 20.w, height: 20.h),
                  Text(
                    'Pago por entrega: \$${delivery.payment.toStringAsFixed(2)}',
                    style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w300),
                  ),
                ],
              ),

              SizedBox(height: AppSpacing.lg),

              // Accept button
              Consumer<DeliveryProvider>(
                builder: (context, provider, child) {
                  return GradientButton(
                    text: 'Aceptar Entrega',
                    onPressed: provider.isLoading ? null : _acceptDelivery,
                    isLoading: provider.isLoading,
                  );

                  // return ElevatedButton(
                  //   onPressed: provider.isLoading ? null : _acceptDelivery,
                  //   style: ElevatedButton.styleFrom(
                  //     backgroundColor: AppColors.primaryGreen,
                  //     padding: const EdgeInsets.symmetric(vertical: 16),
                  //     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  //   ),
                  //   child: provider.isLoading
                  //       ? const SizedBox(
                  //           height: 20,
                  //           width: 20,
                  //           child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  //         )
                  //       : Text('Aceptar Entrega', style: AppTextStyles.buttonLarge),
                  // );
                },
              ),

              SizedBox(height: AppSpacing.md),
            ],
          ),
        );
      },
    );
  }

  Color _getPriorityColor(Priority priority) {
    switch (priority) {
      case Priority.alta:
        return AppColors.priorityHigh;
      case Priority.media:
        return AppColors.priorityMedium;
      case Priority.baja:
        return AppColors.priorityLow;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
