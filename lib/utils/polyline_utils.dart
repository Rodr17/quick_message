import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Utilidades para construir polylines con degradado en Google Maps Flutter.
///
/// Google Maps Flutter no soporta gradiente nativo en polylines, por lo que
/// se divide la ruta en N segmentos de 2 puntos cada uno, asignando a cada
/// segmento un color interpolado entre [startColor] y [endColor].
class PolylineUtils {
  /// Construye un [Set<Polyline>] con efecto degradado entre [startColor] y [endColor].
  ///
  /// Cada par consecutivo `[points[i], points[i+1]]` se convierte en una
  /// `Polyline` individual con `polylineId: PolylineId('seg_$i')`.
  ///
  /// Si [points] tiene menos de 2 elementos, retorna un set vacío.
  static Set<Polyline> buildGradientPolylines({
    required List<LatLng> points,
    Color startColor = const Color(0xFF41A448), // AppColors.primaryGreen
    Color endColor = const Color(0xFFE3E53C), // AppColors.secondaryYellow
    int width = 5,
  }) {
    if (points.length < 2) return {};

    final polylines = <Polyline>{};
    final segmentCount = points.length - 1;

    for (int i = 0; i < segmentCount; i++) {
      final t = segmentCount == 1 ? 0.0 : i / (segmentCount - 1);
      final color = Color.lerp(startColor, endColor, t)!;

      polylines.add(
        Polyline(
          polylineId: PolylineId('seg_$i'),
          points: [points[i], points[i + 1]],
          color: color,
          width: width,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          geodesic: true,
        ),
      );
    }

    return polylines;
  }
}
