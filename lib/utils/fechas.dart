/// Fechas en español de México para la UI, sin depender de que `intl`
/// tenga cargados los datos de la configuración regional.
library;

const _mesesCortos = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

const _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// `16 dic 2026`
String fechaCorta(DateTime fecha) => '${fecha.day} ${_mesesCortos[fecha.month - 1]} ${fecha.year}';

/// `16 de diciembre de 2026`
String fechaLarga(DateTime fecha) => '${fecha.day} de ${_meses[fecha.month - 1]} de ${fecha.year}';

/// `16 dic 2026 · 10:12 p. m.`
String fechaHora(DateTime fecha) => '${fechaCorta(fecha)} · ${hora(fecha)}';

/// `10:12 p. m.` (formato de 12 horas usado en México).
String hora(DateTime fecha) {
  final h = fecha.hour % 12 == 0 ? 12 : fecha.hour % 12;
  final periodo = fecha.hour < 12 ? 'a. m.' : 'p. m.';
  return '$h:${fecha.minute.toString().padLeft(2, '0')} $periodo';
}
