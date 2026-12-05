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
  final String cardNumber;
  final String bankName;
  final String? signatureUrl;

  BankCard({required this.holderName, required this.cardNumber, required this.bankName, this.signatureUrl});

  factory BankCard.fromMap(Map<String, dynamic> map) {
    return BankCard(
      holderName: map['holderName'] ?? '',
      cardNumber: map['cardNumber'] ?? '',
      bankName: map['bankName'] ?? '',
      signatureUrl: map['signatureUrl'],
    );
  }

  Map<String, dynamic> toMap() {
    return {'holderName': holderName, 'cardNumber': cardNumber, 'bankName': bankName, 'signatureUrl': signatureUrl};
  }
}
