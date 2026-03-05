import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:quick_message/config/app_colors.dart';
import 'package:quick_message/config/app_spacing.dart';
import '../../config/app_text_styles.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  List _historyDeliveries() {
    return [
      _buildDeliveryCard(
        name: 'Sarah Johnson',
        type: 'Cartero || Investigación',
        date: 'Jan 15, 2025 at 2:30 PM',
        status: 'Entregado',
        showPDFButton: false,
      ),
      _buildDeliveryCard(
        name: 'Michael Chen',
        type: 'Cartero || Investigación',
        date: 'Jan 14, 2025 at 11:45 AM',
        status: 'En progreso',
        showPDFButton: true,
      ),
      _buildDeliveryCard(
        name: 'Emma Rodriguez',
        type: 'Cartero || Investigación',
        date: 'Jan 13, 2025 at 4:15 PM',
        status: 'Pendiente',
        showPDFButton: true,
      ),
      _buildDeliveryCard(
        name: 'Sarah Johnson',
        type: 'Cartero || Investigación',
        date: 'Jan 15, 2025 at 2:30 PM',
        status: 'Entregado',
        showPDFButton: false,
      ),
      _buildDeliveryCard(
        name: 'Michael Chen',
        type: 'Cartero || Investigación',
        date: 'Jan 14, 2025 at 11:45 AM',
        status: 'En progreso',
        showPDFButton: true,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final historyDeliveries = _historyDeliveries();
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        backgroundColor: AppColors.backgroundWhite,
        elevation: 0,
        centerTitle: true,
        title: Text('Historial de entregas'),
        titleTextStyle: AppTextStyles.appBarTitle.copyWith(fontFamily: 'Inter', fontSize: 18.sp, height: 1.56.h),
        shape: Border(
          bottom: BorderSide(color: AppColors.dividerGray, width: AppSpacing.borderWidthThin),
        ),
      ),
      body: Column(
        children: [
          // Filter buttons section
          Container(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.pagePaddingHorizontal + 5.w, vertical: AppSpacing.md),
            decoration: BoxDecoration(
              color: Color(0xFFFAFAFA),
              border: Border(
                bottom: BorderSide(color: AppColors.backgroundDisabled, width: AppSpacing.borderWidthThin),
              ),
            ),
            child: Column(
              children: [
                // First row
                Row(
                  children: [
                    Expanded(child: _buildFilterButton('Vencimiento')),
                    SizedBox(width: 8.w),
                    Expanded(child: _buildFilterButton('Deudor')),
                  ],
                ),
                SizedBox(height: AppSpacing.md),
                // Second row
                Row(
                  children: [
                    Expanded(child: _buildFilterButton('Tipo de entrega')),
                    SizedBox(width: 8.w),
                    Container(
                      width: 50.w,
                      height: 38.h,
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: AppColors.borderGray),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Image.asset('assets/icons/common/filter.png', width: 25.w, height: 25.h),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Delivery history list
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.pagePaddingHorizontal + 5.w,
                vertical: AppSpacing.sm,
              ),
              separatorBuilder: (context, index) => SizedBox(height: 12.h),
              itemCount: historyDeliveries.length,
              itemBuilder: (context, index) {
                return historyDeliveries[index];
              },

              // SizedBox(height: 20.h),
              // Tomar foto button
              // _buildPhotoButton(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterButton(String label) {
    return Container(
      height: 38.h,
      padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.borderGray),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.inputLabel.copyWith(color: const Color(0xFF404040))),
          Icon(Icons.keyboard_arrow_down, size: 16.sp, color: const Color(0xFF404040)),
        ],
      ),
    );
  }

  Widget _buildDeliveryCard({
    required String name,
    required String type,
    required String date,
    required String status,
    required bool showPDFButton,
  }) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.dividerGray),
        borderRadius: BorderRadius.circular(8.r),
        boxShadow: const [BoxShadow(color: Color(0x0C000000), blurRadius: 2, offset: Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with name, type and status
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717)),
                    ),
                    SizedBox(height: 4.h),
                    Text(type, style: AppTextStyles.bodySmall),
                  ],
                ),
              ),
              _buildStatusBadge(status),
            ],
          ),
          SizedBox(height: 6.h),
          // Date with icon
          Row(
            spacing: 4.w,
            children: [
              Icon(Icons.schedule, size: 12.sp, color: const Color(0xFF737373)),
              Text(
                date,
                style: AppTextStyles.bodySmall.copyWith(
                  color: const Color(0xFF737373),
                  height: 1.33.h,
                ),
              ),
            ],
          ),
          // PDF download button if needed
          if (showPDFButton) ...[
            SizedBox(height: 10.h),
            GestureDetector(
              onTap: () {},
              child: Text(
                'Descargar el PDF',
                style: AppTextStyles.link.copyWith(
                  color: const Color(0xFF0779BE),
                  decoration: TextDecoration.none
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color startColor, endColor;
    Color? mediumColor;
    String text;

    switch (status) {
      case 'Entregado':
        startColor = AppColors.primaryGreen;
        endColor = AppColors.secondaryYellow;
        text = 'Entregado';
        break;
      case 'En progreso':
        startColor = const Color(0xFF0779BE);
        mediumColor = AppColors.accentBlue;
        endColor = const Color(0xFF99E6FF);
        text = 'En progreso';
        break;
      case 'Pendiente':
        startColor = AppColors.errorRed;
        endColor = const Color(0xFFFF0000);
        text = 'Pendiente';
        break;
      default:
        startColor = Colors.grey;
        endColor = Colors.grey;
        text = status;
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: AppSpacing.xs),
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          colors: (mediumColor != null) ? [startColor, mediumColor, endColor] : [startColor, endColor],
          begin: Alignment(0.00, 0.50),
          end: Alignment(1.00, 0.50),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      ),
      child: Text(text, style: AppTextStyles.badge.copyWith(color: Colors.white)),
    );
  }

  Widget _buildPhotoButton() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 10.h),
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: Border.all(color: const Color(0xFFA3A3A3), width: 2),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.camera_alt_outlined, size: 16.sp, color: const Color(0xFF6D6E71)),
          SizedBox(width: 10.w),
          Text(
            'Tomar foto como evidencia',
            style: TextStyle(
              fontSize: 16.sp,
              color: const Color(0xFF6D6E71),
              fontWeight: FontWeight.w600,
              height: 24 / 16,
            ),
          ),
        ],
      ),
    );
  }
}
