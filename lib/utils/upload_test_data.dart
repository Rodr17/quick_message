import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Función para subir datos de prueba a Firestore
/// Copia esta función en cualquier widget y ejecútala después de hacer login
///
/// Ejemplo de uso:
/// ```dart
/// ElevatedButton(
///   onPressed: () async {
///     await uploadTestDataToFirestore(context);
///   },
///   child: Text('Subir datos de prueba'),
/// )
/// ```
Future<void> uploadTestDataToFirestore(BuildContext context) async {
  try {
    final firestore = FirebaseFirestore.instance;

    // Mostrar loading
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('📦 Subiendo datos de prueba...')));
    }

    // Lista de entregas de prueba
    final deliveries = [
      {
        'debtorName': 'Juan Pérez García',
        'address': 'Av. Insurgentes Sur 1234, Col. Del Valle, CDMX',
        'latitude': 19.3684,
        'longitude': -99.1707,
        'priority': 'alta',
        'status': 'disponible',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR12345ABC',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'María López Hernández',
        'address': 'Calle Reforma 567, Col. Centro, Guadalajara, JAL',
        'latitude': 20.6767,
        'longitude': -103.3475,
        'priority': 'media',
        'status': 'disponible',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR67890DEF',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Carlos Ramírez Torres',
        'address': 'Av. Universidad 890, Col. San Jerónimo, Monterrey, NL',
        'latitude': 25.6866,
        'longitude': -100.3161,
        'priority': 'baja',
        'status': 'disponible',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR11223GHI',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Ana Martínez Sánchez',
        'address': 'Blvd. Lázaro Cárdenas 456, Col. Industrial, Puebla, PUE',
        'latitude': 19.0414,
        'longitude': -98.2063,
        'priority': 'alta',
        'status': 'disponible',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR44556JKL',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Roberto Flores Gutiérrez',
        'address': 'Calle Morelos 123, Col. Centro, Querétaro, QRO',
        'latitude': 20.5888,
        'longitude': -100.3899,
        'priority': 'media',
        'status': 'disponible',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR78901MNO',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Laura Sánchez Díaz',
        'address': 'Av. Juárez 789, Col. Centro, Toluca, MEX',
        'latitude': 19.2926,
        'longitude': -99.6568,
        'priority': 'alta',
        'status': 'disponible',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR99887PQR',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Miguel Ángel Rodríguez',
        'address': 'Calle 5 de Mayo 234, Col. Centro, Cuernavaca, MOR',
        'latitude': 18.9187,
        'longitude': -99.2342,
        'priority': 'media',
        'status': 'disponible',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR55443STU',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Patricia González Morales',
        'address': 'Av. Tecnológico 456, Col. La Paz, León, GTO',
        'latitude': 21.1226,
        'longitude': -101.6827,
        'priority': 'baja',
        'status': 'disponible',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR22334VWX',
        'createdAt': FieldValue.serverTimestamp(),
      },
    ];

    // Subir cada entrega
    int successCount = 0;
    int errorCount = 0;

    for (final delivery in deliveries) {
      try {
        await firestore.collection('deliveries').add(delivery);
        successCount++;
      } catch (e) {
        errorCount++;
        developer.log('Error al guardar entrega: $e');
      }
    }

    // Mostrar resultado
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Completado! Exitosas: $successCount, Errores: $errorCount'),
          backgroundColor: errorCount == 0 ? Colors.green : Colors.orange,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red, duration: const Duration(seconds: 4)),
      );
    }
  }
}
