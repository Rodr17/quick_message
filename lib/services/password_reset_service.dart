import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

class PasswordResetService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  /// Envía código de verificación usando Cloud Function callable
  Future<void> sendVerificationCode(String email) async {
    final String emailKey = email.toLowerCase();

    try {
      // Llamar directamente a la Cloud Function
      final result = await _functions.httpsCallable('sendPasswordResetCode').call({'email': emailKey});

      if (result.data['success'] != true) {
        throw Exception('Error al enviar código');
      }
    } on FirebaseFunctionsException catch (e) {
      // Errores específicos de Cloud Functions
      if (e.code == 'not-found') {
        throw Exception('Este correo no está registrado');
      } else if (e.code == 'invalid-argument') {
        throw Exception('Formato de email inválido');
      } else {
        throw Exception('Error al enviar código: ${e.message}');
      }
    } catch (e) {
      // Otros errores
      throw Exception('Error de conexión. Intenta nuevamente.');
    }
  }

  /// Reenvía código de verificación
  Future<void> resendVerificationCode(String email) async {
    await sendVerificationCode(email);
  }

  /// Verifica el código ingresado por el usuario
  Future<bool> verifyCode(String email, String code) async {
    final String emailKey = email.toLowerCase();

    try {
      final docSnapshot = await _firestore.collection('password_reset_codes').doc(emailKey).get();

      if (!docSnapshot.exists) {
        throw Exception('Código expirado o inválido');
      }

      final data = docSnapshot.data()!;
      final storedCode = data['code'] as String;
      final expiresAt = (data['expiresAt'] as Timestamp).toDate();

      if (DateTime.now().isAfter(expiresAt)) {
        throw Exception('El código ha expirado');
      }

      if (storedCode != code) {
        throw Exception('Código incorrecto. Verifica e intenta nuevamente.');
      }

      // Marcar como verificado
      await _firestore.collection('password_reset_codes').doc(emailKey).update({'verified': true});

      return true;
    } catch (e) {
      rethrow;
    }
  }

  /// Cambia la contraseña (crea solicitud de cambio)
  Future<void> changePassword(String email, String newPassword) async {
    final String emailKey = email.toLowerCase();

    // Verificar que existe un código verificado
    final codeDoc = await _firestore.collection('password_reset_codes').doc(emailKey).get();

    if (!codeDoc.exists || codeDoc.data()?['verified'] != true) {
      throw Exception('Debes verificar el código primero');
    }

    // Crear solicitud de cambio de contraseña
    await _firestore.collection('password_change_requests').add({
      'email': emailKey,
      'newPassword': newPassword,
      'requestedAt': FieldValue.serverTimestamp(),
    });

    // Esperar un momento para que se procese
    await Future.delayed(const Duration(seconds: 2));
  }
}
