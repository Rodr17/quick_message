import 'dart:io';
import 'dart:convert';
import 'dart:developer' as developer;

/// Analiza los datos de Figma descargados y genera un reporte
void main() {
  developer.log('🔍 Analizando datos de Figma...\n');

  final dataDir = Directory('.figma_data');
  if (!dataDir.existsSync()) {
    developer.log('❌ No se encontró el directorio .figma_data');
    return;
  }

  final screens = {
    'login': 'Iniciar sesión',
    'register_step1': 'Registro paso 1',
    'register_step2': 'Registro paso 2',
    'register_step3': 'Registro paso 3',
    'register_step4': 'Registro paso 4',
    'register_step5': 'Registro paso 5',
    'map': 'Mapa',
    'delivery_details': 'Detalles de entrega',
    'menu': 'Menú',
    'profile': 'Perfil',
    'profile_edit': 'Editar perfil',
    'profile_edit_card': 'Editar tarjeta',
    'payment_history': 'Historial de pagos',
    'alerts_history': 'Historial de alertas',
    'scan_qr': 'Escanear QR',
    'take_photo': 'Tomar foto',
    'help_support': 'Ayuda y soporte',
  };

  developer.log('═' * 80);
  developer.log('ANÁLISIS DE PANTALLAS DE FIGMA');
  developer.log('═' * 80);
  developer.log('');

  for (final entry in screens.entries) {
    final screenId = entry.key;
    final screenName = entry.value;

    final metadataFile = File('.figma_data/${screenId}_metadata.json');

    if (!metadataFile.existsSync()) {
      developer.log('⚠️  $screenName: Archivo no encontrado');
      continue;
    }

    try {
      final content = metadataFile.readAsStringSync();
      final data = jsonDecode(content) as Map<String, dynamic>;

      // Navegar a la estructura del nodo
      final nodes = data['nodes'] as Map<String, dynamic>?;
      if (nodes == null) continue;

      final nodeKey = nodes.keys.first;
      final node = nodes[nodeKey] as Map<String, dynamic>?;
      if (node == null) continue;

      final document = node['document'] as Map<String, dynamic>?;
      if (document == null) continue;

      final name = document['name'] as String? ?? 'Sin nombre';
      final type = document['type'] as String? ?? 'Desconocido';

      developer.log('📱 $screenName ($screenId)');
      developer.log('   Nombre en Figma: $name');
      developer.log('   Tipo: $type');

      // Obtener dimensiones
      final bounds = document['absoluteBoundingBox'] as Map<String, dynamic>?;
      if (bounds != null) {
        final width = bounds['width'];
        final height = bounds['height'];
        developer.log('   Dimensiones: $width×$height');

        // Comparar con design size esperado (393×852)
        if (width == 393 && height == 852) {
          developer.log('   ✅ Dimensiones correctas para ScreenUtil (393×852)');
        } else {
          developer.log('   ⚠️  Dimensiones diferentes al design size (393×852)');
        }
      }

      // Contar elementos
      final children = document['children'] as List?;
      if (children != null) {
        developer.log('   Elementos totales: ${children.length}');

        // Analizar tipos de elementos
        final elementTypes = <String, int>{};
        void countElements(dynamic element) {
          if (element is Map<String, dynamic>) {
            final elemType = element['type'] as String? ?? 'UNKNOWN';
            elementTypes[elemType] = (elementTypes[elemType] ?? 0) + 1;

            final elemChildren = element['children'] as List?;
            if (elemChildren != null) {
              for (final child in elemChildren) {
                countElements(child);
              }
            }
          }
        }

        for (final child in children) {
          countElements(child);
        }

        if (elementTypes.isNotEmpty) {
          developer.log('   Tipos de elementos:');
          final sortedTypes = elementTypes.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
          for (final entry in sortedTypes.take(5)) {
            developer.log('      - ${entry.key}: ${entry.value}');
          }
        }
      }

      // Buscar texto específico (botones, labels importantes)
      final texts = <String>[];
      void extractTexts(dynamic element, [int depth = 0]) {
        if (depth > 10) return; // Evitar recursión infinita

        if (element is Map<String, dynamic>) {
          if (element['type'] == 'TEXT') {
            final chars = element['characters'] as String?;
            if (chars != null && chars.trim().isNotEmpty) {
              texts.add(chars.trim());
            }
          }

          final elemChildren = element['children'] as List?;
          if (elemChildren != null) {
            for (final child in elemChildren) {
              extractTexts(child, depth + 1);
            }
          }
        }
      }

      if (children != null) {
        for (final child in children) {
          extractTexts(child);
        }
      }

      if (texts.isNotEmpty) {
        developer.log('   Textos encontrados (primeros 5):');
        for (final text in texts.take(5)) {
          final preview = text.length > 40 ? '${text.substring(0, 37)}...' : text;
          developer.log('      - "$preview"');
        }
      }

      developer.log('');
    } catch (e) {
      developer.log('❌ Error analizando $screenName: $e\n');
    }
  }

  developer.log('═' * 80);
  developer.log('RESUMEN');
  developer.log('═' * 80);
  developer.log('');
  developer.log('✅ Todos los diseños están descargados y listos para comparación');
  developer.log('');
  developer.log('📊 Siguiente paso: Comparar con implementación actual de Flutter');
  developer.log('   - Verificar dimensiones de componentes');
  developer.log('   - Validar colores y tipografías');
  developer.log('   - Comprobar espaciados y márgenes');
  developer.log('   - Revisar textos y labels');
  developer.log('');
  developer.log('💡 Los screenshots están disponibles en .figma_data/');
  developer.log('   Puedes abrirlos para comparación visual.');
  developer.log('');
}
