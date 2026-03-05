import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'app_colors.dart';

/// Tipografía responsiva según diseño Figma usando flutter_screenutil
/// Fuentes: Manrope (principal) e Inter (secundaria)
/// Design Size: 393x852
class AppTextStylesResponsive {
  // ========== FUENTES ==========

  static const String primaryFont = 'Manrope';
  static const String secondaryFont = 'Inter';

  // ========== HEADINGS ==========

  /// Heading 1 - Títulos principales de páginas
  /// Tamaño: 28sp, Peso: Bold (700)
  static TextStyle get heading1 => TextStyle(
    fontFamily: primaryFont,
    fontSize: 28.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.2,
    letterSpacing: -0.5,
  );

  /// Heading 2 - Subtítulos importantes
  /// Tamaño: 24sp, Peso: Bold (700)
  static TextStyle get heading2 => TextStyle(
    fontFamily: primaryFont,
    fontSize: 24.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.25,
    letterSpacing: -0.3,
  );

  /// Heading 3 - Subtítulos de componentes
  /// Tamaño: 20sp, Peso: Bold (700)
  static TextStyle get heading3 => TextStyle(
    fontFamily: primaryFont,
    fontSize: 20.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.3,
    letterSpacing: -0.2,
  );

  /// Heading 4 - Subtítulos pequeños
  /// Tamaño: 18sp, Peso: SemiBold (600)
  static TextStyle get heading4 => TextStyle(
    fontFamily: primaryFont,
    fontSize: 18.sp,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.4,
    letterSpacing: -0.1,
  );

  // ========== BODY TEXT ==========

  /// Body Large - Texto principal grande
  /// Tamaño: 16sp, Peso: Regular (400)
  static TextStyle get bodyLarge => TextStyle(
    fontFamily: primaryFont,
    fontSize: 16.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.5,
    letterSpacing: 0,
  );

  /// Body Medium - Texto principal estándar
  /// Tamaño: 14sp, Peso: Regular (400)
  static TextStyle get bodyMedium => TextStyle(
    fontFamily: primaryFont,
    fontSize: 14.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.5,
    letterSpacing: 0,
  );

  /// Body Small - Texto auxiliar
  /// Tamaño: 12sp, Peso: Regular (400)
  static TextStyle get bodySmall => TextStyle(
    fontFamily: primaryFont,
    fontSize: 12.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.4,
    letterSpacing: 0,
  );

  // ========== BUTTON TEXT ==========

  /// Button Large - Texto de botones principales
  /// Tamaño: 20sp, Peso: Bold (700)
  static TextStyle get buttonLarge => TextStyle(
    fontFamily: primaryFont,
    fontSize: 20.sp,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    height: 1.2,
    letterSpacing: 0,
  );

  /// Button Medium - Texto de botones secundarios
  /// Tamaño: 16sp, Peso: SemiBold (600)
  static TextStyle get buttonMedium => TextStyle(
    fontFamily: primaryFont,
    fontSize: 16.sp,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 1.25,
    letterSpacing: 0,
  );

  /// Button Small - Texto de botones pequeños
  /// Tamaño: 14sp, Peso: SemiBold (600)
  static TextStyle get buttonSmall => TextStyle(
    fontFamily: primaryFont,
    fontSize: 14.sp,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 1.3,
    letterSpacing: 0,
  );

  // ========== INPUT TEXT ==========

  /// Input Label - Etiqueta de campos de entrada
  /// Tamaño: 14sp, Peso: SemiBold (600)
  static TextStyle get inputLabel => TextStyle(
    fontFamily: primaryFont,
    fontSize: 14.sp,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.4,
    letterSpacing: 0,
  );

  /// Input Text - Texto dentro del input
  /// Tamaño: 16sp, Peso: Regular (400)
  static TextStyle get inputText => TextStyle(
    fontFamily: primaryFont,
    fontSize: 16.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.5,
    letterSpacing: 0,
  );

  /// Input Hint - Placeholder del input
  /// Tamaño: 16sp, Peso: Light (300)
  static TextStyle get inputHint => TextStyle(
    fontFamily: primaryFont,
    fontSize: 16.sp,
    fontWeight: FontWeight.w300,
    color: AppColors.textHint,
    height: 1.5,
    letterSpacing: 0,
  );

  /// Input Error - Mensaje de error
  /// Tamaño: 12sp, Peso: Regular (400)
  static TextStyle get inputError => TextStyle(
    fontFamily: primaryFont,
    fontSize: 12.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.errorRed,
    height: 1.3,
    letterSpacing: 0,
  );

  // ========== NAVIGATION ==========

  /// Nav Label - Etiqueta de navegación inactiva
  /// Tamaño: 11sp, Peso: Medium (500)
  static TextStyle get navLabel => TextStyle(
    fontFamily: primaryFont,
    fontSize: 11.sp,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 1.2,
    letterSpacing: 0,
  );

  /// Nav Label Active - Etiqueta de navegación activa
  /// Tamaño: 12sp, Peso: Bold (700)
  static TextStyle get navLabelActive => TextStyle(
    fontFamily: primaryFont,
    fontSize: 12.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.primaryGreen,
    height: 1.2,
    letterSpacing: 0,
  );

  // ========== APP BAR ==========

  /// App Bar Title - Título del app bar
  /// Tamaño: 18sp, Peso: Bold (700)
  static TextStyle get appBarTitle => TextStyle(
    fontFamily: primaryFont,
    fontSize: 18.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.3,
    letterSpacing: 0,
  );

  // ========== SPECIALTY ==========

  /// Link - Texto de enlaces
  /// Tamaño: 14sp, Peso: SemiBold (600)
  static TextStyle get link => TextStyle(
    fontFamily: primaryFont,
    fontSize: 14.sp,
    fontWeight: FontWeight.w600,
    color: AppColors.accentBlue,
    height: 1.4,
    letterSpacing: 0,
    decoration: TextDecoration.underline,
  );

  /// Badge - Texto de badges/insignias
  /// Tamaño: 10sp, Peso: Bold (700)
  static TextStyle get badge => TextStyle(
    fontFamily: secondaryFont,
    fontSize: 10.sp,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    height: 1.2,
    letterSpacing: 0.3,
  );

  /// Overline - Texto sobrescrito
  /// Tamaño: 10sp, Peso: SemiBold (600)
  static TextStyle get overline => TextStyle(
    fontFamily: primaryFont,
    fontSize: 10.sp,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
    height: 1.5,
    letterSpacing: 1.5,
  );

  /// Caption - Texto de pie de foto/caption
  /// Tamaño: 11sp, Peso: Regular (400)
  static TextStyle get caption => TextStyle(
    fontFamily: secondaryFont,
    fontSize: 11.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.3,
    letterSpacing: 0.2,
  );

  // ========== HELPERS ==========

  /// Aplicar un color personalizado a cualquier estilo
  static TextStyle withColor(TextStyle style, Color color) {
    return style.copyWith(color: color);
  }

  /// Aplicar un peso personalizado a cualquier estilo
  static TextStyle withWeight(TextStyle style, FontWeight weight) {
    return style.copyWith(fontWeight: weight);
  }

  /// Aplicar un tamaño personalizado a cualquier estilo
  static TextStyle withSize(TextStyle style, double size) {
    return style.copyWith(fontSize: size.sp);
  }
}
