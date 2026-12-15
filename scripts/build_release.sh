#!/usr/bin/env bash
# Genera los APK de release de Quick Message para distribuir a los conductores.
#
#   scripts/build_release.sh
#
# Hace:
#   1. Verifica que exista android/key.properties (firma de release).
#   2. Compila un APK por arquitectura (arm64-v8a y armeabi-v7a), con el
#      código Dart ofuscado y los símbolos guardados en build/symbols/<versión>.
#   3. Verifica que cada APK esté firmado con la llave de release.
#   4. Sube los símbolos a Crashlytics (producción) para que los reportes de
#      errores se lean con nombres reales. Se omite con SUBIR_SIMBOLOS=0.
#   5. Deja copias con nombre claro y su SHA-256 en build/app/outputs/flutter-apk/.
#
# Antes de distribuir: haz commit del código y respalda build/symbols/<versión>
# junto con el keystore (la carpeta build/ se borra con `flutter clean`).
set -euo pipefail

cd "$(dirname "$0")/.."

SHA1_RELEASE="783c26501ae18c966519710c32c750289dad4e6b"   # Buro Jurídico (quickmessage.jks)
APP_ID_CRASHLYTICS="1:57072101570:android:4d889ccf703e1ad207335b"
PROYECTO_FIREBASE="prod"                                   # alias de .firebaserc → quick-message-dc139
SALIDA="build/app/outputs/flutter-apk"

falla() { echo "❌ $*" >&2; exit 1; }

[ -f android/key.properties ] || falla "Falta android/key.properties (ver docs: firma de release)."

# Solo la versión semántica de pubspec.yaml; el build sale de ella (scripts/version.sh).
eval "$(scripts/version.sh)"
NOMBRE_VERSION=$version
VERSION=$version
SIMBOLOS="build/symbols/$VERSION"

if [ -n "$(git status --porcelain)" ]; then
  echo "⚠️  Hay cambios sin commit: el APK no corresponderá a un commit exacto."
fi

echo "▶ Compilando Quick Message $VERSION (build $build, ofuscado, un APK por ABI)…"
flutter build apk --release \
  --flavor prod \
  --build-name="$version" \
  --build-number="$build" \
  --dart-define-from-file=config/prod.json \
  --split-per-abi \
  --target-platform android-arm,android-arm64 \
  --obfuscate \
  --split-debug-info="$SIMBOLOS"

APKSIGNER=$(ls -d "${ANDROID_HOME:-$HOME/Android/Sdk}"/build-tools/*/ 2>/dev/null | sort -V | tail -1)apksigner
[ -x "$APKSIGNER" ] || falla "No encontré apksigner en el Android SDK."

for ABI in arm64-v8a armeabi-v7a; do
  ORIGEN="$SALIDA/app-$ABI-prod-release.apk"
  DESTINO="$SALIDA/QuickMessage-v$NOMBRE_VERSION-$ABI.apk"
  [ -f "$ORIGEN" ] || falla "No se generó $ORIGEN"

  "$APKSIGNER" verify --print-certs "$ORIGEN" | grep -q "SHA-1 digest: $SHA1_RELEASE" \
    || falla "$ORIGEN no está firmado con la llave de release (revisa key.properties)."

  cp "$ORIGEN" "$DESTINO"
  printf '✅ %-45s %6.1f MB  SHA-256 %s\n' "$(basename "$DESTINO")" \
    "$(awk -v b="$(stat -c %s "$DESTINO")" 'BEGIN{print b/1048576}')" "$(sha256sum "$DESTINO" | cut -d' ' -f1)"
done

if [ "${SUBIR_SIMBOLOS:-1}" = "1" ]; then
  echo "▶ Subiendo símbolos a Crashlytics…"
  firebase crashlytics:symbols:upload --app="$APP_ID_CRASHLYTICS" --project "$PROYECTO_FIREBASE" "$SIMBOLOS"
fi

echo
echo "Listo. Distribuye primero el de arm64-v8a; el de armeabi-v7a es para teléfonos viejos."
echo "Respalda $SIMBOLOS junto con el keystore."
