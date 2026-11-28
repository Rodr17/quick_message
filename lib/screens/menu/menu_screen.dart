import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/delivery_provider.dart';
import '../../models/delivery.dart';
import '../../services/google_maps_service.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  Priority? _selectedPriority;
  bool _isListView = false; // false = carrusel, true = lista

  final GoogleMapsService _googleMapsService = GoogleMapsService();
  final Map<String, double?> _distanceCache = {}; // Cache de distancias calculadas

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      final deliveryProvider = context.read<DeliveryProvider>();

      // Escuchar entregas disponibles
      deliveryProvider.listenToAvailableDeliveries();

      // Escuchar entregas pendientes del conductor
      if (authProvider.firebaseUser != null) {
        final driverId = authProvider.firebaseUser!.uid;
        debugPrint('🔍 MenuScreen: Iniciando listener para driverId: $driverId');
        deliveryProvider.listenToPendingDeliveries(driverId);
        deliveryProvider.getCurrentLocation();
      }
    });
  }

  List<Delivery> _getFilteredDeliveries(List<Delivery> deliveries, DeliveryProvider deliveryProvider) {
    final currentPosition = deliveryProvider.currentPosition;

    // Filtrar por distancia máxima de 5 km
    List<Delivery> nearbyDeliveries = deliveries;
    if (currentPosition != null) {
      nearbyDeliveries = deliveries.where((delivery) {
        final distance = Geolocator.distanceBetween(
          currentPosition.latitude,
          currentPosition.longitude,
          delivery.latitude,
          delivery.longitude,
        );
        return distance <= 5000; // 5 km = 5000 metros
      }).toList();
    }

    // Filtrar por prioridad si está seleccionada
    if (_selectedPriority == null) {
      return nearbyDeliveries;
    }
    return nearbyDeliveries.where((d) => d.priority == _selectedPriority).toList();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final deliveryProvider = context.watch<DeliveryProvider>();

    // Entregas pendientes (aceptadas por el conductor)
    final pendingDeliveries = deliveryProvider.pendingDeliveries;

    // Entregas disponibles (con filtro de prioridad y distancia máxima de 5 km)
    final filteredDeliveries = _getFilteredDeliveries(deliveryProvider.availableDeliveries, deliveryProvider);

    debugPrint('🔍 MenuScreen BUILD: ${pendingDeliveries.length} pendientes, ${filteredDeliveries.length} disponibles');

    return Scaffold(
      backgroundColor: AppColors.backgroundWhite,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header con perfil
              Container(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.pagePaddingHorizontal, vertical: 16.h),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: AppColors.textHint, width: .5.w),
                  ),
                ),
                child: Row(
                  children: [
                    // Avatar
                    CircleAvatar(
                      radius: 25.r,
                      backgroundImage: authProvider.appUser?.avatarUrl != null
                          ? NetworkImage(authProvider.appUser!.avatarUrl!)
                          : null,
                      backgroundColor: const Color(0xFFD9D9D9),
                      child: authProvider.appUser?.avatarUrl == null
                          ? Icon(Icons.person, color: AppColors.textHint, size: 30.sp)
                          : null,
                    ),

                    SizedBox(width: 10.w),

                    // Nombre y rol
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(authProvider.appUser?.fullName ?? 'Usuario', style: AppTextStyles.heading4),
                        Text('Cartero', style: AppTextStyles.bodyMedium.copyWith(fontFamily: 'Manrope')),
                      ],
                    ),
                  ],
                ),
              ),

              Container(
                padding: EdgeInsets.only(left: AppSpacing.pagePaddingHorizontal, top: AppSpacing.pagePaddingVertical),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ============ SECCIÓN 1: PENDIENTES POR ENTREGAR ============
                    Padding(
                      padding: EdgeInsets.only(right: AppSpacing.pagePaddingHorizontal),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Pendientes por entregar', style: AppTextStyles.heading4.copyWith(fontFamily: 'Inter')),

                          // Botones de visualización contenido
                          Row(
                            children: [
                              _buildViewButton(Image.asset('assets/icons/common/list.png'), true),
                              SizedBox(width: 5.w),
                              _buildViewButton(Image.asset('assets/icons/common/grid.png'), false),
                            ],
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: AppSpacing.xl),

                    // Filtros de prioridad
                    Padding(
                      padding: EdgeInsets.only(right: AppSpacing.pagePaddingHorizontal),
                      child: Row(
                        children: [
                          Text('Prioridad', style: AppTextStyles.bodyLarge),

                          SizedBox(width: 8.w),

                          _buildPriorityChip('Alta', Priority.alta),

                          SizedBox(width: 5.w),

                          _buildPriorityChip('Media', Priority.media),

                          SizedBox(width: 5.w),

                          _buildPriorityChip('Baja', Priority.baja),
                        ],
                      ),
                    ),

                    SizedBox(height: 18.h),

                    // Lista/Carrusel de entregas pendientes
                    pendingDeliveries.isEmpty
                        ? Padding(
                            padding: EdgeInsets.symmetric(horizontal: AppSpacing.pagePaddingHorizontal, vertical: 20.h),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(Icons.inbox_outlined, size: 48.sp, color: AppColors.textHint),
                                  SizedBox(height: 8.h),
                                  Text(
                                    'No hay entregas pendientes',
                                    style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : SizedBox(
                            height: 166.h,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: EdgeInsets.zero,
                              separatorBuilder: (context, index) => SizedBox(width: 12.w),
                              itemCount: pendingDeliveries.length,
                              itemBuilder: (context, index) {
                                final delivery = pendingDeliveries[index];

                                return (pendingDeliveries.length - 1 != index)
                                    ? _buildDeliveryCard(delivery, deliveryProvider, showFullName: true)
                                    : Padding(
                                        padding: EdgeInsets.only(right: AppSpacing.pagePaddingHorizontal),
                                        child: _buildDeliveryCard(delivery, deliveryProvider, showFullName: true),
                                      );
                              },
                            ),
                          ),

                    SizedBox(height: AppSpacing.xxxl),

                    // ============ SECCIÓN 2: CLIENTES CERCANOS A LA ZONA ============
                    // Botones de visualización y filtros
                    Padding(
                      padding: EdgeInsets.only(right: AppSpacing.pagePaddingHorizontal),
                      child: Text(
                        'Clientes cercanos a la zona',
                        style: AppTextStyles.heading4.copyWith(fontFamily: 'Inter'),
                      ),
                    ),

                    SizedBox(height: AppSpacing.md),

                    Padding(
                      padding: EdgeInsets.only(right: AppSpacing.pagePaddingHorizontal),
                      child: Text(
                        'En 5km a la redonda${filteredDeliveries.isNotEmpty ? ' (${filteredDeliveries.length} ${filteredDeliveries.length == 1 ? 'entrega' : 'entregas'})' : ''}',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),

                    SizedBox(height: 18.h),

                    // Lista de deudores (cambia entre carrusel y lista)
                    filteredDeliveries.isEmpty
                        ? Padding(
                            padding: EdgeInsets.symmetric(horizontal: AppSpacing.pagePaddingHorizontal, vertical: 40.h),
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.location_off, size: 64.sp, color: AppColors.textHint),

                                  SizedBox(height: 16.h),

                                  Text(
                                    'No hay entregas disponibles',
                                    style: AppTextStyles.heading4.copyWith(color: AppColors.textPrimary),
                                  ),

                                  SizedBox(height: 8.h),

                                  Text(
                                    'No se encontraron entregas en 5km a la redonda',
                                    style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        : _isListView
                        ? Padding(
                            padding: EdgeInsets.only(right: AppSpacing.pagePaddingHorizontal),
                            child: ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: filteredDeliveries.length,
                              separatorBuilder: (context, index) => SizedBox(height: AppSpacing.md),
                              itemBuilder: (context, index) {
                                final delivery = filteredDeliveries[index];

                                return _buildDeliveryCard(delivery, deliveryProvider, showFullName: false);
                              },
                            ),
                          )
                        : SizedBox(
                            height: 166.h,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: EdgeInsets.zero,
                              separatorBuilder: (context, index) => SizedBox(width: 12.w),
                              itemCount: filteredDeliveries.length,
                              itemBuilder: (context, index) {
                                final delivery = filteredDeliveries[index];

                                return (filteredDeliveries.length - 1 != index)
                                    ? _buildDeliveryCard(delivery, deliveryProvider, showFullName: false)
                                    : Padding(
                                        padding: EdgeInsets.only(right: AppSpacing.pagePaddingHorizontal),
                                        child: _buildDeliveryCard(delivery, deliveryProvider, showFullName: false),
                                      );
                              },
                            ),
                          ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewButton(Image image, bool isList) {
    final isSelected = _isListView == isList;

    return GestureDetector(
      onTap: () {
        setState(() {
          _isListView = isList;
        });
      },
      child: Container(
        width: 24.w,
        height: 24.h,
        padding: EdgeInsets.all(2.r),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.secondaryYellow : const Color(0xFFE5E7EB),
          borderRadius: BorderRadius.circular(5.r),
        ),
        child: image,
      ),
    );
  }

  Widget _buildPriorityChip(String label, Priority priority) {
    final isSelected = _selectedPriority == priority;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPriority = isSelected ? null : priority;
        });
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 2.h),
        decoration: BoxDecoration(
          color: isSelected ? _getPriorityColor(priority) : const Color(0xFFE5E7EB),
          borderRadius: BorderRadius.circular(5.r),
        ),
        child: Text(
          label.toUpperCase(),
          style: AppTextStyles.bodyLarge.copyWith(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : const Color(0xFF6D6E71),
          ),
        ),
      ),
    );
  }

  Widget _buildDeliveryCard(Delivery delivery, DeliveryProvider deliveryProvider, {bool showFullName = true}) {
    return GestureDetector(
      onTap: showFullName
          ? () {
              // Navegar a detalles solo si ya fue aceptada
              context.pushNamed('delivery-details', pathParameters: {'id': delivery.id}, extra: delivery);
            }
          : null,
      child: Container(
        width: 280.w,
        height: 166.h,
        padding: EdgeInsets.all(17.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(color: AppColors.dividerGray, width: 1.w),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Nombre y tipo de documento
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 5.w,
              children: [
                // Nombre del deudor
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        showFullName ? delivery.debtorName : _maskName(delivery.debtorName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMedium.copyWith(fontSize: 16.sp, color: const Color(0xFF171717)),
                      ),
                    ],
                  ),
                ),

                // Badge de tipo de documento
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: const Color(0xFF99E6FF),
                    borderRadius: BorderRadius.circular(9999.r),
                  ),
                  child: Text(
                    delivery.deliveryType.label,
                    style: AppTextStyles.badge.copyWith(color: const Color(0xFF737373)),
                  ),
                ),
              ],
            ),

            Text(
              _calculateDistance(delivery, deliveryProvider),
              style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF737373), height: 1.43.h),
            ),

            SizedBox(height: AppSpacing.md),

            // Dirección real de la entrega (antes era un texto fijo de maqueta).
            Text(
              delivery.address,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
            ),

            SizedBox(height: AppSpacing.md),

            // Botón de acción (Ver detalles o Aceptar entrega)
            Container(
              width: double.infinity,
              height: 40.h,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: showFullName
                      ? [Color(0xFF0779BE), AppColors.accentBlue] // Azul para Ver detalles
                      : [AppColors.primaryGreen, AppColors.secondaryYellow], // Verde-Amarillo para Aceptar entrega
                  begin: showFullName ? Alignment(0.00, 0.50) : Alignment.centerLeft,
                  end: showFullName ? Alignment(1.00, 0.50) : Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: ElevatedButton(
                onPressed: () async {
                  if (showFullName) {
                    // Entregas aceptadas: Ver detalles
                    context.pushNamed('delivery-details', pathParameters: {'id': delivery.id}, extra: delivery);
                  } else {
                    // Entregas disponibles: Aceptar entrega
                    final authProvider = context.read<AuthProvider>();
                    if (authProvider.firebaseUser != null) {
                      final success = await deliveryProvider.acceptDelivery(
                        delivery.id,
                        authProvider.firebaseUser!.uid,
                      );

                      if (!mounted) return;

                      if (success) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Entrega aceptada correctamente'),
                            backgroundColor: AppColors.primaryGreen,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('No se pudo aceptar la entrega'),
                            backgroundColor: AppColors.errorRed,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
                ),
                child: Text(
                  showFullName ? 'Ver detalles' : 'Aceptar entrega',
                  style: AppTextStyles.buttonMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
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

  String _calculateDistance(Delivery delivery, DeliveryProvider deliveryProvider) {
    final currentPosition = deliveryProvider.currentPosition;

    if (currentPosition == null) {
      return 'Calculando...';
    }

    final cacheKey = '${delivery.id}_${currentPosition.latitude}_${currentPosition.longitude}';

    // Si ya está en cache, usar ese valor
    if (_distanceCache.containsKey(cacheKey)) {
      final cachedDistance = _distanceCache[cacheKey];
      if (cachedDistance != null) {
        return _formatDistance(cachedDistance);
      }
    }

    // Calcular distancia en línea recta como valor inicial
    final straightDistance = Geolocator.distanceBetween(
      currentPosition.latitude,
      currentPosition.longitude,
      delivery.latitude,
      delivery.longitude,
    );

    // Iniciar cálculo asíncrono de distancia real considerando tráfico
    _calculateRouteDistance(delivery, currentPosition, cacheKey);

    // Retornar distancia en línea recta con indicador de aproximación
    return '~${_formatDistance(straightDistance)}';
  }

  /// Calcula la distancia de ruta real de forma asíncrona
  Future<void> _calculateRouteDistance(Delivery delivery, Position currentPosition, String cacheKey) async {
    // Evitar calcular si ya está en proceso
    if (_distanceCache.containsKey(cacheKey)) {
      return;
    }

    // Marcar como en proceso
    _distanceCache[cacheKey] = null;

    try {
      final routeDistance = await _googleMapsService.calculateRouteDistance(
        fromLat: currentPosition.latitude,
        fromLng: currentPosition.longitude,
        toLat: delivery.latitude,
        toLng: delivery.longitude,
        travelMode: 'driving',
        considerTraffic: true, // Considerar tráfico en tiempo real
      );

      if (routeDistance != null && mounted) {
        setState(() {
          _distanceCache[cacheKey] = routeDistance;
        });
      } else {
        // Si falla la API, usar distancia en línea recta
        final straightDistance = Geolocator.distanceBetween(
          currentPosition.latitude,
          currentPosition.longitude,
          delivery.latitude,
          delivery.longitude,
        );
        if (mounted) {
          setState(() {
            _distanceCache[cacheKey] = straightDistance;
          });
        }
      }
    } catch (e) {
      debugPrint('❌ Error calculando distancia para ${delivery.id}: $e');
      // Usar distancia en línea recta como fallback
      final straightDistance = Geolocator.distanceBetween(
        currentPosition.latitude,
        currentPosition.longitude,
        delivery.latitude,
        delivery.longitude,
      );
      if (mounted) {
        setState(() {
          _distanceCache[cacheKey] = straightDistance;
        });
      }
    }
  }

  /// Formatea la distancia en metros o kilómetros
  String _formatDistance(double distanceInMeters) {
    final distanceInKm = distanceInMeters / 1000;

    if (distanceInKm < 1) {
      return '${distanceInMeters.toStringAsFixed(0)} m de distancia';
    } else {
      return '${distanceInKm.toStringAsFixed(1)} km de distancia';
    }
  }
}
