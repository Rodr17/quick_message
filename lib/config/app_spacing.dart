import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Espaciados, medidas y constantes según diseño Figma
class AppSpacing {
  // ========== PADDING DE PÁGINA ==========

  /// Padding horizontal estándar de páginas
  static final double pagePaddingHorizontal = 20.0.w;

  /// Padding vertical estándar de páginas
  static final double pagePaddingVertical = 20.0.h;

  /// Padding completo de página (EdgeInsets)
  static EdgeInsets get pagePadding => EdgeInsets.symmetric(
    horizontal: pagePaddingHorizontal,
    vertical: pagePaddingVertical,
  );

  /// Padding horizontal solo
  static final EdgeInsets pagePaddingH = EdgeInsets.symmetric(horizontal: pagePaddingHorizontal);

  /// Padding vertical solo
  static final EdgeInsets pagePaddingV = EdgeInsets.symmetric(vertical: pagePaddingVertical);

  // ========== SPACING ENTRE ELEMENTOS ==========

  /// Extra Small - 4px
  /// Uso: Spacing mínimo, padding interno de badges
  static final double xs = 4.0.h;

  /// Small - 8px
  /// Uso: Spacing entre elementos relacionados
  static final double sm = 8.0.h;

  /// Medium - 12px
  /// Uso: Spacing estándar entre elementos
  static final double md = 12.0.h;

  /// Large - 16px
  /// Uso: Spacing entre secciones pequeñas
  static final double lg = 16.0.h;

  /// Extra Large - 20px
  /// Uso: Spacing entre secciones
  static final double xl = 20.0.h;

  /// Double Extra Large - 24px
  /// Uso: Spacing entre secciones grandes
  static final double xxl = 24.0.h;

  /// Triple Extra Large - 32px
  /// Uso: Spacing entre bloques principales
  static final double xxxl = 32.0.h;

  /// Huge - 48px
  /// Uso: Spacing muy grande, separaciones mayores
  static final double huge = 48.0.h;

  // ========== MEDIDAS DE COMPONENTES ==========

  /// Altura de botones principales
  static final double buttonHeight = 47.0.h;

  /// Altura de botones pequeños
  static final double buttonHeightSmall = 36.0.h;

  /// Altura de botones grandes
  static final double buttonHeightLarge = 56.0.h;

  /// Altura de inputs (con label incluido)
  static final double inputHeight = 66.0.h;

  /// Altura de inputs sin label
  static final double inputHeightOnly = 50.0.h;

  /// Altura de Bottom Navigation
  static final double bottomNavHeight = 70.0.h;

  /// Altura de AppBar
  static final double appBarHeight = 56.0.h;

  /// Altura de Tab Bar
  static final double tabBarHeight = 48.0.h;

  /// Altura de List Tile estándar
  static final double listTileHeight = 72.0.h;

  /// Altura de Avatar pequeño
  static final double avatarSmall = 32.0.h;

  /// Altura de Avatar mediano
  static final double avatarMedium = 48.0.h;

  /// Altura de Avatar grande
  static final double avatarLarge = 80.0.h;

  /// Tamaño de iconos pequeños
  static final double iconSmall = 16.0.sp;

  /// Tamaño de iconos medianos
  static final double iconMedium = 24.0.sp;

  /// Tamaño de iconos grandes
  static final double iconLarge = 32.0.sp;

  /// Tamaño de iconos extra grandes
  static final double iconXLarge = 48.0.sp;

  // ========== BORDER RADIUS ==========

  /// Radio de botones
  static final double buttonRadius = 10.0.r;

  /// Radio de inputs
  static final double inputRadius = 10.0.r;

  /// Radio de cards
  static final double cardRadius = 12.0.r;

  /// Radio de modals y bottom sheets
  static final double modalRadius = 20.0.r;

  /// Radio de avatares (circular completo)
  static final double avatarRadius = 999.0.r;

  /// Radio pequeño
  static final double radiusSmall = 6.0.r;

  /// Radio grande
  static final double radiusLarge = 16.0.r;

  // BorderRadius objects
  static final BorderRadius buttonBorderRadius = BorderRadius.all(Radius.circular(buttonRadius));

  static final BorderRadius inputBorderRadius = BorderRadius.all(Radius.circular(inputRadius));

  static final BorderRadius cardBorderRadius = BorderRadius.all(Radius.circular(cardRadius));

  static final BorderRadius modalBorderRadius = BorderRadius.all(Radius.circular(modalRadius));

  static final BorderRadius smallBorderRadius = BorderRadius.all(Radius.circular(radiusSmall));

  static final BorderRadius largeBorderRadius = BorderRadius.all(Radius.circular(radiusLarge));

  // ========== BORDER WIDTH ==========

  /// Ancho de borde fino
  static final double borderWidthThin = 1.0.w;

  /// Ancho de borde medio
  static final double borderWidthMedium = 2.0.w;

  /// Ancho de borde grueso
  static final double borderWidthThick = 3.0.w;

  // ========== ELEVATION ==========

  /// Elevación baja
  static final double elevationLow = 2.0.sp;

  /// Elevación media
  static final double elevationMedium = 4.0.sp;

  /// Elevación alta
  static final double elevationHigh = 8.0.sp;

  /// Elevación muy alta
  static final double elevationVeryHigh = 16.0.sp;

  // ========== OPACITY ==========

  /// Opacidad para elementos disabled
  static final double opacityDisabled = 0.38.sp;

  /// Opacidad para overlays
  static final double opacityOverlay = 0.54.sp;

  /// Opacidad para backgrounds semitransparentes
  static final double opacityBackground = 0.08.sp;

  // ========== DIVIDER ==========

  /// Grosor de divider
  static final double dividerThickness = 1.0.sp;

  /// Indent de divider
  static final double dividerIndent = 16.0.sp;

  // ========== PROGRESS INDICATORS ==========

  /// Ancho de progress bar
  static final double progressBarHeight = 4.0.h;

  /// Tamaño de circular progress indicator
  static final double circularProgressSize = 24.0.sp;

  /// Tamaño de circular progress indicator grande
  static final double circularProgressSizeLarge = 48.0.sp;

  // ========== HELPERS ==========

  /// Crear EdgeInsets simétrico
  static EdgeInsets symmetric({double? h, double? v}) {
    return EdgeInsets.symmetric(horizontal: h ?? 0, vertical: v ?? 0);
  }

  /// Crear EdgeInsets con valores específicos
  static EdgeInsets only({double? top, double? bottom, double? left, double? right}) {
    return EdgeInsets.only(top: top ?? 0, bottom: bottom ?? 0, left: left ?? 0, right: right ?? 0);
  }

  /// Crear EdgeInsets uniforme
  static EdgeInsets all(double value) {
    return EdgeInsets.all(value);
  }

  /// SizedBox vertical con altura
  static Widget verticalSpace(double height) {
    return SizedBox(height: height);
  }

  /// SizedBox horizontal con ancho
  static Widget horizontalSpace(double width) {
    return SizedBox(width: width);
  }
}
