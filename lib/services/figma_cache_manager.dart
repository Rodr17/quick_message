import 'dart:io';
import 'dart:convert';
import 'dart:developer' as developer;
import 'package:http/http.dart' as http;

/// Sistema de caché para datos de Figma
/// Implementa las mejores prácticas sugeridas por Figma:
/// 1. Solicitudes por lotes
/// 2. Almacenamiento en caché de resultados
/// 3. Actualización periódica/bajo demanda
class FigmaCacheManager {
  static const String _cacheDir = '.figma_cache';
  static const Duration _cacheDuration = Duration(hours: 24);

  final String fileKey;
  final String? figmaToken;

  FigmaCacheManager({required this.fileKey, this.figmaToken});

  /// Obtiene el directorio de caché
  Future<Directory> get _getCacheDirectory async {
    final cacheDir = Directory(_cacheDir);
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    return cacheDir;
  }

  /// Verifica si el caché es válido
  Future<bool> _isCacheValid(String cacheKey) async {
    final cacheDir = await _getCacheDirectory;
    final metadataFile = File('${cacheDir.path}/$cacheKey.metadata.json');

    if (!await metadataFile.exists()) return false;

    try {
      final metadata = jsonDecode(await metadataFile.readAsString());
      final cachedAt = DateTime.parse(metadata['cachedAt']);
      final now = DateTime.now();

      return now.difference(cachedAt) < _cacheDuration;
    } catch (e) {
      return false;
    }
  }

  /// Lee datos del caché
  Future<Map<String, dynamic>?> _readFromCache(String cacheKey) async {
    try {
      final cacheDir = await _getCacheDirectory;
      final dataFile = File('${cacheDir.path}/$cacheKey.json');

      if (!await dataFile.exists()) return null;

      final content = await dataFile.readAsString();
      return jsonDecode(content) as Map<String, dynamic>;
    } catch (e) {
      developer.log('Error leyendo caché: $e', name: 'FigmaCacheManager');
      return null;
    }
  }

  /// Escribe datos al caché
  Future<void> _writeToCache(String cacheKey, Map<String, dynamic> data) async {
    try {
      final cacheDir = await _getCacheDirectory;

      // Guardar datos
      final dataFile = File('${cacheDir.path}/$cacheKey.json');
      await dataFile.writeAsString(jsonEncode(data));

      // Guardar metadata
      final metadataFile = File('${cacheDir.path}/$cacheKey.metadata.json');
      final metadata = {'cachedAt': DateTime.now().toIso8601String(), 'fileKey': fileKey, 'cacheKey': cacheKey};
      await metadataFile.writeAsString(jsonEncode(metadata));
    } catch (e) {
      developer.log('Error escribiendo caché: $e', name: 'FigmaCacheManager');
    }
  }

  /// Obtiene metadata de un nodo (con caché)
  Future<Map<String, dynamic>?> getNodeMetadata(String nodeId, {bool forceRefresh = false}) async {
    final cacheKey = 'metadata_${fileKey}_$nodeId';

    // Verificar caché
    if (!forceRefresh && await _isCacheValid(cacheKey)) {
      final cached = await _readFromCache(cacheKey);
      if (cached != null) {
        developer.log('✅ Usando metadata desde caché: $nodeId', name: 'FigmaCacheManager');
        return cached;
      }
    }

    // Obtener desde Figma API
    developer.log('📡 Descargando metadata desde Figma: $nodeId', name: 'FigmaCacheManager');
    try {
      final response = await http.get(
        Uri.parse('https://api.figma.com/v1/files/$fileKey/nodes?ids=$nodeId'),
        headers: {'X-Figma-Token': ?figmaToken},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await _writeToCache(cacheKey, data);
        return data;
      } else {
        developer.log('❌ Error API Figma: ${response.statusCode}', name: 'FigmaCacheManager');
        return null;
      }
    } catch (e) {
      developer.log('❌ Error obteniendo metadata: $e', name: 'FigmaCacheManager');
      return null;
    }
  }

  /// Obtiene metadata de múltiples nodos por lotes
  Future<Map<String, dynamic>?> getBatchNodeMetadata(List<String> nodeIds, {bool forceRefresh = false}) async {
    final cacheKey = 'batch_metadata_${fileKey}_${nodeIds.join('_')}';

    // Verificar caché
    if (!forceRefresh && await _isCacheValid(cacheKey)) {
      final cached = await _readFromCache(cacheKey);
      if (cached != null) {
        developer.log('✅ Usando batch metadata desde caché: ${nodeIds.length} nodos', name: 'FigmaCacheManager');
        return cached;
      }
    }

    // Obtener desde Figma API (solicitud por lotes)
    developer.log('📡 Descargando batch metadata desde Figma: ${nodeIds.length} nodos', name: 'FigmaCacheManager');
    try {
      final nodeIdsParam = nodeIds.join(',');
      final response = await http.get(
        Uri.parse('https://api.figma.com/v1/files/$fileKey/nodes?ids=$nodeIdsParam'),
        headers: {'X-Figma-Token': ?figmaToken},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await _writeToCache(cacheKey, data);
        return data;
      } else {
        developer.log('❌ Error API Figma: ${response.statusCode}', name: 'FigmaCacheManager');
        return null;
      }
    } catch (e) {
      developer.log('❌ Error obteniendo batch metadata: $e', name: 'FigmaCacheManager');
      return null;
    }
  }

  /// Descarga imagen de un nodo (con caché)
  Future<String?> getNodeImage(String nodeId, {bool forceRefresh = false}) async {
    final cacheKey = 'image_${fileKey}_$nodeId';
    final cacheDir = await _getCacheDirectory;
    final imageFile = File('${cacheDir.path}/$cacheKey.png');

    // Verificar caché
    if (!forceRefresh && await imageFile.exists()) {
      final metadataFile = File('${cacheDir.path}/$cacheKey.metadata.json');
      if (await metadataFile.exists()) {
        try {
          final metadata = jsonDecode(await metadataFile.readAsString());
          final cachedAt = DateTime.parse(metadata['cachedAt']);
          if (DateTime.now().difference(cachedAt) < _cacheDuration) {
            developer.log('✅ Usando imagen desde caché: $nodeId', name: 'FigmaCacheManager');
            return imageFile.path;
          }
        } catch (e) {
          // Continuar con descarga
        }
      }
    }

    // Obtener URL de imagen desde Figma
    developer.log('📡 Descargando imagen desde Figma: $nodeId', name: 'FigmaCacheManager');
    try {
      final response = await http.get(
        Uri.parse('https://api.figma.com/v1/images/$fileKey?ids=$nodeId&format=png&scale=2'),
        headers: {'X-Figma-Token': ?figmaToken},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final imageUrl = data['images'][nodeId];

        if (imageUrl != null) {
          // Descargar imagen
          final imageResponse = await http.get(Uri.parse(imageUrl));
          if (imageResponse.statusCode == 200) {
            await imageFile.writeAsBytes(imageResponse.bodyBytes);

            // Guardar metadata
            final metadataFile = File('${cacheDir.path}/$cacheKey.metadata.json');
            await metadataFile.writeAsString(
              jsonEncode({
                'cachedAt': DateTime.now().toIso8601String(),
                'fileKey': fileKey,
                'nodeId': nodeId,
                'url': imageUrl,
              }),
            );

            return imageFile.path;
          }
        }
      }

      return null;
    } catch (e) {
      developer.log('❌ Error obteniendo imagen: $e', name: 'FigmaCacheManager');
      return null;
    }
  }

  /// Limpia el caché expirado
  Future<void> cleanExpiredCache() async {
    try {
      final cacheDir = await _getCacheDirectory;
      final files = await cacheDir.list().toList();

      for (final file in files) {
        if (file is File && file.path.endsWith('.metadata.json')) {
          try {
            final metadata = jsonDecode(await file.readAsString());
            final cachedAt = DateTime.parse(metadata['cachedAt']);

            if (DateTime.now().difference(cachedAt) >= _cacheDuration) {
              final cacheKey = metadata['cacheKey'] ?? '';
              // Eliminar archivos relacionados
              await file.delete();
              final dataFile = File('${cacheDir.path}/$cacheKey.json');
              if (await dataFile.exists()) await dataFile.delete();
              final imageFile = File('${cacheDir.path}/$cacheKey.png');
              if (await imageFile.exists()) await imageFile.delete();

              developer.log('🗑️ Caché expirado eliminado: $cacheKey', name: 'FigmaCacheManager');
            }
          } catch (e) {
            // Ignorar errores en archivos individuales
          }
        }
      }
    } catch (e) {
      developer.log('Error limpiando caché: $e', name: 'FigmaCacheManager');
    }
  }

  /// Limpia todo el caché
  Future<void> clearAllCache() async {
    try {
      final cacheDir = await _getCacheDirectory;
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
        await cacheDir.create();
        developer.log('🗑️ Todo el caché ha sido limpiado', name: 'FigmaCacheManager');
      }
    } catch (e) {
      developer.log('Error limpiando caché: $e', name: 'FigmaCacheManager');
    }
  }
}
