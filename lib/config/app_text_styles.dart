import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'app_colors.dart';

/// Tipografía según diseño Figma
/// Fuentes: Manrope (principal) e Inter (secundaria)
class AppTextStyles {
  // ========== FUENTES ==========

  static const String primaryFont = 'Manrope';
  static const String secondaryFont = 'Inter';

  // ========== HEADINGS ==========

  /// Heading 1 - Títulos principales de páginas
  /// Tamaño: 20px, Peso: Bold (700)
  /// Uso: Splash, onboarding, títulos principales
  static TextStyle heading1 = TextStyle(
    fontFamily: primaryFont,
    fontSize: 20.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 0,
    letterSpacing: 0,
  );

  /// Heading 2 - Subtítulos importantes
  /// Tamaño: 20px, Peso: Bold (700)
  /// Uso: Títulos de secciones, headers de páginas
  static TextStyle heading2 = TextStyle(
    fontFamily: primaryFont,
    fontSize: 20.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.25.h,
    letterSpacing: -0.3,
  );

  /// Heading 3 - Subtítulos de componentes
  /// Tamaño: 20px, Peso: Bold (700)
  /// Uso: Títulos de cards, modals, dialogs
  static TextStyle heading3 = TextStyle(
    fontFamily: primaryFont,
    fontSize: 20.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 0,
    letterSpacing: 0,
  );

  /// Heading 4 - Subtítulos pequeños
  /// Tamaño: 18px, Peso: SemiBold (600)
  /// Uso: Subtítulos de listas, grupos
  static TextStyle heading4 = TextStyle(
    fontFamily: primaryFont,
    fontSize: 18.sp,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 0,
    letterSpacing: 0,
  );

  // ========== BODY TEXT ==========

  /// Body Large - Texto principal grande
  /// Tamaño: 16px, Peso: Regular (400)
  /// Uso: Párrafos importantes, descripciones destacadas
  static TextStyle bodyLarge = TextStyle(
    fontFamily: primaryFont,
    fontSize: 16.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 0,
    letterSpacing: 0,
  );

  /// Body Medium - Texto principal estándar
  /// Tamaño: 14px, Peso: Regular (400)
  /// Uso: Contenido general, descripciones, listas
  static TextStyle bodyMedium = TextStyle(
    fontFamily: secondaryFont,
    fontSize: 14.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 0,
    letterSpacing: 0,
  );

  /// Body Small - Texto secundario pequeño
  /// Tamaño: 12px, Peso: Regular (400)
  /// Uso: Notas, fechas, metadatos
  static TextStyle bodySmall = TextStyle(
    fontFamily: secondaryFont,
    fontSize: 12.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 0,
    letterSpacing: 0,
  );

  /// Caption - Texto muy pequeño
  /// Tamaño: 10px, Peso: Regular (400)
  /// Uso: Disclaimers, timestamps, ayudas
  static TextStyle caption = TextStyle(
    fontFamily: primaryFont,
    fontSize: 10.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 0,
    letterSpacing: 0,
  );

  // ========== BUTTONS ==========

  /// Button Large - Botones principales
  /// Tamaño: 20px, Peso: Bold (700)
  /// Uso: Botones primarios de acción
  static TextStyle buttonLarge = TextStyle(
    fontFamily: primaryFont,
    fontSize: 20.sp,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    height: 0,
    letterSpacing: 0,
  );

  /// Button Medium - Botones secundarios
  /// Tamaño: 16px, Peso: SemiBold (600)
  /// Uso: Botones secundarios, terciarios
  static TextStyle buttonMedium = TextStyle(
    fontFamily: primaryFont,
    fontSize: 16.sp,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 1.0.h,
    letterSpacing: 0,
  );

  /// Button Small - Botones pequeños
  /// Tamaño: 14px, Peso: SemiBold (600)
  /// Uso: Botones de acciones rápidas, chips
  static TextStyle buttonSmall = TextStyle(
    fontFamily: primaryFont,
    fontSize: 14.sp,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 1.0,
    letterSpacing: 0.1,
  );

  // ========== INPUTS ==========

  /// Input Label - Etiquetas de campos
  /// Tamaño: 14px, Peso: Regular (400)
  /// Uso: Labels de inputs, campos de formulario
  static TextStyle inputLabel = TextStyle(
    fontFamily: secondaryFont,
    fontSize: 14.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    // height: 1.2.h,
    letterSpacing: 0,
  );

  /// Input Text - Texto ingresado
  /// Tamaño: 16px, Peso: Regular (400)
  /// Uso: Texto dentro de inputs
  static TextStyle inputText = TextStyle(
    fontFamily: secondaryFont,
    fontSize: 14.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    // height: 1.5.h,
    letterSpacing: 0,
  );

  /// Input Hint - Placeholders
  /// Tamaño: 14px, Peso: Light (300)
  /// Uso: Placeholders de inputs
  static TextStyle inputHint = TextStyle(
    fontFamily: secondaryFont,
    fontSize: 14.sp,
    fontWeight: FontWeight.w300,
    color: AppColors.textHint,
    height: 1.4,
    letterSpacing: 0,
  );

  /// Input Error - Mensajes de error
  /// Tamaño: 12px, Peso: Regular (400)
  /// Uso: Mensajes de validación
  static TextStyle inputError = TextStyle(
    fontFamily: primaryFont,
    fontSize: 12.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.errorRed,
    height: 1.3,
    letterSpacing: 0,
  );

  // ========== NAVIGATION ==========

  /// Nav Label - Etiquetas de navegación inactivas
  /// Tamaño: 12px, Peso: Medium (500)
  /// Uso: Bottom navigation bar items
  static TextStyle navLabel = TextStyle(
    fontFamily: primaryFont,
    fontSize: 12.sp,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 1.0,
    letterSpacing: 0,
  );

  /// Nav Label Active - Etiquetas de navegación activas
  /// Tamaño: 12px, Peso: Bold (700)
  /// Uso: Bottom navigation bar item seleccionado
  static TextStyle navLabelActive = TextStyle(
    fontFamily: primaryFont,
    fontSize: 12.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.primaryGreen,
    height: 1.0,
    letterSpacing: 0,
  );

  /// AppBar Title - Títulos de AppBar
  /// Tamaño: 20px, Peso: Bold (700)
  /// Uso: Títulos en AppBar
  static TextStyle appBarTitle = TextStyle(
    fontFamily: primaryFont,
    fontSize: 20.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    // height: 1.2.h,
    // letterSpacing: -0.1,
  );

  // ========== SPECIAL ==========

  /// Link - Enlaces
  /// Tamaño: 14px, Peso: Medium (500)
  /// Uso: Links, textos clickeables
  static TextStyle link = TextStyle(
    fontFamily: secondaryFont,
    fontSize: 12.sp,
    fontWeight: FontWeight.w700,
    color: AppColors.accentBlue,
    height: 0,
    letterSpacing: 0,
    decoration: TextDecoration.underline,
  );

  /// Badge - Badges y tags
  /// Tamaño: 12px, Peso: SemiBold (600)
  /// Uso: Status badges, tags
  static TextStyle badge = TextStyle(
    fontFamily: secondaryFont,
    fontSize: 12.sp,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 0,
    letterSpacing: 0,
  );

  /// Overline - Texto superior
  /// Tamaño: 10px, Peso: SemiBold (600)
  /// Uso: Categorías, secciones superiores
  static TextStyle overline = TextStyle(
    fontFamily: primaryFont,
    fontSize: 10.sp,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
    height: 1.2,
    letterSpacing: 0.5,
  );

  // ========== HELPER METHODS ==========

  /// Aplicar color a cualquier estilo
  static TextStyle withColor(TextStyle style, Color color) {
    return style.copyWith(color: color);
  }

  /// Aplicar peso a cualquier estilo
  static TextStyle withWeight(TextStyle style, FontWeight weight) {
    return style.copyWith(fontWeight: weight);
  }

  /// Aplicar tamaño a cualquier estilo
  static TextStyle withSize(TextStyle style, double size) {
    return style.copyWith(fontSize: size);
  }
}
