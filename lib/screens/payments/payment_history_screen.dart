import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../models/payment.dart';
import '../../providers/auth_provider.dart';
import '../../providers/delivery_provider.dart';
import '../../services/analytics_service.dart';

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
        context.read<DeliveryProvider>().listenToDriverPayments(authProvider.firebaseUser!.uid);
      }
      AnalyticsService.instance.logPaymentViewed();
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
          final payments = deliveryProvider.driverPayments;

          if (payments.isEmpty) {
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
            padding: AppSpacing.pagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Título "Historial de pagos"
                Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.md),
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
                  child: ListView.separated(
                    separatorBuilder: (context, index) => SizedBox(height: 20.h),
                    itemCount: payments.length,
                    itemBuilder: (context, index) {
                      final payment = payments[index];
                      final date = payment.paidAt ?? payment.createdAt;
                      final dateStr =
                          '${_getMonthName(date.month)} ${date.day.toString().padLeft(2, '0')}, ${date.year}';

                      return _buildPaymentCard(
                        type: payment.status.label,
                        date: dateStr,
                        amount: '\$${payment.amount.toStringAsFixed(2)}',
                        status: payment.status.label,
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
    final isPaid = status == PaymentStatus.paid.label;
    final isRejected = status == PaymentStatus.rejected.label;

    final List<Color> badgeColors = isPaid
        ? [AppColors.primaryGreen, AppColors.secondaryYellow]
        : isRejected
        ? [const Color(0xFFDC2626), const Color(0xFFF87171)]
        : [const Color(0xFF0779BE), AppColors.accentBlue, const Color(0xFF99E6FF)];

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
                  type,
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
                style: AppTextStyles.bodyLarge.copyWith(fontFamily: 'Inter', color: const Color(0xFF171717)),
              ),

              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: badgeColors,
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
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
