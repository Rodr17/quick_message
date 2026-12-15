#!/usr/bin/env python3
"""Lee CHANGELOG.md y devuelve, en JSON, las novedades que publica el CI.

    python3 scripts/ci/novedades.py 1.1.0
    → {"version": "1.1.0", "urgente": false, "novedades": [{"version": "1.1.0", "cambios": [...]}, ...]}

Incluye la versión pedida y las 4 anteriores (la app muestra solo las que le
faltan al teléfono). Falla si la versión no tiene sección o si tiene 0 o más
de 5 viñetas: así "Qué hay de nuevo" nunca sale vacío ni genérico.
"""
import json
import re
import sys
from pathlib import Path

TITULO = re.compile(r"^##\s+v?(\d+\.\d+\.\d+)\b(.*)$")
MAX_CAMBIOS = 5
VERSIONES = 5


def clave(version):
    return tuple(int(p) for p in version.split("."))


def leer(ruta):
    secciones, actual = [], None
    for linea in Path(ruta).read_text(encoding="utf-8").splitlines():
        titulo = TITULO.match(linea.strip())
        if titulo:
            actual = {"version": titulo[1], "urgente": "(urgente)" in titulo[2].lower(), "cambios": []}
            secciones.append(actual)
        elif actual and linea.strip().startswith(("- ", "* ")):
            texto = linea.strip()[2:].strip()
            if texto:
                actual["cambios"].append(texto)
    return secciones


def main():
    if len(sys.argv) < 2:
        sys.exit("uso: novedades.py X.Y.Z [CHANGELOG.md]")
    version = sys.argv[1].lstrip("v")
    secciones = leer(sys.argv[2] if len(sys.argv) > 2 else "CHANGELOG.md")
    propia = next((s for s in secciones if s["version"] == version), None)
    if propia is None:
        sys.exit(f"❌ CHANGELOG.md no tiene la sección '## {version} — fecha'")
    if not 1 <= len(propia["cambios"]) <= MAX_CAMBIOS:
        sys.exit(f"❌ La versión {version} debe tener de 1 a {MAX_CAMBIOS} novedades (tiene {len(propia['cambios'])})")
    anteriores = sorted((s for s in secciones if clave(s["version"]) <= clave(version)), key=lambda s: clave(s["version"]), reverse=True)
    print(json.dumps({
        "version": version,
        "urgente": propia["urgente"],
        "novedades": [{"version": s["version"], "cambios": s["cambios"][:MAX_CAMBIOS]} for s in anteriores[:VERSIONES]],
    }, ensure_ascii=False))


if __name__ == "__main__":
    main()
