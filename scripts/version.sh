#!/usr/bin/env bash
# Versión de la app: lo único que se mantiene es la semántica X.Y.Z de
# pubspec.yaml (`version: 1.2.0`). El número de compilación de Android
# (versionCode) se calcula de ella y nadie lo escribe a mano:
#
#   build = X*10000 + Y*100 + Z        1.2.0 → 10200   1.2.3 → 10203
#
# Siempre crece al subir la versión (Y y Z hasta 99) y queda por encima de los
# builds manuales anteriores (≤ 11). Con --split-per-abi, Flutter le suma 1000
# (armeabi-v7a) o 2000 (arm64-v8a); sigue creciendo dentro de cada ABI.
#
#   scripts/version.sh          → imprime  version=1.2.0  y  build=10200
#   eval "$(scripts/version.sh)" → define $version y $build
set -euo pipefail
cd "$(dirname "$0")/.."

COMPLETA=$(grep -E '^version:' pubspec.yaml | awk '{print $2}')
VERSION=${COMPLETA%%+*}
if [ "$COMPLETA" != "$VERSION" ]; then
  echo "⚠️  pubspec.yaml trae '$COMPLETA': el +N se ignora, el build se calcula de $VERSION." >&2
fi

if [[ ! "$VERSION" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  echo "❌ pubspec.yaml: 'version:' debe ser X.Y.Z (está '$COMPLETA')." >&2
  exit 1
fi
MAYOR=$((10#${BASH_REMATCH[1]})) MENOR=$((10#${BASH_REMATCH[2]})) PARCHE=$((10#${BASH_REMATCH[3]}))
if (( MENOR > 99 || PARCHE > 99 || MAYOR > 200 )); then
  echo "❌ $VERSION: menor y parche deben ser ≤ 99 y mayor ≤ 200 (para el versionCode)." >&2
  exit 1
fi

echo "version=$VERSION"
echo "build=$((MAYOR * 10000 + MENOR * 100 + PARCHE))"
