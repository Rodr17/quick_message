import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../models/delivery.dart';

/// Etiqueta con degradado del estado de una entrega (historial y detalle).
class DeliveryStatusBadge extends StatelessWidget {
  final DeliveryStatus status;
  final double? fontSize;
  final double? verticalPadding;

  const DeliveryStatusBadge({super.key, required this.status, this.fontSize, this.verticalPadding});

  static List<Color> _colores(DeliveryStatus status) => switch (status) {
    DeliveryStatus.entregada => const [AppColors.primaryGreen, AppColors.secondaryYellow],
    DeliveryStatus.enRuta => const [Color(0xFF0779BE), AppColors.accentBlue, Color(0xFF99E6FF)],
    DeliveryStatus.pendiente => const [AppColors.errorRed, Color(0xFFFF0000)],
    DeliveryStatus.disponible => const [Colors.grey, Colors.grey],
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: verticalPadding ?? 2.h),
      decoration: ShapeDecoration(
        gradient: LinearGradient(colors: _colores(status), begin: Alignment.centerLeft, end: Alignment.centerRight),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      ),
      child: Text(
        status.label,
        style: AppTextStyles.badge.copyWith(color: Colors.white, fontSize: fontSize),
      ),
    );
  }
}
