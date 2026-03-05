import 'dart:developer' as developer;
import 'dart:io';
import 'package:http/http.dart' as http;

/// Script para descargar íconos de Iconify
/// Uso: dart scripts/download_icons.dart

Future<void> downloadIcon(String iconName, String outputPath) async {
  try {
    // Separar prefijo y nombre
    final parts = iconName.split(':');
    if (parts.length != 2) {
      developer.log('❌ Formato inválido: $iconName');
      return;
    }

    final prefix = parts[0];
    final name = parts[1];

    // URL de la API de Iconify
    final url = 'https://api.iconify.design/$prefix/$name.svg';

    developer.log('⬇️  Descargando: $iconName');
    final response = await http.get(Uri.parse(url));

    if (response.statusCode == 200) {
      // Guardar el SVG
      final fileName = '${name.replaceAll(':', '_')}.svg';
      final file = File('$outputPath/$fileName');
      await file.writeAsString(response.body);
      developer.log('   ✅ Guardado: $fileName');
    } else {
      developer.log('   ❌ Error ${response.statusCode}: No se pudo descargar $iconName');
    }
  } catch (e) {
    developer.log('   ❌ Error al descargar $iconName: $e');
  }
}

void main() async {
  // Lista de íconos a descargar desde Iconify
  final icons = [
    // Example: 'material-symbols:notifications',
  ];

  developer.log('📦 Descargando íconos desde Iconify...\n');

  // Crear directorio si no existe
  final iconsDir = Directory('assets/icons/common');
  if (!iconsDir.existsSync()) {
    iconsDir.createSync(recursive: true);
    developer.log('✅ Directorio creado: ${iconsDir.path}');
  }

  for (final iconName in icons) {
    await downloadIcon(iconName, iconsDir.path);
  }

  developer.log('\n✅ Todos los íconos descargados correctamente!');
  developer.log('\n📝 No olvides agregar a pubspec.yaml:');
  developer.log('  assets:');
  developer.log('    - assets/icons/common/');
}
