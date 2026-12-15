import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';

import '../data/delivery_repository.dart';
import '../services/analytics_service.dart';
import '../services/bank_card_service.dart';
import '../services/route_planning_service.dart';

/// Qué estaba haciendo el conductor cuando falló algo. Define el inicio del
/// mensaje ("No se pudo guardar la visita.") y la etiqueta del reporte.
enum AppAction {
  registrarVisita('No se pudo guardar la visita.'),
  subirFoto('No se pudo subir la foto.'),
  conectarRecorrido('No se pudo iniciar el recorrido.'),
  planearRuta('No se pudo planear la ruta.'),
  cargarEntregas('No se pudieron cargar tus entregas.'),
  ubicacion('No se pudo obtener tu ubicación.'),
  registrarLlegada('No se pudo registrar la llegada.'),
  registrarSalida('No se pudo registrar la salida.'),
  abrirMapa('No se pudo abrir el mapa.'),
  actualizarPerfil('No se pudo actualizar tu perfil.'),
  camara('No se pudo usar la cámara.');

  const AppAction(this.title);
  final String title;
}

/// Convierte cualquier error en un mensaje en español para el conductor y lo
/// reporta a Crashlytics (no fatal), para enterarnos antes que el cliente.
///
/// Nunca muestra el texto técnico (`[cloud_firestore/permission-denied] …`).
/// Los errores que ya traen un mensaje para el usuario (planeación, tarjeta,
/// entrega tomada) se respetan tal cual.
abstract final class UserFacingError {
  /// Mensaje para mostrar y reporte del error. Úsese en cada `catch` que
  /// termine en un aviso al conductor.
  static String report(Object error, StackTrace? stack, AppAction action) {
    AnalyticsService.instance.logAppError(action: action.name, code: codeOf(error), error: error, stack: stack);
    return message(error, action);
  }

  /// Solo el mensaje (sin reportar). Útil en pruebas.
  static String message(Object error, AppAction action) {
    final own = _ownMessage(error);
    if (own != null) return own;
    return '${action.title} ${_cause(error, action)}';
  }

  /// Código corto del error para Analytics (`firestore/permission-denied`,
  /// `sin_conexion`, el tipo…).
  static String codeOf(Object error) => switch (error) {
    FirebaseException(:final plugin, :final code) => '$plugin/$code',
    SocketException() || TimeoutException() => 'sin_conexion',
    _ => error.runtimeType.toString(),
  };

  static String? _ownMessage(Object error) => switch (error) {
    RoutePlanningException(:final message) => message,
    BankCardException(:final message) => message,
    DeliveryUnavailableException(:final message) => message,
    _ => null,
  };

  static const _sinConexion = 'Revisa tu conexión a internet e intenta de nuevo.';
  static const _soporte = 'Si se repite, avisa a soporte.';

  static String _cause(Object error, AppAction action) {
    if (error is SocketException || error is TimeoutException) return _sinConexion;
    if (error is FirebaseException) {
      switch (error.code) {
        case 'unavailable':
        case 'deadline-exceeded':
        case 'network-request-failed':
        case 'retry-limit-exceeded':
        case 'canceled':
          return _sinConexion;
        case 'unauthenticated':
          return 'Tu sesión expiró: vuelve a iniciar sesión.';
        case 'not-found':
        case 'object-not-found':
          return 'La información ya no existe. Actualiza la lista e intenta de nuevo.';
        case 'permission-denied':
        case 'unauthorized':
          return switch (action) {
            AppAction.registrarVisita =>
              'La entrega cambió de estado o ya no está asignada a ti. Tus datos siguen en pantalla: '
                  'actualiza la lista e intenta de nuevo. $_soporte',
            _ => 'No tienes permiso para esta acción. $_soporte',
          };
        case 'resource-exhausted':
        case 'quota-exceeded':
          return 'El servicio está saturado. Intenta de nuevo en unos minutos.';
      }
      return 'Intenta de nuevo. $_soporte';
    }
    // Excepciones de servicios propios con texto en español (ubicación, etc.).
    final text = error.toString().replaceFirst('Exception: ', '').trim();
    if (error is Exception && text.isNotEmpty && !text.contains('[') && text.length <= 120) return text;
    return 'Intenta de nuevo. $_soporte';
  }
}
