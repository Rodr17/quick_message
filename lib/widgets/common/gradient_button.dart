import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';

/// Botón principal con gradiente verde-amarillo según diseño Figma
class GradientButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final double? width;
  final double? height;
  final TextStyle? textStyle;
  final BorderRadius? borderRadius;
  final List<Color>? gradientColors;
  final Widget? icon;

  const GradientButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.width,
    this.height,
    this.textStyle,
    this.borderRadius,
    this.gradientColors,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null && !isLoading;

    return SizedBox(
      width: width ?? double.infinity,
      height: height ?? 47.h,
      child: Container(
        decoration: BoxDecoration(
          gradient: isEnabled
              ? LinearGradient(
                  colors: gradientColors ?? [AppColors.primaryGreen, AppColors.secondaryYellow],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                )
              : null,
          color: isEnabled ? null : AppColors.backgroundDisabled,
          borderRadius: borderRadius ?? AppSpacing.buttonBorderRadius,
          boxShadow: isEnabled
              ? [
                  BoxShadow(
                    color: AppColors.primaryGreen.withValues(alpha: 0.3),
                    blurRadius: 8.r,
                    offset: Offset(0, 4.r),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isEnabled ? onPressed : null,
            borderRadius: borderRadius ?? AppSpacing.buttonBorderRadius,
            child: Center(
              child: isLoading
                  ? SizedBox(
                      width: 24.w,
                      height: 24.h,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5.w,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[icon!, SizedBox(width: 8.w)],
                        Text(text, style: textStyle ?? AppTextStyles.buttonLarge),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón secundario sin gradiente
class OutlineButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final double? width;
  final double? height;
  final Color? borderColor;
  final Color? textColor;
  final Widget? icon;

  const OutlineButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.width,
    this.height,
    this.borderColor,
    this.textColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null && !isLoading;
    final effectiveBorderColor = borderColor ?? AppColors.primaryGreen;
    final effectiveTextColor = textColor ?? AppColors.primaryGreen;

    return SizedBox(
      width: width ?? double.infinity,
      height: height ?? 47.h,
      child: OutlinedButton(
        onPressed: isEnabled ? onPressed : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: effectiveTextColor,
          side: BorderSide(color: isEnabled ? effectiveBorderColor : AppColors.borderGray, width: 2.w),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
        ),
        child: isLoading
            ? SizedBox(
                width: 24.w,
                height: 24.h,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5.w,
                  valueColor: AlwaysStoppedAnimation<Color>(effectiveTextColor),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[icon!, SizedBox(width: 8.w)],
                  Text(
                    text,
                    style: AppTextStyles.buttonMedium.copyWith(
                      color: isEnabled ? effectiveTextColor : AppColors.textDisabled,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Botón de texto simple
class TextButtonCustom extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final Color? textColor;
  final TextStyle? textStyle;
  final Widget? icon;

  const TextButtonCustom({super.key, required this.text, this.onPressed, this.textColor, this.textStyle, this.icon});

  @override
  Widget build(BuildContext context) {
    final effectiveTextColor = textColor ?? AppColors.primaryGreen;

    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: effectiveTextColor,
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[icon!, SizedBox(width: 8.w)],
          Text(text, style: textStyle ?? AppTextStyles.buttonMedium.copyWith(color: effectiveTextColor)),
        ],
      ),
    );
  }
}
