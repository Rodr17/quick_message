import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_parsing.dart';

class AppUser {
  final String id;
  final String email;
  final String fullName;
  final String phoneNumber;
  final String gender;
  final DateTime dateOfBirth;
  final String? avatarUrl;
  final Map<String, String> documents; // URLs de documentos
  final BankCard? bankCard;
  final bool termsAccepted;
  final DateTime createdAt;

  AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phoneNumber,
    required this.gender,
    required this.dateOfBirth,
    this.avatarUrl,
    required this.documents,
    this.bankCard,
    required this.termsAccepted,
    required this.createdAt,
  });

  factory AppUser.fromFirestore(DocumentSnapshot doc) {
    final data = fsData(doc);
    return AppUser(
      id: doc.id,
      email: data['email'] ?? '',
      fullName: data['fullName'] ?? '',
      phoneNumber: data['phoneNumber'] ?? '',
      gender: data['gender'] ?? '',
      dateOfBirth: fsDate(data['dateOfBirth']) ?? DateTime(1900),
      avatarUrl: data['avatarUrl'],
      documents: (fsMap(data['documents']) ?? {}).map((k, v) => MapEntry(k, fsString(v))),
      bankCard: fsMap(data['bankCard']) != null ? BankCard.fromMap(fsMap(data['bankCard'])!) : null,
      termsAccepted: data['termsAccepted'] ?? false,
      createdAt: fsDate(data['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'email': email,
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'gender': gender,
      'dateOfBirth': Timestamp.fromDate(dateOfBirth),
      'avatarUrl': avatarUrl,
      'documents': documents,
      'bankCard': bankCard?.toMap(),
      'termsAccepted': termsAccepted,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

class BankCard {
  final String holderName;
  final String bankName;
  final String? signatureUrl;

  /// Últimos 4 dígitos (el número completo solo existe cifrado en el servidor).
  final String? last4;

  /// Número completo SOLO para enviarlo a `guardarTarjeta`; nunca se guarda en
  /// Firestore desde la app ni se lee de vuelta.
  final String? cardNumber;

  BankCard({
    required this.holderName,
    required this.bankName,
    this.signatureUrl,
    this.last4,
    this.cardNumber,
  });

  /// Número enmascarado para mostrar (p. ej. "•••• 1234").
  String get maskedNumber => last4 == null || last4!.isEmpty ? '' : '•••• $last4';

  factory BankCard.fromMap(Map<String, dynamic> map) {
    // Registros anteriores al cifrado pueden traer el número en claro hasta que
    // el barrido del servidor lo cifra: solo se usan sus últimos 4 dígitos.
    final legacy = fsString(map['cardNumber']).replaceAll(RegExp(r'\D'), '');
    return BankCard(
      holderName: fsString(map['holderName']),
      bankName: fsString(map['bankName']),
      signatureUrl: fsStringOrNull(map['signatureUrl']),
      last4: fsStringOrNull(map['last4']) ?? (legacy.length >= 4 ? legacy.substring(legacy.length - 4) : null),
    );
  }

  /// Datos no sensibles que la app puede escribir (sin el número).
  Map<String, dynamic> toMap() {
    return {'holderName': holderName, 'bankName': bankName, 'signatureUrl': signatureUrl, 'last4': last4};
  }
}
