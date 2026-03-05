import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../providers/delivery_provider.dart';
import '../../models/delivery.dart';

class DeliveryDetailsScreen extends StatefulWidget {
  final String deliveryId;

  const DeliveryDetailsScreen({super.key, required this.deliveryId});

  @override
  State<DeliveryDetailsScreen> createState() => _DeliveryDetailsScreenState();
}

class _DeliveryDetailsScreenState extends State<DeliveryDetailsScreen> {
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _referenceNameController = TextEditingController();
  final TextEditingController _referencePhoneController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    _referenceNameController.dispose();
    _referencePhoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DeliveryProvider>(
      builder: (context, deliveryProvider, child) {
        // Try to find delivery in available deliveries first
        Delivery? delivery;

        try {
          delivery = deliveryProvider.availableDeliveries.firstWhere((d) => d.id == widget.deliveryId);
        } catch (e) {
          // If not found in available, try pending
          try {
            delivery = deliveryProvider.pendingDeliveries.firstWhere((d) => d.id == widget.deliveryId);
          } catch (e) {
            // If not found in pending, try completed
            try {
              delivery = deliveryProvider.completedDeliveries.firstWhere((d) => d.id == widget.deliveryId);
            } catch (e) {
              // If not found anywhere, show error
              return Center(child: Text('Entrega no encontrada', style: AppTextStyles.bodyLarge));
            }
          }
        }

        return Scaffold(
          backgroundColor: AppColors.backgroundWhite,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: false,
            toolbarHeight: 74.h,
            leadingWidth: AppSpacing.pagePaddingHorizontal + 50.w,
            titleSpacing: 0,
            leading: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(left: 20.w),
                child: IconButton(
                  icon: Icon(Icons.arrow_back, color: AppColors.textPrimary),
                  onPressed: () => context.pop(),
                  splashRadius: 24.r,
                ),
              ),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3.h,
              children: [
                Text(_shouldShowFullName(delivery) ? delivery.debtorName : _maskName(delivery.debtorName)),
                Text(
                  'Detalles de entrega',
                  style: AppTextStyles.bodyLarge.copyWith(fontSize: 14.sp, color: Color(0xFF171717)),
                ),
              ],
            ),
            titleTextStyle: AppTextStyles.appBarTitle.copyWith(fontFamily: 'Inter', fontSize: 18.sp),
            actions: [
              Padding(
                padding: EdgeInsets.only(right: AppSpacing.pagePaddingHorizontal),
                child: Material(
                  color: const Color(0xFFE5E5E5),
                  borderRadius: BorderRadius.circular(AppSpacing.avatarRadius),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => {},
                    child: Container(
                      width: 40.w,
                      height: 40.h,
                      padding: EdgeInsets.all(5.r),
                      child: Image.asset('assets/icons/common/support.png'),
                    ),
                  ),
                ),
              ),
            ],
            shape: Border(
              bottom: BorderSide(color: AppColors.textHint, width: .5.w),
            ),
          ),
          body: SingleChildScrollView(
            padding: AppSpacing.pagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Sección Dirección
                _buildInfoField('Dirección', delivery.address),

                SizedBox(height: AppSpacing.lg),

                // Sección Tipo de entrega
                _buildInfoField('Tipo de entrega', delivery.documentType),

                SizedBox(height: AppSpacing.lg),

                // Sección Información adicional
                // Status
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Estado de entrega',
                      style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF6D6E71), height: 1.43),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 2.h),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0779BE), AppColors.accentBlue],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Text(
                        'En progreso',
                        style: AppTextStyles.badge.copyWith(fontSize: 14.sp, color: Colors.white, height: 1.43),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 10.h),

                _buildInfoField('Fecha asignada', _formatDate(delivery.createdAt), isRow: true),

                SizedBox(height: 10.h),

                _buildInfoField('Vencimiento', _formatDate(delivery.deadline), isRow: true),

                SizedBox(height: 10.h),

                _buildInfoField('Pago por entrega', '\$${delivery.payment.toStringAsFixed(2)}', isRow: true),

                SizedBox(height: AppSpacing.lg),

                // Reference name
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nombre', style: AppTextStyles.bodyMedium.copyWith(height: 1.43)),
                    SizedBox(height: 2.h),
                    TextField(
                      controller: _referenceNameController,
                      style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717), height: 1.43),
                      decoration: InputDecoration(
                        hintText: 'Nombre de referencia',
                        hintStyle: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF6D6E71), height: 1.43),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: const Color(0xFFE5E7EB)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: const Color(0xFFE5E7EB)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: const Color(0xFF0779BE), width: 2),
                        ),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: AppSpacing.xl + 3.h),

                // Reference phone
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Teléfono', style: AppTextStyles.bodyMedium.copyWith(height: 1.43)),
                    SizedBox(height: 2.h),
                    TextField(
                      controller: _referencePhoneController,
                      keyboardType: TextInputType.phone,
                      style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717), height: 1.43),
                      decoration: InputDecoration(
                        hintText: 'Teléfono de referencia',
                        hintStyle: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF6D6E71), height: 1.43),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: const Color(0xFFE5E7EB)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: const Color(0xFFE5E7EB)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: const Color(0xFF0779BE), width: 2),
                        ),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: AppSpacing.xl + 3.h),

                // Notes section
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Notas', style: AppTextStyles.bodyMedium.copyWith(height: 1.43)),
                    SizedBox(height: 2.h),
                    TextField(
                      controller: _notesController,
                      maxLines: 4,
                      style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717), height: 1.43),
                      decoration: InputDecoration(
                        hintText: 'Escriba sus observaciones o notas adicionales',
                        hintStyle: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF6D6E71), height: 1.43),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: const Color(0xFFE5E7EB)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: const Color(0xFFE5E7EB)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: BorderSide(color: const Color(0xFF0779BE), width: 2),
                        ),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: AppSpacing.lg),

                // Download PDF text button
                Center(
                  child: GestureDetector(
                    onTap: () {},
                    child: Text(
                      'Descargar documento PDF',
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0779BE),
                        height: 1.5,
                      ),
                    ),
                  ),
                ),

                SizedBox(height: AppSpacing.lg),

                // Scan document button
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0779BE), AppColors.accentBlue],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: ElevatedButton(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                    ),
                    child: Text(
                      'Escanear documento',
                      style: AppTextStyles.buttonLarge.copyWith(fontSize: 18.sp, height: 1.33),
                    ),
                  ),
                ),

                SizedBox(height: AppSpacing.xxxl),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoField(String label, String value, {bool isRow = false}) {
    return isRow
        ? Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF6D6E71), height: 1.43)),
              Text(value, style: AppTextStyles.bodyMedium.copyWith(height: 1.43)),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF6D6E71))),

              SizedBox(height: 5.h),

              Text(
                value,
                style: AppTextStyles.bodyLarge.copyWith(
                  fontFamily: 'Inter',
                  color: const Color(0xFF171717),
                  height: 1.5,
                ),
              ),
            ],
          );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  /// Verifica si debe mostrar el nombre completo
  /// Solo muestra nombre completo si la entrega ya fue aceptada
  bool _shouldShowFullName(Delivery delivery) {
    return delivery.status != 'disponible';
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
}
