import 'package:flutter_test/flutter_test.dart';
import 'package:quick_message/models/delivery.dart';
import 'package:quick_message/utils/fechas.dart';

void main() {
  final noche = DateTime(2026, 12, 16, 22, 12);

  test('fechas en español', () {
    expect(fechaCorta(noche), '16 dic 2026');
    expect(fechaLarga(noche), '16 de diciembre de 2026');
    expect(fechaHora(noche), '16 dic 2026 · 10:12 p. m.');
  });

  test('hora de 12 horas con medianoche y mediodía', () {
    expect(hora(DateTime(2026, 1, 1, 0, 5)), '12:05 a. m.');
    expect(hora(DateTime(2026, 1, 1, 12, 0)), '12:00 p. m.');
    expect(hora(DateTime(2026, 1, 1, 9, 41)), '9:41 a. m.');
  });

  test('cada estado de entrega tiene su etiqueta', () {
    expect(DeliveryStatus.enRuta.label, 'En progreso');
    expect(DeliveryStatus.pendiente.label, 'Pendiente');
    expect(DeliveryStatus.entregada.label, 'Entregado');
    expect(DeliveryStatus.disponible.label, 'Disponible');
  });
}
