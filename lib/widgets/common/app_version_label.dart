import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../providers/update_controller.dart';

/// Versión instalada en formato semántico (`v1.0.8`), al pie del Login y del
/// Perfil. [prefix] antepone texto (p. ej. "Quick Message D2D · ").
class AppVersionLabel extends StatelessWidget {
  const AppVersionLabel({super.key, this.prefix = ''});

  final String prefix;

  @override
  Widget build(BuildContext context) {
    final label = context.select<UpdateController, String>((c) => c.installedLabel);
    if (label.isEmpty) return const SizedBox.shrink();
    return Text(
      '$prefix$label',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12.sp,
        fontWeight: FontWeight.w600,
        letterSpacing: .24,
        color: AppColors.textSecondary,
      ),
    );
  }
}
