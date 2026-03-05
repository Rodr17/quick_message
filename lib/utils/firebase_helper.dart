import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Helper para asegurar que Firebase esté inicializado antes de usarlo
class FirebaseHelper {
  static bool _isInitialized = false;
  static bool _isInitializing = false;

  /// Verifica si Firebase está inicializado
  static bool get isInitialized => _isInitialized;

  /// Asegura que Firebase esté inicializado antes de continuar
  static Future<void> ensureInitialized() async {
    // Si ya está inicializado, retornar inmediatamente
    if (_isInitialized) return;

    // Si ya se está inicializando, esperar
    if (_isInitializing) {
      await _waitForInitialization();
      return;
    }

    // Inicializar Firebase
    _isInitializing = true;
    try {
      await Firebase.initializeApp();
      _isInitialized = true;
      debugPrint('✅ Firebase inicializado correctamente');
    } catch (e) {
      debugPrint('❌ Error al inicializar Firebase: $e');
      // Si ya estaba inicializado pero dio error, marcar como inicializado de todos modos
      if (e.toString().contains('already been initialized')) {
        _isInitialized = true;
      }
    } finally {
      _isInitializing = false;
    }
  }

  /// Espera a que termine la inicialización en curso
  static Future<void> _waitForInitialization() async {
    int attempts = 0;
    const maxAttempts = 50; // 5 segundos máximo
    while (_isInitializing && attempts < maxAttempts) {
      await Future.delayed(const Duration(milliseconds: 100));
      attempts++;
    }
  }

  /// Ejecuta una operación solo si Firebase está inicializado
  static Future<T?> runIfInitialized<T>(Future<T> Function() operation) async {
    if (!_isInitialized) {
      debugPrint('⚠️ Firebase no está inicializado, esperando...');
      await ensureInitialized();
    }

    try {
      return await operation();
    } catch (e) {
      debugPrint('❌ Error en operación Firebase: $e');
      return null;
    }
  }
}
