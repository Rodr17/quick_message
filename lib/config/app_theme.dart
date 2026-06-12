import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';
import 'app_spacing.dart';

/// Tema principal de la aplicación Quick Message D2D
/// Basado en diseño Figma: Ii1oCgvcoDwRIYw28WYiD4
///
/// Función que devuelve el tema claro de la aplicación
ThemeData appTheme() {
  return ThemeData(
    // ========== CONFIGURACIÓN GENERAL ==========
    useMaterial3: true,
    fontFamily: AppTextStyles.primaryFont,
    fontFamilyFallback: [AppTextStyles.secondaryFont],

    // ========== COLOR SCHEME ==========
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primaryGreen,
      primary: AppColors.primaryGreen,
      secondary: AppColors.secondaryYellow,
      tertiary: AppColors.accentBlue,
      error: AppColors.errorRed,
      surface: AppColors.backgroundWhite,
      onPrimary: Colors.white,
      onSecondary: AppColors.textPrimary,
      onSurface: AppColors.textPrimary,
      onError: Colors.white,
      surfaceContainerHighest: AppColors.backgroundGray,
    ),

    // ========== SCAFFOLD ==========
    scaffoldBackgroundColor: AppColors.backgroundWhite,

    // ========== APP BAR ==========
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.backgroundWhite,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: AppColors.textPrimary, size: AppSpacing.iconMedium),
      titleTextStyle: AppTextStyles.appBarTitle,
      toolbarHeight: AppSpacing.appBarHeight,
    ),

    // ========== BOTTOM NAVIGATION BAR ==========
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColors.backgroundWhite,
      selectedItemColor: AppColors.primaryGreen,
      unselectedItemColor: AppColors.textSecondary,
      selectedLabelStyle: AppTextStyles.navLabelActive,
      unselectedLabelStyle: AppTextStyles.navLabel,
      type: BottomNavigationBarType.fixed,
      elevation: 8,
      showSelectedLabels: true,
      showUnselectedLabels: true,
    ),

    // ========== INPUT DECORATION ==========
    inputDecorationTheme: InputDecorationTheme(
      filled: false,
      hintStyle: AppTextStyles.inputHint,
      labelStyle: AppTextStyles.inputLabel,
      errorStyle: AppTextStyles.inputError,
      contentPadding: EdgeInsets.all(AppSpacing.md),
      border: OutlineInputBorder(
        borderRadius: AppSpacing.inputBorderRadius,
        borderSide: BorderSide(color: AppColors.borderGray, width: AppSpacing.borderWidthThin),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppSpacing.inputBorderRadius,
        borderSide: BorderSide(color: AppColors.borderGray, width: AppSpacing.borderWidthThin),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppSpacing.inputBorderRadius,
        borderSide: BorderSide(color: AppColors.primaryGreen, width: AppSpacing.borderWidthMedium),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: AppSpacing.inputBorderRadius,
        borderSide: BorderSide(color: AppColors.errorRed, width: AppSpacing.borderWidthThin),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: AppSpacing.inputBorderRadius,
        borderSide: BorderSide(color: AppColors.errorRed, width: AppSpacing.borderWidthMedium),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: AppSpacing.inputBorderRadius,
        borderSide: BorderSide(color: AppColors.borderGray, width: AppSpacing.borderWidthThin),
      ),
    ),

    // ========== ELEVATED BUTTON ==========
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.backgroundDisabled,
        disabledForegroundColor: AppColors.textDisabled,
        textStyle: AppTextStyles.buttonLarge,
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.md),
        minimumSize: Size(double.infinity, AppSpacing.buttonHeight),
        shape: RoundedRectangleBorder(borderRadius: AppSpacing.buttonBorderRadius),
        elevation: AppSpacing.elevationLow,
      ),
    ),

    // ========== TEXT BUTTON ==========
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryGreen,
        disabledForegroundColor: AppColors.textDisabled,
        textStyle: AppTextStyles.buttonMedium,
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
        shape: RoundedRectangleBorder(borderRadius: AppSpacing.buttonBorderRadius),
      ),
    ),

    // ========== OUTLINED BUTTON ==========
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryGreen,
        disabledForegroundColor: AppColors.textDisabled,
        textStyle: AppTextStyles.buttonMedium,
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.md),
        minimumSize: Size(double.infinity, AppSpacing.buttonHeight),
        side: BorderSide(color: AppColors.primaryGreen, width: AppSpacing.borderWidthMedium),
        shape: RoundedRectangleBorder(borderRadius: AppSpacing.buttonBorderRadius),
      ),
    ),

    // ========== CARD ==========
    cardTheme: CardThemeData(
      color: AppColors.backgroundWhite,
      elevation: AppSpacing.elevationLow,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.cardBorderRadius),
      margin: EdgeInsets.all(AppSpacing.sm),
    ),

    // ========== LIST TILE ==========
    listTileTheme: ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
      minVerticalPadding: AppSpacing.sm,
      iconColor: AppColors.textSecondary,
      textColor: AppColors.textPrimary,
      titleTextStyle: AppTextStyles.bodyLarge,
      subtitleTextStyle: AppTextStyles.bodySmall,
    ),

    // ========== DIVIDER ==========
    dividerTheme: DividerThemeData(
      color: AppColors.dividerGray,
      thickness: AppSpacing.dividerThickness,
      space: AppSpacing.lg,
      indent: AppSpacing.dividerIndent,
      endIndent: AppSpacing.dividerIndent,
    ),

    // ========== CHIP ==========
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.backgroundGray,
      selectedColor: AppColors.primaryGreen,
      disabledColor: AppColors.backgroundDisabled,
      labelStyle: AppTextStyles.bodySmall,
      secondaryLabelStyle: AppTextStyles.bodySmall.copyWith(color: Colors.white),
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.smallBorderRadius),
    ),

    // ========== DIALOG ==========
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.backgroundWhite,
      elevation: AppSpacing.elevationHigh,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.largeBorderRadius),
      titleTextStyle: AppTextStyles.heading3,
      contentTextStyle: AppTextStyles.bodyMedium,
    ),

    // ========== BOTTOM SHEET ==========
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.backgroundWhite,
      elevation: AppSpacing.elevationVeryHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.modalRadius))),
      clipBehavior: Clip.antiAlias,
    ),

    // ========== SNACKBAR ==========
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.textPrimary,
      contentTextStyle: AppTextStyles.bodyMedium.copyWith(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.smallBorderRadius),
    ),

    // ========== PROGRESS INDICATOR ==========
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primaryGreen,
      linearTrackColor: AppColors.backgroundGray,
      circularTrackColor: AppColors.backgroundGray,
    ),

    // ========== SWITCH ==========
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return AppColors.primaryGreen;
        }
        return AppColors.borderGray;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return AppColors.primaryGreen.withValues(alpha: 0.5);
        }
        return AppColors.backgroundGray;
      }),
    ),

    // ========== CHECKBOX ==========
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return AppColors.primaryGreen;
        }
        return Colors.transparent;
      }),
      checkColor: WidgetStateProperty.all(Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusSmall / 2)),
    ),

    // ========== RADIO ==========
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return AppColors.primaryGreen;
        }
        return AppColors.borderGray;
      }),
    ),

    // ========== FLOATING ACTION BUTTON ==========
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.primaryGreen,
      foregroundColor: Colors.white,
      elevation: AppSpacing.elevationMedium,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusLarge)),
    ),

    // ========== TAB BAR ==========
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.primaryGreen,
      unselectedLabelColor: AppColors.textSecondary,
      labelStyle: AppTextStyles.buttonSmall,
      unselectedLabelStyle: AppTextStyles.bodyMedium,
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: AppColors.primaryGreen, width: AppSpacing.borderWidthMedium),
      ),
    ),
  );
}

// ========== HELPERS ==========

/// Funciones de utilidad para el tema
class AppTheme {
  /// Obtener color de prioridad
  static Color getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
      case 'alta':
        return AppColors.priorityHigh;
      case 'medium':
      case 'media':
        return AppColors.priorityMedium;
      case 'low':
      case 'baja':
        return AppColors.priorityLow;
      default:
        return AppColors.textSecondary;
    }
  }

  /// Obtener color de estado
  static Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
      case 'pagado':
      case 'delivered':
      case 'entregado':
        return AppColors.successGreen;
      case 'processing':
      case 'procesando':
      case 'in_progress':
      case 'en progreso':
        return AppColors.warningYellow;
      case 'pending':
      case 'pendiente':
      case 'failed':
      case 'fallido':
        return AppColors.errorRed;
      default:
        return AppColors.textSecondary;
    }
  }
}
