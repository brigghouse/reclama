#!/usr/bin/env python3
"""Comprueba Acuse/Recursos/empresas-propias.json, el suplemento de España y Reino Unido.

    python3 herramientas/validar_propias.py             # esquema, sin red (lo ejecuta el CI)
    python3 herramientas/validar_propias.py --en-linea  # además vuelve a leer cada política con curl

Regla del suplemento: el canal (correo o formulario) se ha leído en la política de privacidad
del dominio oficial de la empresa. `u` guarda esa URL y `v` la fecha de lectura. Una ficha cuya
política no se puede leer no entra. Claves de una letra: ver importar_empresas.py.
"""
import datetime
import html
import json
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import urlparse

RECURSOS = Path(__file__).resolve().parent.parent / "Acuse" / "Recursos"
PERMITIDAS = set("sneawfpmtiquov")
OBLIGATORIAS = set("snapwquov")
CORREO = re.compile(r"^[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$")
SEGUNDO_NIVEL = {"co.uk", "org.uk", "gov.uk", "com.es", "org.es"}


def dominio(url):
    partes = (urlparse(url).hostname or "").split(".")
    n = 3 if ".".join(partes[-2:]) in SEGUNDO_NIVEL else 2
    return ".".join(partes[-n:])


def revisar(fichas, slugs_origen):
    fallos, vistos = [], set()
    for f in fichas:
        s = f.get("s", "?")

        def mal(texto):
            fallos.append(f"{s}: {texto}")

        if set(f) - PERMITIDAS or OBLIGATORIAS - set(f):
            mal(f"claves: sobran {set(f) - PERMITIDAS}, faltan {OBLIGATORIAS - set(f)}")
            continue
        if s in vistos or s in slugs_origen:
            mal("slug repetido")
        vistos.add(s)
        if not re.fullmatch(r"[a-z0-9-]+", s):
            mal("slug no válido")
        if f["o"] != "p" or f["q"] != "v" or f["p"] not in (["es"], ["gb"]):
            mal("origen, calidad o país")
        if not f["n"].strip():
            mal("sin nombre")
        if not (f.get("e") or f.get("f")):
            mal("sin correo ni formulario")
        if f.get("e") and not CORREO.match(f["e"]):
            mal("correo no válido")
        if not f["u"] or any(not u.startswith("https://") for u in f["u"]):
            mal("fuentes")
        elif any(dominio(u) != dominio(f["w"]) for u in f["u"]):
            mal(f"la fuente no está en el dominio oficial {dominio(f['w'])}")
        try:
            if datetime.date.fromisoformat(f["v"]) > datetime.date.today() + datetime.timedelta(days=1):
                mal("fecha futura")
        except ValueError:
            mal("fecha no válida")
    return fallos


def leer(url):
    """Texto de la página si responde 200; None si no se puede leer. Curl sin disfraces."""
    r = subprocess.run(
        ["curl", "-sL", "--compressed", "--max-time", "30", "-w", "\n%{http_code}", url],
        capture_output=True,
    )
    cuerpo, _, codigo = r.stdout.rpartition(b"\n")
    if codigo != b"200":
        return None
    if cuerpo.startswith(b"%PDF"):
        return subprocess.run(["pdftotext", "-", "-"], input=cuerpo, capture_output=True).stdout.decode("utf-8", "replace")
    return html.unescape(cuerpo.decode("utf-8", "replace"))


def main():
    fichas = json.loads((RECURSOS / "empresas-propias.json").read_text(encoding="utf-8"))
    origen = {e["s"] for e in json.loads((RECURSOS / "empresas.json").read_text(encoding="utf-8"))}
    fallos = revisar(fichas, origen)
    if "--en-linea" in sys.argv:
        for f in fichas:
            texto = leer(f["u"][0])
            canal = f.get("e") or f["f"]
            if texto is None:
                fallos.append(f"{f['s']}: no se puede leer {f['u'][0]}")
            elif canal.lower() not in texto.lower():
                fallos.append(f"{f['s']}: {canal} ya no aparece en {f['u'][0]}")
    for fallo in fallos:
        print("FALLO", fallo)
    es = sum(f["p"] == ["es"] for f in fichas)
    print(f"{len(fichas)} fichas ({es} de España, {len(fichas) - es} de Reino Unido), {len(fallos)} fallos")
    sys.exit(1 if fallos else 0)


if __name__ == "__main__":
    main()
