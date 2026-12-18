import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Resultado de pedir un plan de ruta al servidor.
class RoutePlanResult {
  final String routeId;
  final bool reused; // true: se devolvió el plan vigente sin recalcular
  final int stops;
  final int outsidePlan; // entregas que quedan para el siguiente plan

  const RoutePlanResult({required this.routeId, required this.reused, required this.stops, required this.outsidePlan});
}

class RoutePlanningException implements Exception {
  final String message;
  RoutePlanningException(this.message);

  @override
  String toString() => message;
}

/// Planeación de rutas en el servidor (Cloud Function `planificarRuta`).
///
/// El servidor elige las paradas de la jornada, calcula el orden y el trazo y
/// guarda el plan en `driver_routes`. Si ya existe un plan vigente para las
/// mismas entregas, lo devuelve sin recalcular ni escribir.
class RoutePlanningService {
  late final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<RoutePlanResult> planRoute({required double latitude, required double longitude, bool force = false}) async {
    try {
      final result = await _functions
          .httpsCallable('planificarRuta', options: HttpsCallableOptions(timeout: const Duration(seconds: 60)))
          .call({'lat': latitude, 'lng': longitude, 'forzar': force});
      final data = Map<String, dynamic>.from(result.data as Map);
      return RoutePlanResult(
        routeId: data['routeId'] as String,
        reused: data['reutilizado'] == true,
        stops: (data['paradas'] as num?)?.toInt() ?? 0,
        outsidePlan: (data['fueraDelPlan'] as num?)?.toInt() ?? 0,
      );
    } on FirebaseFunctionsException catch (e) {
      debugPrint('🔴 planificarRuta: ${e.code} - ${e.message} - ${e.details}');
      final reason = e.details is Map ? (e.details as Map)['reason'] : null;
      if (reason is String && (e.message ?? '').isNotEmpty) {
        throw RoutePlanningException(e.message!);
      }
      throw RoutePlanningException(switch (e.code) {
        'unavailable' || 'deadline-exceeded' => 'Sin conexión con el servidor. Verifica tu internet e intenta de nuevo.',
        _ => 'No se pudo planear la ruta en este momento. Intenta de nuevo en unos minutos.',
      });
    } catch (e) {
      debugPrint('🔴 planificarRuta: $e');
      throw RoutePlanningException('Sin conexión con el servidor. Verifica tu internet e intenta de nuevo.');
    }
  }
}
