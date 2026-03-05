import 'dart:io';
import 'dart:convert';
import 'dart:developer' as developer;

/// Script standalone para descargar datos de Figma
/// Uso: dart download_figma.dart
void main() async {
  developer.log('🚀 Descargando datos de Figma...\n');

  // Configuración
  final String token = Platform.environment['FIGMA_TOKEN'] ?? '';
  const String fileKey = 'Ii1oCgvcoDwRIYw28WYiD4';

  // Pantallas a descargar
  const Map<String, String> screens = {
    'login': '45:2',
    'register_step1': '2038:263',
    'register_step2': '2045:361',
    'register_step3': '2046:458',
    'register_step4': '2066:372',
    'register_step5': '2069:421',
    'map': '48:72',
    'delivery_details': '100:931',
    'menu': '120:165',
    'profile': '128:479',
    'profile_edit': '2073:681',
    'profile_edit_card': '2073:633',
    'payment_history': '111:291',
    'alerts_history': '111:518',
    'scan_qr': '2014:274',
    'take_photo': '134:770',
    'help_support': '111:729',
  };

  developer.log('📋 Pantallas a descargar: ${screens.length}\n');

  final client = HttpClient();

  try {
    // Crear directorio de salida
    final outputDir = Directory('.figma_data');
    if (!outputDir.existsSync()) {
      outputDir.createSync();
    }

    int successCount = 0;
    int errorCount = 0;

    // Descargar metadata de cada pantalla
    for (final entry in screens.entries) {
      final screenName = entry.key;
      final nodeId = entry.value;

      developer.log('📥 Descargando $screenName ($nodeId)...');

      try {
        // Request metadata
        final url = Uri.parse('https://api.figma.com/v1/files/$fileKey/nodes?ids=$nodeId');

        final request = await client.getUrl(url);
        request.headers.set('X-Figma-Token', token);

        final response = await request.close();

        if (response.statusCode == 200) {
          final responseBody = await response.transform(utf8.decoder).join();
          final data = jsonDecode(responseBody);

          // Guardar metadata
          final metadataFile = File('.figma_data/${screenName}_metadata.json');
          await metadataFile.writeAsString(JsonEncoder.withIndent('  ').convert(data));

          developer.log('   ✅ Metadata guardada');

          // Request screenshot
          final imageUrl = Uri.parse('https://api.figma.com/v1/images/$fileKey?ids=$nodeId&scale=2&format=png');

          final imageRequest = await client.getUrl(imageUrl);
          imageRequest.headers.set('X-Figma-Token', token);

          final imageResponse = await imageRequest.close();

          if (imageResponse.statusCode == 200) {
            final imageData = await imageResponse.transform(utf8.decoder).join();
            final imageJson = jsonDecode(imageData);

            if (imageJson['images'] != null && imageJson['images'][nodeId] != null) {
              final imageUrlStr = imageJson['images'][nodeId];

              // Descargar la imagen
              final imgUrl = Uri.parse(imageUrlStr);
              final imgRequest = await client.getUrl(imgUrl);
              final imgResponse = await imgRequest.close();

              if (imgResponse.statusCode == 200) {
                final imageFile = File('.figma_data/${screenName}_screenshot.png');
                final sink = imageFile.openWrite();
                await imgResponse.pipe(sink);

                final fileSize = await imageFile.length();
                final kb = (fileSize / 1024).toStringAsFixed(1);
                developer.log('   ✅ Screenshot guardada ($kb KB)');

                successCount++;
              } else {
                developer.log('   ⚠️  Error al descargar imagen: ${imgResponse.statusCode}');
                errorCount++;
              }
            } else {
              developer.log('   ⚠️  No se encontró URL de imagen');
              errorCount++;
            }
          } else {
            developer.log('   ⚠️  Error en request de imagen: ${imageResponse.statusCode}');
            errorCount++;
          }
        } else if (response.statusCode == 429) {
          developer.log('   ❌ Rate limit alcanzado. Esperando 60 segundos...');
          await Future.delayed(Duration(seconds: 60));
          errorCount++;
        } else {
          final errorBody = await response.transform(utf8.decoder).join();
          developer.log('   ❌ Error ${response.statusCode}: $errorBody');
          errorCount++;
        }

        // Esperar un poco entre requests para evitar rate limit
        await Future.delayed(Duration(milliseconds: 500));
      } catch (e) {
        developer.log('   ❌ Excepción: $e');
        errorCount++;
      }
    }

    developer.log('');
    developer.log('=' * 60);
    developer.log('📊 RESUMEN');
    developer.log('=' * 60);
    developer.log('Total: ${screens.length}');
    developer.log('✅ Exitosas: $successCount');
    developer.log('❌ Fallidas: $errorCount');
    developer.log('');
    developer.log('📁 Archivos guardados en: ${outputDir.absolute.path}');
    developer.log('');
  } finally {
    client.close();
  }
}
