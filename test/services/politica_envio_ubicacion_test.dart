import 'package:flutter_test/flutter_test.dart';
import 'package:quick_message/services/politica_envio_ubicacion.dart';

void main() {
  const politica = PoliticaEnvioUbicacion();
  final t0 = DateTime(2026, 12, 17, 9);
  DateTime mas(int segundos) => t0.add(Duration(seconds: segundos));

  bool enviar(int segundos, {double metros = 0, double velocidad = 0, bool bateriaBaja = false}) =>
      politica.debeEnviarPosicion(
        ahora: mas(segundos),
        ultimoEnvio: t0,
        metrosDesdeUltimoEnvio: metros,
        velocidad: velocidad,
        bateriaBaja: bateriaBaja,
      );

  test('la primera posición siempre se envía', () {
    expect(
      politica.debeEnviarPosicion(
        ahora: t0,
        ultimoEnvio: null,
        metrosDesdeUltimoEnvio: null,
        velocidad: 0,
        bateriaBaja: false,
      ),
      isTrue,
    );
  });

  group('en movimiento', () {
    test('cada 10 s', () {
      expect(enviar(9, velocidad: 5), isFalse);
      expect(enviar(10, velocidad: 5), isTrue);
    });

    test('o cada 25 m, lo que pase primero (mínimo 5 s entre envíos)', () {
      expect(enviar(6, metros: 24, velocidad: 5), isFalse);
      expect(enviar(6, metros: 25, velocidad: 5), isTrue);
      expect(enviar(4, metros: 80, velocidad: 15), isFalse, reason: 'mínimo 5 s aunque vaya rápido');
    });
  });

  group('detenido', () {
    test('no escribe en cada posición del GPS', () {
      expect(enviar(10), isFalse);
      expect(enviar(30, metros: 5), isFalse);
      expect(enviar(49, metros: 8, velocidad: 0.3), isFalse);
    });

    test('la señal de vida sale entre 50 y 60 s (el panel marca sin señal a los 120 s)', () {
      expect(politica.debeEnviarSenalDeVida(ahora: mas(49), ultimoEnvio: t0), isFalse);
      expect(politica.debeEnviarSenalDeVida(ahora: mas(50), ultimoEnvio: t0), isTrue);
      expect(enviar(50), isTrue);
      // El temporizador revisa cada 10 s: el hueco máximo es 50 + 10 = 60 s.
      expect(PoliticaEnvioUbicacion.revisionSenalDeVida, const Duration(seconds: 10));
      expect(PoliticaEnvioUbicacion.senalDeVida, const Duration(seconds: 60));
    });
  });

  group('batería baja', () {
    test('se detecta con ≤ 20 % y sin cargar', () {
      expect(politica.bateriaBaja(nivel: 20, cargando: false), isTrue);
      expect(politica.bateriaBaja(nivel: 21, cargando: false), isFalse);
      expect(politica.bateriaBaja(nivel: 10, cargando: true), isFalse);
      expect(politica.bateriaBaja(nivel: null, cargando: false), isFalse);
    });

    test('en movimiento baja a 20 s o 50 m', () {
      expect(enviar(10, velocidad: 5, bateriaBaja: true), isFalse);
      expect(enviar(20, velocidad: 5, bateriaBaja: true), isTrue);
      expect(enviar(8, metros: 30, velocidad: 5, bateriaBaja: true), isFalse);
      expect(enviar(8, metros: 50, velocidad: 5, bateriaBaja: true), isTrue);
    });

    test('la señal de vida NO se reduce: sigue saliendo a los 50–60 s', () {
      expect(enviar(50, bateriaBaja: true), isTrue);
    });
  });
}
