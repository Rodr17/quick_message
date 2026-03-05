import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../providers/delivery_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/delivery.dart';
import '../../models/driver_route.dart';

class ActiveTrackingScreen extends StatefulWidget {
  final String routeId;

  const ActiveTrackingScreen({super.key, required this.routeId});

  @override
  State<ActiveTrackingScreen> createState() => _ActiveTrackingScreenState();
}

class _ActiveTrackingScreenState extends State<ActiveTrackingScreen> {
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  StreamSubscription<DocumentSnapshot>? _locationSubscription;
  DriverRoute? _activeRoute;
  Delivery? _currentDelivery;
  Position? _lastKnownPosition;
  bool _isRouteStarted = false;
  bool _isCompletingDelivery = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeRoute();
    });
  }

  Future<void> _initializeRoute() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final deliveryProvider = Provider.of<DeliveryProvider>(context, listen: false);
    final driverId = authProvider.firebaseUser!.uid;

    // Cargar ruta desde Firestore
    final routeDoc = await FirebaseFirestore.instance.collection('driver_routes').doc(widget.routeId).get();

    if (!routeDoc.exists) {
      if (mounted) {
        Navigator.pop(context);
      }
      return;
    }

    final route = DriverRoute.fromFirestore(routeDoc);

    // Cargar entregas de la ruta
    final deliveryDocs = await Future.wait(
      route.deliveryIds.map((id) => FirebaseFirestore.instance.collection('deliveries').doc(id).get()),
    );

    final deliveries = deliveryDocs.where((doc) => doc.exists).map((doc) => Delivery.fromFirestore(doc)).toList();

    // Ordenar por routeOrder
    deliveries.sort((a, b) => (a.routeOrder ?? 0).compareTo(b.routeOrder ?? 0));

    setState(() {
      _activeRoute = route.copyWith(deliveries: deliveries);
      _currentDelivery = _activeRoute!.getNextDelivery();
    });

    // Iniciar ruta y tracking
    final success = await deliveryProvider.startRoute(widget.routeId, driverId);

    if (success) {
      setState(() {
        _isRouteStarted = true;
      });

      // Escuchar ubicación del conductor
      _listenToDriverLocation(driverId);

      // Dibujar ruta inicial
      _updateMapWithRoute();
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(deliveryProvider.errorMessage ?? 'Error al iniciar ruta'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    }
  }

  void _listenToDriverLocation(String driverId) {
    final deliveryProvider = Provider.of<DeliveryProvider>(context, listen: false);

    _locationSubscription = deliveryProvider.getDriverLocationStream(driverId).listen((snapshot) {
      if (!snapshot.exists) return;

      final data = snapshot.data() as Map<String, dynamic>;
      final position = Position(
        latitude: data['latitude'],
        longitude: data['longitude'],
        timestamp: DateTime.now(),
        accuracy: 0,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: data['heading'] ?? 0,
        headingAccuracy: 0,
        speed: data['speed'] ?? 0,
        speedAccuracy: 0,
      );

      setState(() {
        _lastKnownPosition = position;
      });

      // Actualizar marcador del conductor
      _updateDriverMarker(position);

      // Verificar si está cerca del destino
      if (_currentDelivery != null) {
        _checkProximityToDestination(position);
      }

      // Detectar desvío (simplificado)
      _checkRouteDeviation(position);
    });
  }

  void _updateDriverMarker(Position position) {
    final currentMarkers = Set<Marker>.from(_markers);

    // Remover marcador anterior del conductor
    currentMarkers.removeWhere((m) => m.markerId.value == 'driver');

    // Agregar marcador actualizado
    currentMarkers.add(
      Marker(
        markerId: const MarkerId('driver'),
        position: LatLng(position.latitude, position.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        rotation: position.heading,
        anchor: const Offset(0.5, 0.5),
        infoWindow: const InfoWindow(title: 'Tu ubicación'),
      ),
    );

    setState(() {
      _markers = currentMarkers;
    });

    // Centrar cámara en el conductor
    _mapController?.animateCamera(CameraUpdate.newLatLng(LatLng(position.latitude, position.longitude)));
  }

  void _checkProximityToDestination(Position position) {
    if (_currentDelivery == null) return;

    final distance = Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      _currentDelivery!.latitude,
      _currentDelivery!.longitude,
    );

    // Si está a menos de 50 metros, mostrar notificación
    if (distance < 50 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('¡Has llegado al destino!'),
          backgroundColor: AppColors.primaryGreen,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _checkRouteDeviation(Position position) async {
    // Implementación simplificada de detección de desvío
    // En producción, usarías la API de Google Maps Directions para rutas detalladas

    if (_currentDelivery == null || _activeRoute == null) return;

    // NOTE: Implementación completa requeriría:
    // - API de Google Maps Directions para obtener ruta detallada
    // - Comparar ubicación actual con waypoints de la ruta
    // - Calcular desviación en metros
    // - Activar reoptimización si desviación > umbral (ej: 200m)

    /* Ejemplo de lógica (comentado):
    final distanceToDestination = Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      _currentDelivery!.latitude,
      _currentDelivery!.longitude,
    );
    
    // Si la distancia aumenta significativamente, considerar reoptimización
    if (distanceToDestination > threshold) {
      await _reoptimizeRoute();
    }
    */
  }

  void _updateMapWithRoute() {
    if (_activeRoute == null || _activeRoute!.deliveries.isEmpty) return;

    final markers = <Marker>{};
    final deliveries = _activeRoute!.deliveries;

    // Crear marcadores para cada entrega
    for (int i = 0; i < deliveries.length; i++) {
      final delivery = deliveries[i];
      final isCompleted = delivery.status == DeliveryStatus.entregada;
      final isCurrent = delivery.id == _currentDelivery?.id;

      markers.add(
        Marker(
          markerId: MarkerId(delivery.id),
          position: LatLng(delivery.latitude, delivery.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            isCompleted
                ? BitmapDescriptor.hueGreen
                : isCurrent
                ? BitmapDescriptor.hueYellow
                : BitmapDescriptor.hueRed,
          ),
          infoWindow: InfoWindow(title: '${i + 1}. ${delivery.debtorName}', snippet: delivery.address),
        ),
      );
    }

    // Crear polyline de la ruta
    final routePoints = deliveries.map((d) => LatLng(d.latitude, d.longitude)).toList();

    final polylines = <Polyline>{
      Polyline(
        polylineId: const PolylineId('active_route'),
        points: routePoints,
        color: AppColors.primaryGreen,
        width: 5,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        geodesic: true,
      ),
    };

    setState(() {
      _markers = markers;
      _polylines = polylines;
    });
  }

  Future<void> _completeCurrentDelivery() async {
    if (_currentDelivery == null || _isCompletingDelivery) return;

    setState(() {
      _isCompletingDelivery = true;
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final driverId = authProvider.firebaseUser!.uid;

    // Marcar entrega como completada en Firestore
    await FirebaseFirestore.instance.collection('deliveries').doc(_currentDelivery!.id).update({
      'status': DeliveryStatus.entregada.name,
      'completedAt': FieldValue.serverTimestamp(),
    });

    // Marcar salida en tracking
    final deliveryProvider = Provider.of<DeliveryProvider>(context, listen: false);
    await deliveryProvider.markDeparture(driverId, _currentDelivery!.id);

    // Actualizar ruta local
    final updatedDeliveries = _activeRoute!.deliveries.map((d) {
      if (d.id == _currentDelivery!.id) {
        return d.copyWith(status: DeliveryStatus.entregada, completedAt: DateTime.now());
      }
      return d;
    }).toList();

    final updatedRoute = _activeRoute!.copyWith(
      deliveries: updatedDeliveries,
      currentDeliveryIndex: _activeRoute!.currentDeliveryIndex + 1,
    );

    setState(() {
      _activeRoute = updatedRoute;
      _currentDelivery = updatedRoute.getNextDelivery();
      _isCompletingDelivery = false;
    });

    // Actualizar mapa
    _updateMapWithRoute();

    // Verificar si terminó la ruta
    if (_currentDelivery == null) {
      _completeRoute();
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Siguiente: ${_currentDelivery!.debtorName}'),
            backgroundColor: AppColors.primaryGreen,
          ),
        );
      }
    }
  }

  Future<void> _completeRoute() async {
    final deliveryProvider = Provider.of<DeliveryProvider>(context, listen: false);

    // Actualizar estado de la ruta a completada
    await FirebaseFirestore.instance.collection('driver_routes').doc(widget.routeId).update({
      'status': RouteStatus.completed.name,
      'completedAt': FieldValue.serverTimestamp(),
    });

    // Detener tracking
    await deliveryProvider.stopRouteTracking();

    if (mounted) {
      // Mostrar diálogo de felicitaciones
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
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
                Navigator.pop(context); // Cerrar diálogo
                Navigator.pop(context); // Volver a pantalla anterior
              },
              child: const Text('Aceptar'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_activeRoute == null || !_isRouteStarted) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Cargando ruta...'),
          backgroundColor: AppColors.primaryGreen,
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryGreen)),
        ),
      );
    }

    final progress = _activeRoute!.getProgress();
    final completedCount = _activeRoute!.getCompletedDeliveriesCount();
    final totalCount = _activeRoute!.deliveries.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tracking en Tiempo Real'),
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
        actions: [
          // Progreso en el AppBar
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                '$completedCount/$totalCount',
                style: AppTextStyles.bodyLarge.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Mapa con tracking
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _lastKnownPosition != null
                  ? LatLng(_lastKnownPosition!.latitude, _lastKnownPosition!.longitude)
                  : LatLng(_currentDelivery!.latitude, _currentDelivery!.longitude),
              zoom: 15,
            ),
            markers: _markers,
            polylines: _polylines,
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            onMapCreated: (controller) {
              _mapController = controller;
            },
          ),

          // Barra de progreso
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10)],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Progreso de entregas',
                        style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${(progress * 100).toStringAsFixed(0)}%',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.primaryGreen,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.grey[300],
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryGreen),
                    minHeight: 8,
                  ),
                ],
              ),
            ),
          ),

          // Panel de información de entrega actual
          if (_currentDelivery != null)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -4)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Título
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primaryGreen.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.navigation, color: AppColors.primaryGreen, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Text('Próxima entrega', style: AppTextStyles.heading2.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Información del cliente
                    Row(
                      children: [
                        const Icon(Icons.person, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _currentDelivery!.debtorName,
                            style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    // Dirección
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.location_on, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_currentDelivery!.address, style: AppTextStyles.bodyMedium)),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Botón para completar entrega
                    ElevatedButton(
                      onPressed: _isCompletingDelivery ? null : _completeCurrentDelivery,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        minimumSize: const Size(double.infinity, 0),
                      ),
                      child: _isCompletingDelivery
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
                                  'Marcar como entregada',
                                  style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _mapController?.dispose();
    super.dispose();
  }
}
