import 'package:cloud_firestore/cloud_firestore.dart';

/// Conversión tolerante de valores de Firestore.
///
/// Los documentos los escriben la app, el panel (PHP) y las Cloud Functions;
/// un campo faltante o con otro tipo no debe tumbar la pantalla. Estas funciones
/// nunca lanzan: devuelven null o el valor por defecto.

/// Mapa de datos del documento, vacío si no existe.
Map<String, dynamic> fsData(DocumentSnapshot doc) {
  final data = doc.data();
  return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
}

/// Fecha desde Timestamp, DateTime, texto ISO 8601 o milisegundos.
DateTime? fsDate(Object? value) => switch (value) {
  Timestamp t => t.toDate(),
  DateTime d => d,
  String s => DateTime.tryParse(s)?.toLocal(),
  int ms => DateTime.fromMillisecondsSinceEpoch(ms),
  _ => null,
};

double? fsDoubleOrNull(Object? value) => switch (value) {
  num n => n.toDouble(),
  String s => double.tryParse(s),
  _ => null,
};

double fsDouble(Object? value, [double fallback = 0]) => fsDoubleOrNull(value) ?? fallback;

int? fsIntOrNull(Object? value) => switch (value) {
  int i => i,
  num n => n.round(),
  String s => int.tryParse(s),
  _ => null,
};

String fsString(Object? value, [String fallback = '']) => switch (value) {
  String s => s,
  null => fallback,
  _ => value.toString(),
};

String? fsStringOrNull(Object? value) => value == null ? null : fsString(value);

/// Mapa anidado (p. ej. `completion`), o null si no es un mapa.
Map<String, dynamic>? fsMap(Object? value) => value is Map ? Map<String, dynamic>.from(value) : null;
