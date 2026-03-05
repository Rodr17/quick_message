import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../providers/delivery_provider.dart';

class ActiveDeliveryScreen extends StatefulWidget {
  final String deliveryId;

  const ActiveDeliveryScreen({super.key, required this.deliveryId});

  @override
  State<ActiveDeliveryScreen> createState() => _ActiveDeliveryScreenState();
}

class _ActiveDeliveryScreenState extends State<ActiveDeliveryScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Navegación Activa'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.pop()),
      ),
      body: Consumer<DeliveryProvider>(
        builder: (context, deliveryProvider, child) {
          final delivery = deliveryProvider.assignedDeliveries.firstWhere(
            (d) => d.id == widget.deliveryId,
            orElse: () => deliveryProvider.assignedDeliveries.first,
          );

          final currentPosition = deliveryProvider.currentPosition;

          if (currentPosition == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final isNear = deliveryProvider.isNearDestination(delivery);

          return Stack(
            children: [
              // Map with route
              GoogleMap(
                onMapCreated: (controller) {},
                initialCameraPosition: CameraPosition(
                  target: LatLng(currentPosition.latitude, currentPosition.longitude),
                  zoom: 15,
                ),
                markers: {
                  Marker(
                    markerId: const MarkerId('destination'),
                    position: LatLng(delivery.latitude, delivery.longitude),
                    infoWindow: InfoWindow(title: delivery.debtorName, snippet: delivery.address),
                  ),
                },
                myLocationEnabled: true,
                myLocationButtonEnabled: true,
              ),

              // Bottom info card
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
                    boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, -2))],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(delivery.debtorName, style: AppTextStyles.heading3),
                      SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 16, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              delivery.address,
                              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                      if (isNear) ...[
                        SizedBox(height: AppSpacing.lg),
                        Container(
                          padding: EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: AppColors.primaryGreen.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle, color: AppColors.primaryGreen),
                              SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  'Has llegado al destino',
                                  style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: AppSpacing.lg),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              context.push('/delivery/${widget.deliveryId}/complete');
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryGreen,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: Text('Completar Entrega', style: AppTextStyles.buttonLarge),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
