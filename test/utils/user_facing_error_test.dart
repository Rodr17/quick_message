import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_message/data/delivery_repository.dart';
import 'package:quick_message/services/route_planning_service.dart';
import 'package:quick_message/utils/user_facing_error.dart';

FirebaseException fb(String plugin, String code) =>
    FirebaseException(plugin: plugin, code: code, message: 'Missing or insufficient permissions.');

void main() {
  group('UserFacingError.message', () {
    test('permiso denegado al registrar la visita: en español, sin texto técnico y con qué hacer', () {
      final m = UserFacingError.message(fb('cloud_firestore', 'permission-denied'), AppAction.registrarVisita);
      expect(m, startsWith('No se pudo guardar la visita.'));
      expect(m, contains('Tus datos siguen en pantalla'));
      expect(m, isNot(contains('PERMISSION_DENIED')));
      expect(m, isNot(contains('[')));
    });

    test('sin conexión (Firestore, Storage, socket, tiempo agotado)', () {
      for (final e in <Object>[
        fb('cloud_firestore', 'unavailable'),
        fb('firebase_storage', 'retry-limit-exceeded'),
        const SocketException('x'),
        TimeoutException('x'),
      ]) {
        expect(UserFacingError.message(e, AppAction.subirFoto), contains('conexión a internet'), reason: '$e');
      }
    });

    test('sesión expirada', () {
      expect(
        UserFacingError.message(fb('cloud_firestore', 'unauthenticated'), AppAction.cargarEntregas),
        'No se pudieron cargar tus entregas. Tu sesión expiró: vuelve a iniciar sesión.',
      );
    });

    test('respeta los mensajes propios ya escritos para el conductor', () {
      expect(
        UserFacingError.message(RoutePlanningException('Activa el GPS.'), AppAction.planearRuta),
        'Activa el GPS.',
      );
      expect(
        UserFacingError.message(const DeliveryUnavailableException(), AppAction.registrarVisita),
        contains('otro conductor'),
      );
    });

    test('excepción propia con texto en español se conserva; un error técnico no se muestra', () {
      expect(
        UserFacingError.message(Exception('Permiso de ubicación denegado.'), AppAction.ubicacion),
        'No se pudo obtener tu ubicación. Permiso de ubicación denegado.',
      );
      final m = UserFacingError.message(StateError('Bad state: [algo] interno'), AppAction.abrirMapa);
      expect(m, 'No se pudo abrir el mapa. Intenta de nuevo. Si se repite, avisa a soporte.');
    });

    test('código corto para Analytics', () {
      expect(UserFacingError.codeOf(fb('cloud_firestore', 'permission-denied')), 'cloud_firestore/permission-denied');
      expect(UserFacingError.codeOf(const SocketException('x')), 'sin_conexion');
    });
  });
}
