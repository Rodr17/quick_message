import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

class BankCardException implements Exception {
  final String message;
  BankCardException(this.message);

  @override
  String toString() => message;
}

/// Guarda la tarjeta bancaria a través de la Cloud Function `guardarTarjeta`,
/// que cifra el número en el servidor. La app nunca escribe el número en
/// Firestore.
class BankCardService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  /// [cardNumber] es opcional al editar: si es null o vacío se conserva el
  /// número cifrado actual. Devuelve los últimos 4 dígitos guardados.
  Future<String?> save({
    required String holderName,
    required String bankName,
    String? cardNumber,
    String? signatureUrl,
  }) async {
    try {
      final result = await _functions.httpsCallable('guardarTarjeta').call({
        'holderName': holderName,
        'bankName': bankName,
        if (cardNumber != null && cardNumber.trim().isNotEmpty) 'cardNumber': cardNumber,
        'signatureUrl': ?signatureUrl,
      });
      return (result.data as Map?)?['last4'] as String?;
    } on FirebaseFunctionsException catch (e) {
      debugPrint('🔴 guardarTarjeta: ${e.code} - ${e.message}');
      final reason = e.details is Map ? (e.details as Map)['reason'] : null;
      throw BankCardException(
        reason is String && (e.message ?? '').isNotEmpty
            ? e.message!
            : 'No se pudo guardar la tarjeta. Verifica tu conexión e intenta de nuevo.',
      );
    } catch (e) {
      debugPrint('🔴 guardarTarjeta: $e');
      throw BankCardException('No se pudo guardar la tarjeta. Verifica tu conexión e intenta de nuevo.');
    }
  }
}
