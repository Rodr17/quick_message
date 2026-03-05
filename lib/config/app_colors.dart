import 'package:flutter/material.dart';

/// Colores extraídos del diseño Figma
/// Archivo: Ii1oCgvcoDwRIYw28WYiD4
/// Frame: "Paleta de colores" (46:9)
class AppColors {
  // ========== COLORES PRINCIPALES ==========

  /// 0xFF41A448: Verde principal - Usado en botones, headers, elementos activos
  static const Color primaryGreen = Color(0xFF41A448);

  /// 0xFFE3E53C: Amarillo secundario - Usado en gradientes y acentos
  static const Color secondaryYellow = Color(0xFFE3E53C);

  /// 0xFF1CBCEE: Azul acento - Usado en links y elementos destacados
  static const Color accentBlue = Color(0xFF1CBCEE);

  // ========== ESTADOS ==========

  /// 0xFFFF7F7F: Rojo - Estados de error y prioridad alta
  static const Color errorRed = Color(0xFFFF7F7F);

  /// 0xFFFBBF24: Amarillo warning - Estados de advertencia y prioridad media
  static const Color warningYellow = Color(0xFFFBBF24);

  /// 0xFF10B981: Verde success - Estados de éxito y prioridad baja
  static const Color successGreen = Color(0xFF10B981);

  // ========== TEXTO ==========

  /// 0xFF000000: Negro - Texto principal
  static const Color textPrimary = Color(0xFF000000);

  /// 0xFF525252: Gris oscuro - Texto secundario
  static const Color textSecondary = Color(0xFF525252);

  /// 0xFFA3A3A3: Gris medio - Texto hint/placeholder
  static const Color textHint = Color(0xFFA3A3A3);

  /// 0xFFD4D4D4: Gris claro - Texto disabled
  static const Color textDisabled = Color(0xFFD4D4D4);

  // ========== BORDES Y DIVISORES ==========

  /// 0xFFD4D4D4: Gris borde - Bordes de inputs y cards
  static const Color borderGray = Color(0xFFD4D4D4);

  /// 0xFFE5E5E5: Gris divisor - Líneas divisorias
  static const Color dividerGray = Color(0xFFE5E5E5);

  // ========== BACKGROUNDS ==========

  /// 0xFFFFFFFF: Blanco - Fondo principal
  static const Color backgroundWhite = Color(0xFFFFFFFF);

  /// 0xFFF5F5F5: Gris muy claro - Fondo secundario
  static const Color backgroundGray = Color(0xFFF5F5F5);

  /// 0xFFE5E5E5: Gris medio - Fondo disabled
  static const Color backgroundDisabled = Color(0xFFE5E5E5);

  // ========== PRIORIDADES (MAPA) ==========

  /// Rojo - Prioridad alta en mapa
  static const Color priorityHigh = errorRed;

  /// Amarillo - Prioridad media en mapa
  static const Color priorityMedium = warningYellow;

  /// Verde - Prioridad baja en mapa
  static const Color priorityLow = successGreen;

  // ========== GRADIENTES ==========

  /// Gradiente principal (verde → amarillo)
  /// Usado en botones primarios
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primaryGreen, secondaryYellow],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  /// Gradiente secundario (azul → verde)
  /// Usado en elementos destacados
  static const LinearGradient secondaryGradient = LinearGradient(
    colors: [accentBlue, primaryGreen],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ========== SOMBRAS ==========

  /// Sombra ligera para cards
  static List<BoxShadow> get lightShadow => [
    BoxShadow(color: textPrimary.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2)),
  ];

  /// Sombra media para elementos elevados
  static List<BoxShadow> get mediumShadow => [
    BoxShadow(color: textPrimary.withValues(alpha: 0.12), blurRadius: 16, offset: const Offset(0, 4)),
  ];

  /// Sombra fuerte para modals
  static List<BoxShadow> get strongShadow => [
    BoxShadow(color: textPrimary.withValues(alpha: 0.16), blurRadius: 24, offset: const Offset(0, 8)),
  ];
}
