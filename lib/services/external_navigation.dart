import 'package:url_launcher/url_launcher.dart';

/// Respaldo cuando la navegación integrada falla: abre la navegación de la app
/// Google Maps del teléfono hacia la parada, para que el conductor no se detenga.
class ExternalNavigation {
  const ExternalNavigation._();

  /// Devuelve false si no hay ninguna app capaz de abrir la ruta.
  static Future<bool> openInGoogleMaps({required double latitude, required double longitude}) async {
    final turnByTurn = Uri.parse('google.navigation:q=$latitude,$longitude&mode=d');
    if (await canLaunchUrl(turnByTurn)) {
      return launchUrl(turnByTurn, mode: LaunchMode.externalApplication);
    }
    final web = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '$latitude,$longitude',
      'travelmode': 'driving',
    });
    return launchUrl(web, mode: LaunchMode.externalApplication);
  }
}
