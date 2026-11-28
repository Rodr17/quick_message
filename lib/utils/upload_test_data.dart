import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_client.dart';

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
    final firestore = FirestoreClient.instance;

    // Mostrar loading
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('📦 Subiendo datos de prueba...')));
    }

    // Lista de entregas de prueba
    final deliveries = [
      {
        'debtorName': 'Plaza Nia',
        'address': 'Av. Benito Juárez 301, Col. La Encomienda, 66400 Cdad. Gral. Escobedo, N.L.',
        'latitude': 25.7799774,
        'longitude': -100.2814077,
        'priority': 'alta',
        'status': 'disponible',
        'deliveryType': 'visita',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR12345ABC',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Ortemar Medica S.A. de C.V.',
        'address': 'Sayula 315, Mitras Sur, 64020 Monterrey, N.L.',
        'latitude': 25.6880409,
        'longitude': -100.3498924,
        'priority': 'media',
        'status': 'disponible',
        'deliveryType': 'cobranza',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR67890DEF',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'FutRegio Campo Futbol',
        'address': 'Av. Concordia #300, Nuevo Las Puentes I, 66601 Cdad. Apodaca, N.L.',
        'latitude': 25.7770259,
        'longitude': -100.2518201,
        'priority': 'baja',
        'status': 'disponible',
        'deliveryType': 'visita',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR11223GHI',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Estadio Universitario de la UANL',
        'address': 'Niños Héroes, Ciudad Universitaria, 66451 San Nicolás de los Garza, N.L.',
        'latitude': 25.7215643,
        'longitude': -100.3128142,
        'priority': 'alta',
        'status': 'disponible',
        'deliveryType': 'cobranza',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR44556JKL',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Estadio BBVA',
        'address': 'Av. Pablo Livas 2011, La Pastora, 67140 Guadalupe, N.L.',
        'latitude': 25.6723406,
        'longitude': -100.2549043,
        'priority': 'media',
        'status': 'disponible',
        'deliveryType': 'visita',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR78901MNO',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'CINTERMEX',
        'address': 'Av Fundidora 501, Obrera, 64010 Monterrey, N.L.',
        'latitude': 25.679788,
        'longitude': -100.2988601,
        'priority': 'alta',
        'status': 'disponible',
        'deliveryType': 'cobranza',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR99887PQR',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Plaza Fiesta Anáhuac',
        'address': 'Manuel L. Barragán Nte. 325, Anáhuac, 66450 San Nicolás de los Garza, N.L.',
        'latitude': 25.7282438,
        'longitude': -100.29059,
        'priority': 'media',
        'status': 'disponible',
        'deliveryType': 'visita',
        'driverId': null,
        'assignedAt': null,
        'completedAt': null,
        'completion': null,
        'qrCode': 'QR55443STU',
        'createdAt': FieldValue.serverTimestamp(),
      },
      {
        'debtorName': 'Paseo Tec',
        'address': 'Av. Eugenio Garza Sada 2410, Tecnologico, Distrito Tec, 64700 Monterrey, N.L.',
        'latitude': 25.6523053,
        'longitude': -100.293312,
        'priority': 'baja',
        'status': 'disponible',
        'deliveryType': 'cobranza',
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
