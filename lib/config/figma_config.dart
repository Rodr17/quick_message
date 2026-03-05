import '../services/figma_cache_manager.dart';

/// Configuración global de Figma para el proyecto
class FigmaConfig {
  static const String fileKey = 'Ii1oCgvcoDwRIYw28WYiD4';
  static const String token = 'figd_2z3qcanurlXU0Mf6kxOOxORgfQu9AkDS_j30Gke7';

  /// Instancia singleton del cache manager
  static FigmaCacheManager? _cacheManager;

  /// Obtiene la instancia del cache manager
  static FigmaCacheManager get cacheManager {
    _cacheManager ??= FigmaCacheManager(fileKey: fileKey, figmaToken: token);
    return _cacheManager!;
  }

  /// Node IDs de las pantallas principales
  static const Map<String, String> screenNodes = {
    // Autenticación
    'login': '45:2',
    'register_step1': '2038:263',
    'register_step2': '2045:361',
    'register_step3': '2046:458',
    'register_step4': '2066:372',
    'register_step5': '2069:421',

    // Navegación principal
    'map': '48:72',
    'delivery_details': '100:931',
    'menu': '120:165',
    'profile': '128:479',
    'profile_edit': '2073:681',
    'profile_edit_card': '2073:633',

    // Historial y pagos
    'payment_history': '111:291',
    'alerts_history': '111:518',

    // Funcionalidades
    'scan_qr': '2014:274',
    'take_photo': '134:770',
    'help_support': '111:729',
  };

  /// Obtiene todos los node IDs para descarga por lotes
  static List<String> get allScreenNodes => screenNodes.values.toList();
}
