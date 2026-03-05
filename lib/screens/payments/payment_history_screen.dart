import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/delivery_provider.dart';

class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key});

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.firebaseUser != null) {
        context.read<DeliveryProvider>().listenToCompletedDeliveries(authProvider.firebaseUser!.uid);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundWhite,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundWhite,
        elevation: 0,
        centerTitle: true,
        title: Text('Pagos'),
        titleTextStyle: AppTextStyles.appBarTitle.copyWith(
          fontFamily: 'Inter',
          fontSize: 18.sp,
          color: const Color(0xFF6D6E71),
        ),
        shape: Border(
          bottom: BorderSide(color: AppColors.dividerGray, width: 1.w),
        ),
        // leadingWidth: AppSpacing.pagePaddingHorizontal + 5.w,
      ),
      body: Consumer<DeliveryProvider>(
        builder: (context, deliveryProvider, child) {
          final completedDeliveries = deliveryProvider.completedDeliveries;

          if (completedDeliveries.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long, size: 64.sp, color: AppColors.textHint),
                  SizedBox(height: 16.h),
                  Text('No hay pagos registrados', style: AppTextStyles.bodyLarge),
                ],
              ),
            );
          }

          return Container(
            color: const Color(0xFFFAFAFA),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Título "Historial de pagos"
                Padding(
                  padding: EdgeInsets.only(
                    left: AppSpacing.pagePaddingHorizontal,
                    right: AppSpacing.pagePaddingHorizontal,
                    top: 22.h,
                    bottom: AppSpacing.md,
                  ),
                  child: Text(
                    'Historial de pagos',
                    style: AppTextStyles.heading1.copyWith(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF171717),
                    ),
                  ),
                ),

                // Lista de pagos
                Expanded(
                  child: ListView.builder(
                    padding: EdgeInsets.symmetric(horizontal: AppSpacing.pagePaddingHorizontal, vertical: 10.h),
                    itemCount: completedDeliveries.length,
                    itemBuilder: (context, index) {
                      final delivery = completedDeliveries[index];
                      final date = delivery.completedAt;
                      debugPrint(
                        'Delivery completedAt: ${delivery.completedAt}',
                      ); // Agrega este print para verificar el valor de completedAt
                      final dateStr = date != null
                          ? '${_getMonthName(date.month)} ${date.day.toString().padLeft(2, '0')}, ${date.year}'
                          : 'Mes 00, 0000';

                      return _buildPaymentCard(
                        type: delivery.documentType,
                        date: dateStr,
                        amount: '\$${delivery.payment.toStringAsFixed(2)}',
                        status: 'Pagado',
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _getMonthName(int month) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return months[month - 1];
  }

  Widget _buildPaymentCard({
    required String type,
    required String date,
    required String amount,
    required String status,
  }) {
    final isPaid = status.toLowerCase() == 'pagado';

    return Container(
      padding: EdgeInsets.all(17.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1.w),
        boxShadow: [BoxShadow(color: const Color(0x0C000000), blurRadius: 2.r, offset: Offset(0, 1.h))],
      ),
      child: Row(
        children: [
          // Ícono circular
          SizedBox(
            width: 50.w,
            height: 50.h,
            child: Image.asset(
              isPaid ? 'assets/icons/common/payment-check.png' : 'assets/icons/common/payment-process.png',
              width: 50.w,
              height: 50.h,
            ),
          ),

          SizedBox(width: 16.w),

          // Tipo y fecha
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  // type,
                  isPaid ? 'Entregado' : 'Verificación',
                  style: AppTextStyles.bodyLarge.copyWith(fontFamily: 'Inter', color: const Color(0xFF171717)),
                ),

                Text(date, style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF737373))),
              ],
            ),
          ),

          // Monto y badge
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amount,
                style: AppTextStyles.bodyLarge.copyWith(
                  fontFamily: 'Inter',
                  color: const Color(0xFF171717),
                ),
              ),
              
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 2.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isPaid
                        ? [AppColors.primaryGreen, AppColors.secondaryYellow]
                        : [const Color(0xFF0779BE), AppColors.accentBlue, const Color(0xFF99E6FF)],
                    begin: Alignment(0.00, 0.50),
                    end: Alignment(1.00, 0.50),
                  ),
                  borderRadius: BorderRadius.circular(15.r),
                ),
                child: Text(status, style: AppTextStyles.badge.copyWith(color: Colors.white)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
