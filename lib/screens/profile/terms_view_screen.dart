import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';

/// Pantalla de solo lectura de Términos y Condiciones.
/// Reutiliza el mismo contenido de Step5Terms pero sin checkbox ni firma,
/// ya que el usuario los aceptó durante el registro.
class TermsViewScreen extends StatelessWidget {
  const TermsViewScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
        title: Text('Términos y condiciones'),
        titleTextStyle: AppTextStyles.appBarTitle.copyWith(fontFamily: 'Inter', fontSize: 18.sp),
        shape: Border(
          bottom: BorderSide(color: AppColors.textHint, width: .5.w),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.pagePaddingHorizontal,
          vertical: AppSpacing.pagePaddingVertical,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Título con icono
            Row(
              children: [
                SizedBox(
                  width: 30.w,
                  height: 30.h,
                  child: Image.asset('assets/icons/steps/step5_icon.png', fit: BoxFit.contain),
                ),
                SizedBox(width: 15.w),
                Text('Términos y condiciones', style: AppTextStyles.heading2),
              ],
            ),

            SizedBox(height: AppSpacing.sm),

            Text(
              'Ultima actualización: 12 de Diciembre de 2025',
              style: AppTextStyles.bodySmall.copyWith(fontSize: 14.sp, color: AppColors.textPrimary),
            ),

            SizedBox(height: AppSpacing.xl),

            // Section 1
            Text('1. Aceptación de los Términos', style: AppTextStyles.heading3.copyWith(fontSize: 18.sp)),
            SizedBox(height: AppSpacing.xs),
            Padding(
              padding: EdgeInsets.only(left: 20.w),
              child: Text(
                'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat. Duis aute irure dolor in reprehenderit in voluptate velit esse cillum dolore eu fugiat nulla pariatur. Excepteur sint occaecat cupidatat non proident, sunt in culpa qui officia deserunt mollit anim id est laborum.',
                style: AppTextStyles.bodyMedium,
              ),
            ),

            SizedBox(height: AppSpacing.md),

            // Section 2
            Text('2. Licencia de uso', style: AppTextStyles.heading3.copyWith(fontSize: 18.sp)),
            SizedBox(height: AppSpacing.xs),
            Padding(
              padding: EdgeInsets.only(left: 20.w),
              child: Text(
                'Sed ut perspiciatis unde omnis iste natus error sit voluptatem accusantium doloremque laudantium, totam rem aperiam, eaque ipsa quae ab illo inventore veritatis et quasi architecto beatae vitae dicta sunt explicabo. Nemo enim ipsam voluptatem quia voluptas sit aspernatur aut odit aut fugit, sed quia consequuntur magni dolores eos qui ratione voluptatem sequi nesciunt. Neque porro quisquam est, qui dolorem ipsum quia dolor sit amet, consectetur, adipisci velit, sed quia non numquam eius modi tempora incidunt ut labore et dolore magnam aliquam quaerat voluptatem.',
                style: AppTextStyles.bodyMedium,
              ),
            ),

            SizedBox(height: AppSpacing.xl),

            // Indicador de aceptación previa
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              decoration: BoxDecoration(
                color: AppColors.primaryGreen.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: AppColors.primaryGreen.withValues(alpha: 0.3)),
              ),
              child: Row(
                spacing: 10.w,
                children: [
                  Icon(Icons.check_circle, color: AppColors.primaryGreen, size: 20.sp),
                  Expanded(
                    child: Text(
                      'Aceptaste los términos y condiciones.',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.primaryGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: AppSpacing.xxxl),
          ],
        ),
      ),
    );
  }
}
