import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Encabezados que Google Maps Web Services exige cuando la API key está
/// restringida a apps Android (paquete + SHA-1 del certificado de firma).
///
/// Ver: https://developers.google.com/maps/api-security-best-practices
class AndroidSignature {
  AndroidSignature._();

  static const _channel = MethodChannel('quick_message/app_signature');
  static Map<String, String>? _headers;

  static Future<Map<String, String>> mapsHeaders() async {
    if (!Platform.isAndroid) return const {};
    if (_headers != null) return _headers!;

    try {
      final data = await _channel.invokeMapMethod<String, String?>('getSignature');
      final package = data?['package'];
      final sha1 = data?['sha1'];
      if (package != null && sha1 != null) {
        return _headers = {'X-Android-Package': package, 'X-Android-Cert': sha1};
      }
    } catch (e) {
      debugPrint('⚠️ No se pudo leer la firma del APK: $e');
    }
    return const {};
  }
}
