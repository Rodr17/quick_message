/// Valores del entorno, inyectados al compilar con
/// `--dart-define-from-file=config/<entorno>.json` (ver CLAUDE.md).
///
/// Los valores por defecto son los de producción: si alguien compila sin el
/// archivo, la app sigue apuntando a la base correcta de producción.
class AppEnv {
  const AppEnv._();

  /// `prod` o `dev`; debe coincidir con el flavor de Android (`--flavor`).
  static const String flavor = String.fromEnvironment('FLAVOR', defaultValue: 'prod');

  /// Base de Firestore: en producción es la base nombrada `default` (sin
  /// paréntesis); en `app-d2d-qm` es la estándar `(default)`.
  static const String firestoreDatabaseId = String.fromEnvironment('FIRESTORE_DATABASE_ID', defaultValue: 'default');

  /// Documento de `config` con la versión publicada. Las compilaciones de
  /// prueba usan `app_version_qa` (`--dart-define=UPDATE_DOC=app_version_qa`)
  /// para ensayar actualizaciones sin tocar el canal de los conductores.
  static const String updateDoc = String.fromEnvironment('UPDATE_DOC', defaultValue: 'app_version');

  static bool get isProduction => flavor == 'prod';
}
