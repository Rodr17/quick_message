import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_colors.dart';
import '../../providers/delivery_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/delivery.dart';
import '../driver/route_preview_screen.dart';

class DebtorScreen extends StatefulWidget {
  const DebtorScreen({super.key});

  @override
  State<DebtorScreen> createState() => _DebtorScreenState();
}

class _DebtorScreenState extends State<DebtorScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final deliveryProvider = Provider.of<DeliveryProvider>(context, listen: false);

      print('🔍 DEBUG DebtorScreen: firebaseUser = ${authProvider.firebaseUser?.uid}');

      if (authProvider.firebaseUser != null) {
        final driverId = authProvider.firebaseUser!.uid;
        print('✅ Iniciando listener de entregas pendientes para: $driverId');
        deliveryProvider.listenToPendingDeliveries(driverId);
        deliveryProvider.getCurrentLocation();
      } else {
        print('❌ ERROR: No hay usuario autenticado');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundGray,
      appBar: AppBar(
        title: const Text('Entregas Pendientes'),
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
      ),
      body: Consumer<DeliveryProvider>(
        builder: (context, deliveryProvider, child) {
          final pendingDeliveries = deliveryProvider.pendingDeliveries;

          print('🔍 DEBUG DebtorScreen BUILD: ${pendingDeliveries.length} entregas pendientes');

          if (deliveryProvider.isLoading) {
            return const Center(
              child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryGreen)),
            );
          }

          if (pendingDeliveries.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inbox_outlined, size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('No hay entregas pendientes', style: AppTextStyles.heading2.copyWith(color: Colors.grey[600])),
                  const SizedBox(height: 8),
                  Text(
                    'Las entregas que aceptes\naparecerán aquí',
                    style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey[500]),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          return Column(
            children: [
              // Header con contador de entregas
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5, offset: const Offset(0, 2)),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryGreen.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.local_shipping, color: AppColors.primaryGreen, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Entregas pendientes', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey[600])),
                        Text(
                          '${pendingDeliveries.length} ${pendingDeliveries.length == 1 ? "entrega" : "entregas"}',
                          style: AppTextStyles.heading2.copyWith(
                            color: AppColors.primaryGreen,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Botón para mostrar recorridos
              if (pendingDeliveries.length >= 2)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  color: AppColors.secondaryYellow.withOpacity(0.2),
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (context) => const RoutePreviewScreen()));
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 3,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.route, size: 24),
                        const SizedBox(width: 8),
                        Text(
                          'Mostrar recorridos',
                          style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),

              // Lista de entregas ordenadas por proximidad
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: pendingDeliveries.length,
                  itemBuilder: (context, index) {
                    final delivery = pendingDeliveries[index];
                    final distance = deliveryProvider.getDistanceToDelivery(delivery);

                    return _buildDeliveryCard(context, delivery, index + 1, distance);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDeliveryCard(BuildContext context, Delivery delivery, int order, double? distance) {
    // Determinar color de prioridad
    Color priorityColor;
    IconData priorityIcon;
    switch (delivery.priority) {
      case Priority.alta:
        priorityColor = Colors.red;
        priorityIcon = Icons.priority_high;
        break;
      case Priority.media:
        priorityColor = Colors.orange;
        priorityIcon = Icons.warning_amber;
        break;
      case Priority.baja:
        priorityColor = Colors.blue;
        priorityIcon = Icons.low_priority;
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: order == 1 ? AppColors.primaryGreen.withOpacity(0.5) : Colors.transparent, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header con orden y prioridad
            Row(
              children: [
                // Número de orden
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: order == 1 ? AppColors.primaryGreen : Colors.grey[300],
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '$order',
                      style: AppTextStyles.heading2.copyWith(
                        color: order == 1 ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Prioridad
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: priorityColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: priorityColor, width: 1.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(priorityIcon, color: priorityColor, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        delivery.priority.name.toUpperCase(),
                        style: AppTextStyles.bodySmall.copyWith(color: priorityColor, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // Badge de más cercano
                if (order == 1)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.primaryGreen, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      'MÁS CERCANO',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 12),

            // Nombre del deudor
            Row(
              children: [
                const Icon(Icons.person, color: AppColors.primaryGreen, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    delivery.debtorName,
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
                Icon(Icons.location_on, color: AppColors.errorRed, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(delivery.address, style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey[700])),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Footer con distancia y documento
            Row(
              children: [
                // Distancia
                if (distance != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryYellow.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.navigation, color: AppColors.primaryGreen, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          '${(distance / 1000).toStringAsFixed(1)} km',
                          style: AppTextStyles.bodySmall.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryGreen,
                          ),
                        ),
                      ],
                    ),
                  ),

                const Spacer(),

                // Tipo de documento
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      const Icon(Icons.description, color: Colors.grey, size: 16),
                      const SizedBox(width: 4),
                      Text(delivery.documentType, style: AppTextStyles.bodySmall.copyWith(color: Colors.grey[700])),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
