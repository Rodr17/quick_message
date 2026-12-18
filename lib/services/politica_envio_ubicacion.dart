/// Decide cuándo se escribe la ubicación del conductor en `driver_tracking`.
///
/// - En movimiento: cada 10 s o cada 25 m (lo que pase primero), con un mínimo
///   de 5 s entre escrituras para no disparar el costo a alta velocidad.
/// - Detenido: solo la señal de vida, cada 50–60 s (el panel marca "sin señal"
///   a los 120 s).
/// - Batería baja (≤ 20 % sin cargar): en movimiento cada 20 s o 50 m; la señal
///   de vida NO cambia (nunca más de 60 s sin escribir).
///
/// Lógica pura (sin reloj ni GPS propios) para poder probarla.
class PoliticaEnvioUbicacion {
  const PoliticaEnvioUbicacion();

  static const intervaloEnMovimiento = Duration(seconds: 10);
  static const metrosEnMovimiento = 25.0;
  static const intervaloBateriaBaja = Duration(seconds: 20);
  static const metrosBateriaBaja = 50.0;
  static const intervaloMinimo = Duration(seconds: 5);

  /// Máximo sin escribir. El temporizador revisa cada [revisionSenalDeVida] y
  /// escribe al pasar [senalDeVida] − [revisionSenalDeVida], así el hueco real
  /// queda entre 50 y 60 s.
  static const senalDeVida = Duration(seconds: 60);
  static const revisionSenalDeVida = Duration(seconds: 10);

  static const nivelBateriaBaja = 20;

  /// Velocidad (m/s) a partir de la cual se considera que va en movimiento
  /// (~3.6 km/h, caminando rápido).
  static const velocidadEnMovimiento = 1.0;

  bool bateriaBaja({required int? nivel, required bool cargando}) =>
      nivel != null && nivel <= nivelBateriaBaja && !cargando;

  /// ¿Se escribe esta posición nueva?
  ///
  /// [metrosDesdeUltimoEnvio] es la distancia a la última posición escrita
  /// (`null` si no se ha escrito ninguna) y [velocidad] la del GPS en m/s
  /// (negativa si el GPS no la reporta).
  bool debeEnviarPosicion({
    required DateTime ahora,
    required DateTime? ultimoEnvio,
    required double? metrosDesdeUltimoEnvio,
    required double velocidad,
    required bool bateriaBaja,
  }) {
    if (ultimoEnvio == null || metrosDesdeUltimoEnvio == null) return true;
    final transcurrido = ahora.difference(ultimoEnvio);
    if (transcurrido < intervaloMinimo) return false;

    final metros = bateriaBaja ? metrosBateriaBaja : metrosEnMovimiento;
    if (metrosDesdeUltimoEnvio >= metros) return true;

    final intervalo = bateriaBaja ? intervaloBateriaBaja : intervaloEnMovimiento;
    final enMovimiento = velocidad >= velocidadEnMovimiento;
    if (enMovimiento && transcurrido >= intervalo) return true;

    return debeEnviarSenalDeVida(ahora: ahora, ultimoEnvio: ultimoEnvio);
  }

  /// ¿Toca la señal de vida? (la revisa un temporizador cada 10 s, aunque el
  /// GPS no entregue posiciones nuevas).
  bool debeEnviarSenalDeVida({required DateTime ahora, required DateTime? ultimoEnvio}) =>
      ultimoEnvio == null || ahora.difference(ultimoEnvio) >= senalDeVida - revisionSenalDeVida;
}
