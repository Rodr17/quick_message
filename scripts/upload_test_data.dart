import 'dart:developer' as developer;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

/// Script para subir datos de prueba a Firestore
/// Uso: dart scripts/upload_test_data.dart
void main() async {
  try {
    developer.log('🔥 Inicializando Firebase...');

    // Nota: Asegúrate de tener configurado firebase_options.dart
    await Firebase.initializeApp();

    developer.log('✅ Firebase inicializado correctamente');
    developer.log('📦 Subiendo datos de prueba a Firestore...\n');

    final firestore = FirebaseFirestore.instance;

    // Lista de entregas de prueba
    final deliveries = [
      {
        'debtorName': 'Gerardo Torrado',
        'address': 'Niños Héroes, Ciudad Universitaria, 66451 San Nicolás de los Garza, N.L.',
        'latitude': 25.6866,
        'longitude': -100.3161,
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
        'debtorName': 'Tato Noriega',
        'address': 'Av. Pablo Livas 2011, La Pastora, 67140 Guadalupe, N.L.',
        'latitude': 25.6749105,
        'longitude': -100.3161,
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
        'debtorName': 'Buró Jurídico',
        'address': 'Av. Dr. José Eleuterio González 106-2, Vista Hermosa, 64620 Monterrey, N.L.',
        'latitude': 25.6866,
        'longitude': -100.3161,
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
        'debtorName': 'Patricia González Morales',
        'address': 'Av. Concordia #300, Nuevo Las Puentes I, 66601 Cdad. Apodaca, N.L.',
        'latitude': 25.7845543,
        'longitude': -100.2593376,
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
        'debtorName': 'Roberto Flores Gutiérrez',
        'address': 'Calle Morelos 123, Col. Centro, Querétaro, QRO',
        'latitude': 20.5888,
        'longitude': -100.3899,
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
        'debtorName': 'Juan Pérez García',
        'address': 'Av. Insurgentes Sur 1234, Col. Del Valle, CDMX',
        'latitude': 19.3521,
        'longitude': -99.1500,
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
        'address': 'Calle Reforma 567, Col. Centro, Guadalajara, JAL',
        'latitude': 20.6767,
        'longitude': -103.3475,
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

    for (int i = 0; i < deliveries.length; i++) {
      try {
        final delivery = deliveries[i];
        developer.log('⬆️  Subiendo entrega ${i + 1}/${deliveries.length}: ${delivery['debtorName']}');

        await firestore.collection('deliveries').add(delivery);

        successCount++;
        developer.log('   ✅ Entrega guardada correctamente');
      } catch (e) {
        errorCount++;
        developer.log('   ❌ Error al guardar entrega: $e');
      }
    }

    developer.log('\n📊 Resumen:');
    developer.log('   ✅ Exitosas: $successCount');
    developer.log('   ❌ Errores: $errorCount');
    developer.log('\n✅ Proceso completado!');
    developer.log('\n💡 Puedes verificar los datos en:');
    developer.log('   https://console.firebase.google.com/project/[tu-proyecto]/firestore');
  } catch (e) {
    developer.log('❌ Error fatal: $e');
    developer.log('\n💡 Asegúrate de:');
    developer.log('   1. Tener configurado firebase_options.dart');
    developer.log('   2. Tener internet conectado');
    developer.log('   3. Tener permisos en las reglas de Firestore');
  }
}
