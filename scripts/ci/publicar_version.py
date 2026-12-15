#!/usr/bin/env python3
"""Publica la versión a los teléfonos: escribe config/app_version en Firestore.

Lo corre el job "publicar" de .github/workflows/release.yml DESPUÉS de subir
los APK a Storage y de tu aprobación. Usa las credenciales de gcloud del job
(Workload Identity Federation); no necesita llaves JSON.

    python3 scripts/ci/publicar_version.py \
        --proyecto quick-message-dc139 --base default \
        --version 1.2.0 --build 10200 --novedades novedades.json \
        --apks build/app/outputs/flutter-apk --ruta app_releases/1.2.0

    --solo-validar   valida contra lo publicado (versión mayor) sin escribir.

Mínima requerida: X.Y.0 (major/minor obligan) o la versión misma si el
CHANGELOG la marca "(urgente)".
"""
import argparse
import hashlib
import json
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

ABIS = ("arm64-v8a", "armeabi-v7a")


def token():
    return subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()


def pedir(url, cuerpo=None, metodo="GET"):
    req = urllib.request.Request(url, method=metodo, data=None if cuerpo is None else json.dumps(cuerpo).encode())
    req.add_header("Authorization", f"Bearer {token()}")
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        sys.exit(f"❌ Firestore {e.code}: {e.read().decode()[:400]}")


def valor(v):
    """Python → valor REST de Firestore."""
    if isinstance(v, bool):
        return {"booleanValue": v}
    if isinstance(v, int):
        return {"integerValue": str(v)}
    if isinstance(v, str):
        return {"stringValue": v}
    if isinstance(v, list):
        return {"arrayValue": {"values": [valor(x) for x in v]}}
    if isinstance(v, dict):
        return {"mapValue": {"fields": {k: valor(x) for k, x in v.items()}}}
    raise TypeError(v)


def clave(version):
    return tuple(int(p) for p in version.split("."))


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--proyecto", required=True)
    p.add_argument("--base", default="default")
    p.add_argument("--documento", default="app_version", help="app_version_qa para ensayos")
    p.add_argument("--version", required=True)
    p.add_argument("--build", type=int, required=True)
    p.add_argument("--novedades", required=True, help="salida de novedades.py")
    p.add_argument("--apks", help="carpeta con QuickMessage-vX.Y.Z-<abi>.apk")
    p.add_argument("--ruta", help="carpeta en el bucket, p. ej. app_releases/1.2.0")
    p.add_argument("--solo-validar", action="store_true")
    a = p.parse_args()

    doc_url = f"https://firestore.googleapis.com/v1/projects/{a.proyecto}/databases/{a.base}/documents/config/{a.documento}"
    actual = pedir(doc_url)
    if actual:
        campos = actual.get("fields", {})
        publicada = campos.get("version", {}).get("stringValue", "0.0.0")
        build_publicado = int(campos.get("build", {}).get("integerValue", "0"))
        if clave(a.version) <= clave(publicada):
            sys.exit(f"❌ {a.version} no es mayor que la publicada ({publicada})")
        if a.build <= build_publicado:
            sys.exit(f"❌ El build {a.build} debe ser mayor al publicado ({build_publicado}); revisa scripts/version.sh")
        print(f"✅ {a.version}+{a.build} > publicada {publicada}+{build_publicado}")
    else:
        print("ℹ️  No hay versión publicada todavía")
    if a.solo_validar:
        return

    datos = json.loads(Path(a.novedades).read_text(encoding="utf-8"))
    major, minor, _ = a.version.split(".")
    minima = a.version if datos["urgente"] else f"{major}.{minor}.0"

    apks = {}
    for abi in ABIS:
        archivo = Path(a.apks) / f"QuickMessage-v{a.version}-{abi}.apk"
        if not archivo.exists():
            sys.exit(f"❌ Falta {archivo}")
        apks[abi] = {
            "ruta": f"{a.ruta}/{archivo.name}",
            "sha256": hashlib.sha256(archivo.read_bytes()).hexdigest(),
            "bytes": archivo.stat().st_size,
        }

    documento = {
        "version": a.version,
        "build": a.build,
        "minimaRequerida": minima,
        "novedades": datos["novedades"],
        "apks": apks,
    }
    nombre = f"projects/{a.proyecto}/databases/{a.base}/documents/config/{a.documento}"
    commit = f"https://firestore.googleapis.com/v1/projects/{a.proyecto}/databases/{a.base}/documents:commit"
    pedir(commit, {
        "writes": [{
            "update": {"name": nombre, "fields": {k: valor(v) for k, v in documento.items()}},
            "updateTransforms": [{"fieldPath": "publicadoEn", "setToServerValue": "REQUEST_TIME"}],
        }],
    }, metodo="POST")
    obligatoria = "obligatoria" if minima == a.version else "opcional (patch)"
    print(f"🚀 Publicada {a.version} ({obligatoria}, mínima {minima}) en {nombre}")


if __name__ == "__main__":
    main()
