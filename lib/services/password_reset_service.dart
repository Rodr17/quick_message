import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Recuperación de contraseña vía Cloud Functions (callables).
///
/// Toda la lógica vive en el servidor (`functions/index.js`): la app nunca
/// lee ni escribe `password_reset_codes`, y la contraseña nueva no se guarda
/// en Firestore.
class PasswordResetService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  /// Paso 1: envía el código de verificación al correo.
  Future<void> sendVerificationCode(String email) async {
    await _call('sendPasswordResetCode', {'email': _normalize(email)});
  }

  /// Reenvía el código (genera uno nuevo e invalida el anterior).
  Future<void> resendVerificationCode(String email) => sendVerificationCode(email);

  /// Paso 2: valida el código y devuelve el token para el paso 3.
  Future<String> verifyCode(String email, String code) async {
    final data = await _call('verifyPasswordResetCode', {'email': _normalize(email), 'code': code.trim()});
    final token = data['resetToken'];
    if (token is! String || token.isEmpty) {
      throw PasswordResetException('No se pudo verificar el código. Intenta nuevamente.');
    }
    return token;
  }

  /// Paso 3: cambia la contraseña. Solo regresa cuando el cambio ya se aplicó.
  Future<void> changePassword({required String email, required String resetToken, required String newPassword}) async {
    await _call('confirmPasswordReset', {
      'email': _normalize(email),
      'resetToken': resetToken,
      'newPassword': newPassword,
    });
  }

  String _normalize(String email) => email.trim().toLowerCase();

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> payload) async {
    try {
      final result = await _functions.httpsCallable(name).call(payload);
      final data = result.data;
      return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    } on FirebaseFunctionsException catch (e) {
      debugPrint('🔴 $name: ${e.code} - ${e.message} - ${e.details}');
      throw PasswordResetException(_messageFor(e));
    } catch (e) {
      debugPrint('🔴 $name: $e');
      throw PasswordResetException('Error de conexión. Verifica tu internet e intenta nuevamente.');
    }
  }

  /// Los errores de negocio traen `details.reason` desde el servidor. Si no lo
  /// traen, el error viene de la infraestructura (p. ej. función no
  /// desplegada → `not-found`) y NO debe confundirse con "correo no registrado".
  String _messageFor(FirebaseFunctionsException e) {
    final details = e.details;
    final reason = details is Map ? details['reason'] : null;

    if (reason is String && e.message != null && e.message!.isNotEmpty) {
      return e.message!;
    }

    switch (e.code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return 'Error de conexión. Verifica tu internet e intenta nuevamente.';
      default:
        return 'El servicio de recuperación no está disponible en este momento. Intenta más tarde.';
    }
  }
}

class PasswordResetException implements Exception {
  final String message;
  PasswordResetException(this.message);

  @override
  String toString() => message;
}
