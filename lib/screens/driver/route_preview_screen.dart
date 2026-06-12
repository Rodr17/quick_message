import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../providers/delivery_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/delivery.dart';
import '../../services/route_optimization_service.dart';
import 'active_tracking_screen.dart';

class RoutePreviewScreen extends StatefulWidget {
  const RoutePreviewScreen({super.key});

  @override
  State<RoutePreviewScreen> createState() => _RoutePreviewScreenState();
}

class _RoutePreviewScreenState extends State<RoutePreviewScreen> {
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  double? _totalDistance;
  double? _estimatedTime;
  bool _isGeneratingRoute = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDeliveriesAndRoute();
    });
  }

  Future<void> _loadDeliveriesAndRoute() async {
    final deliveryProvider = Provider.of<DeliveryProvider>(context, listen: false);
    final pendingDeliveries = deliveryProvider.pendingDeliveries;
    final currentPosition = deliveryProvider.currentPosition;

    if (pendingDeliveries.isEmpty || currentPosition == null) {
      return;
    }

    // Crear marcadores para cada entrega
    final markers = <Marker>{};

    // Marcador de posición actual del conductor
    markers.add(
      Marker(
        markerId: const MarkerId('current_position'),
        position: LatLng(currentPosition.latitude, currentPosition.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: const InfoWindow(title: 'Tu ubicación'),
      ),
    );

    // Marcadores de entregas
    for (int i = 0; i < pendingDeliveries.length; i++) {
      final delivery = pendingDeliveries[i];
      markers.add(
        Marker(
          markerId: MarkerId(delivery.id),
          position: LatLng(delivery.latitude, delivery.longitude),
          infoWindow: InfoWindow(title: '${i + 1}. ${delivery.debtorName}', snippet: delivery.address),
          icon: BitmapDescriptor.defaultMarkerWithHue(_getPriorityHue(delivery.priority)),
        ),
      );
    }

    setState(() {
      _markers = markers;
    });

    // Calcular métricas de la ruta
    final routeOptService = RouteOptimizationService();
    _totalDistance = routeOptService.calculateTotalDistance(
      startLat: currentPosition.latitude,
      startLon: currentPosition.longitude,
      route: pendingDeliveries,
    );
    _estimatedTime = routeOptService.estimateTravelTime(
      startLat: currentPosition.latitude,
      startLon: currentPosition.longitude,
      route: pendingDeliveries,
    );

    // Dibujar polylines entre puntos
    await _drawRoutePolylines(currentPosition, pendingDeliveries);

    // Ajustar la cámara para mostrar todos los marcadores
    _fitMarkersBounds();
  }

  double _getPriorityHue(Priority priority) {
    switch (priority) {
      case Priority.alta:
        return BitmapDescriptor.hueRed;
      case Priority.media:
        return BitmapDescriptor.hueOrange;
      case Priority.baja:
        return BitmapDescriptor.hueBlue;
    }
  }

  Future<void> _drawRoutePolylines(Position currentPosition, List<Delivery> deliveries) async {
    final polylines = <Polyline>{};
    final allPoints = <LatLng>[];

    // Agregar punto inicial (ubicación actual)
    allPoints.add(LatLng(currentPosition.latitude, currentPosition.longitude));

    // Agregar todos los puntos de entregas
    for (final delivery in deliveries) {
      allPoints.add(LatLng(delivery.latitude, delivery.longitude));
    }

    // Crear polyline con gradiente verde
    polylines.add(
      Polyline(
        polylineId: const PolylineId('planned_route'),
        points: allPoints,
        color: AppColors.primaryGreen,
        width: 5,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        geodesic: true,
      ),
    );

    setState(() {
      _polylines = polylines;
    });
  }

  void _fitMarkersBounds() {
    if (_markers.isEmpty || _mapController == null) return;

    double minLat = 90.0;
    double maxLat = -90.0;
    double minLon = 180.0;
    double maxLon = -180.0;

    for (final marker in _markers) {
      final position = marker.position;
      if (position.latitude < minLat) minLat = position.latitude;
      if (position.latitude > maxLat) maxLat = position.latitude;
      if (position.longitude < minLon) minLon = position.longitude;
      if (position.longitude > maxLon) maxLon = position.longitude;
    }

    final bounds = LatLngBounds(southwest: LatLng(minLat, minLon), northeast: LatLng(maxLat, maxLon));

    _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 100));
  }

  Future<void> _acceptRoute() async {
    setState(() {
      _isGeneratingRoute = true;
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final deliveryProvider = Provider.of<DeliveryProvider>(context, listen: false);
    final driverId = authProvider.firebaseUser!.uid;

    // Generar ruta optimizada
    final route = await deliveryProvider.generateOptimizedRoute(driverId);

    setState(() {
      _isGeneratingRoute = false;
    });

    if (route != null && mounted) {
      // Navegar a ActiveTrackingScreen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => ActiveTrackingScreen(routeId: route.routeId)),
      );
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(deliveryProvider.errorMessage ?? 'Error al generar ruta'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final deliveryProvider = Provider.of<DeliveryProvider>(context);
    final pendingDeliveries = deliveryProvider.pendingDeliveries;
    final currentPosition = deliveryProvider.currentPosition;

    if (currentPosition == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Recorridos Planificados'),
          backgroundColor: AppColors.primaryGreen,
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryGreen)),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recorridos Planificados'),
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // Mapa con marcadores y polylines
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: LatLng(currentPosition.latitude, currentPosition.longitude),
              zoom: 13,
            ),
            markers: _markers,
            polylines: _polylines,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            onMapCreated: (controller) {
              _mapController = controller;
              _fitMarkersBounds();
            },
          ),

          // Panel de información superior
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: .1), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.route, color: AppColors.primaryGreen, size: 28),
                      const SizedBox(width: 12),
                      Text('Ruta Optimizada', style: AppTextStyles.heading2.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildInfoItem(
                          icon: Icons.local_shipping,
                          label: 'Entregas',
                          value: '${pendingDeliveries.length}',
                          color: AppColors.primaryGreen,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildInfoItem(
                          icon: Icons.straighten,
                          label: 'Distancia',
                          value: _totalDistance != null ? '${(_totalDistance! / 1000).toStringAsFixed(1)} km' : '---',
                          color: AppColors.secondaryYellow,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildInfoItem(
                          icon: Icons.access_time,
                          label: 'Tiempo est.',
                          value: _estimatedTime != null ? '${_estimatedTime!.toStringAsFixed(0)} min' : '---',
                          color: AppColors.errorRed,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Botón para aceptar recorridos
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: .1), blurRadius: 10, offset: const Offset(0, -4)),
                ],
              ),
              child: ElevatedButton(
                onPressed: _isGeneratingRoute ? null : _acceptRoute,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 3,
                  disabledBackgroundColor: Colors.grey[300],
                ),
                child: _isGeneratingRoute
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle, size: 24),
                          const SizedBox(width: 8),
                          Text(
                            'Aceptar recorridos',
                            style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem({required IconData icon, required String label, required String value, required Color color}) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(8)),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(label, style: AppTextStyles.bodySmall.copyWith(color: Colors.grey[600], fontSize: 10)),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }
}
