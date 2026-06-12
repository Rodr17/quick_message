import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';

/// Servicio centralizado de Firebase Analytics y Performance.
///
/// Analytics: registra eventos de negocio clave (login, entrega completada, etc.)
/// Performance: crea trazas para medir tiempos de operaciones críticas.
class AnalyticsService {
  // Singleton
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();

  late final FirebaseAnalytics _analytics;
  late final FirebasePerformance _performance;
  bool _initialized = false;

  // Observador para go_router / Navigator
  FirebaseAnalyticsObserver get observer => FirebaseAnalyticsObserver(analytics: _analytics);

  void init() {
    if (_initialized) return;
    try {
      _analytics = FirebaseAnalytics.instance;
      _performance = FirebasePerformance.instance;
      _initialized = true;
      debugPrint('📊 Analytics & Performance inicializados');
    } catch (e) {
      debugPrint('⚠️ Analytics/Performance no disponibles: $e');
    }
  }

  // ─── Helpers internos ───────────────────────────────────────────────────────

  Future<void> _logEvent(String name, [Map<String, Object>? parameters]) async {
    if (!_initialized) return;
    try {
      await _analytics.logEvent(name: name, parameters: parameters);
    } catch (e) {
      debugPrint('⚠️ Analytics logEvent error: $e');
    }
  }

  /// Crea y arranca una traza de Performance. Llama a [trace.stop()] cuando termines.
  Future<Trace?> startTrace(String name) async {
    if (!_initialized) return null;
    try {
      final trace = _performance.newTrace(name);
      await trace.start();
      return trace;
    } catch (e) {
      debugPrint('⚠️ Performance trace error: $e');
      return null;
    }
  }

  // ─── Identidad de usuario ────────────────────────────────────────────────────

  Future<void> setUserId(String? uid) async {
    if (!_initialized) return;
    try {
      await _analytics.setUserId(id: uid);
    } catch (_) {}
  }

  Future<void> setUserProperty(String name, String? value) async {
    if (!_initialized) return;
    try {
      await _analytics.setUserProperty(name: name, value: value);
    } catch (_) {}
  }

  // ─── Eventos de autenticación ────────────────────────────────────────────────

  Future<void> logLogin({required String method}) => _logEvent('login', {'method': method});

  Future<void> logLogout() => _logEvent('logout');

  Future<void> logSignUp({required String method}) => _logEvent('sign_up', {'method': method});

  Future<void> logPasswordReset() => _logEvent('password_reset_requested');

  // ─── Eventos de entregas ─────────────────────────────────────────────────────

  Future<void> logDeliveryAccepted({required String deliveryId, required String deliveryType}) =>
      _logEvent('delivery_accepted', {'delivery_id': deliveryId, 'delivery_type': deliveryType});

  Future<void> logDeliveryStarted({required String deliveryId, required String deliveryType}) =>
      _logEvent('delivery_started', {'delivery_id': deliveryId, 'delivery_type': deliveryType});

  Future<void> logDeliveryCompleted({
    required String deliveryId,
    required String deliveryType,
    required double amount,
    required bool hasPhoto,
    required bool hasSignature,
    required bool hasQr,
  }) => _logEvent('delivery_completed', {
    'delivery_id': deliveryId,
    'delivery_type': deliveryType,
    'amount': amount,
    'has_photo': hasPhoto ? 'true' : 'false',
    'has_signature': hasSignature ? 'true' : 'false',
    'has_qr': hasQr ? 'true' : 'false',
  });

  // ─── Eventos de pagos ────────────────────────────────────────────────────────

  Future<void> logPaymentViewed() => _logEvent('payment_history_viewed');

  // ─── Eventos de mapa / navegación ────────────────────────────────────────────

  Future<void> logRouteStarted({required String deliveryId}) => _logEvent('route_started', {'delivery_id': deliveryId});

  Future<void> logMapFilterApplied({required String filterType}) =>
      _logEvent('map_filter_applied', {'filter_type': filterType});
}
