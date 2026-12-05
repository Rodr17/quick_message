import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_message/models/firestore_parsing.dart';

void main() {
  group('fsDate', () {
    final fecha = DateTime.utc(2026, 12, 5, 10, 30);

    test('acepta Timestamp, DateTime, texto ISO y milisegundos', () {
      expect(fsDate(Timestamp.fromDate(fecha))!.toUtc(), fecha);
      expect(fsDate(fecha), fecha);
      expect(fsDate('2026-12-05T10:30:00Z')!.toUtc(), fecha);
      expect(fsDate(fecha.millisecondsSinceEpoch)!.toUtc(), fecha);
    });

    test('devuelve null con valores inválidos en lugar de lanzar', () {
      expect(fsDate(null), isNull);
      expect(fsDate('no es fecha'), isNull);
      expect(fsDate(true), isNull);
    });
  });

  test('fsDouble tolera enteros, texto y nulos', () {
    expect(fsDouble(10), 10.0);
    expect(fsDouble('25.78'), 25.78);
    expect(fsDouble(null), 0);
    expect(fsDouble('x', 5), 5);
    expect(fsDoubleOrNull(null), isNull);
  });

  test('fsIntOrNull redondea números y lee texto', () {
    expect(fsIntOrNull(3), 3);
    expect(fsIntOrNull(2.6), 3);
    expect(fsIntOrNull('7'), 7);
    expect(fsIntOrNull(null), isNull);
  });

  test('fsString y fsMap no lanzan con tipos inesperados', () {
    expect(fsString(42), '42');
    expect(fsString(null, 'n/a'), 'n/a');
    expect(fsStringOrNull(null), isNull);
    expect(fsMap({'a': 1}), {'a': 1});
    expect(fsMap('texto'), isNull);
  });
}
