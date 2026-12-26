#!/usr/bin/env python3
"""Genera Acuse/Recursos/empresas.json y empresas.meta.json a partir de datenanfragen/data.

Uso (reproducible):

    git clone https://github.com/datenanfragen/data /tmp/dr/data
    git -C /tmp/dr/data checkout 1b73fe464cc294b499f279d00f303cf3f8634f76
    python3 herramientas/importar_empresas.py /tmp/dr/data

Los datos de origen son CC0 1.0 (LICENCIAS/CC0-datenanfragen.txt). Se descartan las fichas
marcadas `nsfw` y los campos que la app no usa (teléfono, fax, PGP, plantillas propias,
comentarios). El resultado es determinista: mismas fichas, mismo orden, mismo JSON. La fecha
`generado` es la del commit de origen, no la del día en que se ejecuta el script.

Formato de salida: una lista de objetos con claves de una letra (ver CLAVES) para que el
fichero pese poco; `Empresa.swift` las traduce.
"""
import json
import subprocess
import sys
from pathlib import Path

COMMIT_FIJADO = "1b73fe464cc294b499f279d00f303cf3f8634f76"

# Correos que son de una persona (nombre o apellidos), no un buzón de privacidad: no se
# reparten dentro de una app. La ficha se queda con su dirección postal. Repasados el 26/12/2026.
CORREOS_PERSONALES = {
    "acnw3", "antec-servicepool", "bv-bestseller-verlag", "cyberhealth-gmbh", "dlrg-de",
    "drkrug-nuernberg", "elitenetzwerk-bayern", "erzbistum-bamberg", "fax",
    "kirchenkreis-altholstein", "many-electronics-gmbh", "schnelltestberlin",
    "werde-lebensretter-ug", "wws-security",
}
# Fichas que se quitan enteras: su único contacto es una persona y un domicilio que parece particular.
FICHAS_FUERA = {"inthestyle"}

CLAVES = {
    "slug": "s",
    "nombre": "n",
    "direccion": "a",
    "correo": "e",
    "web": "w",
    "formulario": "f",
    "paises": "p",
    "categorias": "c",
    "marcas": "m",
    "canalSugerido": "t",  # e = correo, f = formulario, l = postal
    "necesitaID": "i",  # solo si es verdadero
    "camposRequeridos": "r",  # lista de [desc, tipo, opcional(0|1)]
    "idiomaSolicitud": "l",
    "calidad": "q",  # v = verified, t = tested, s = scraped
    "fuentes": "u",
}
CANAL = {"email": "e", "webform": "f", "letter": "l"}
CALIDAD = {"verified": "v", "tested": "t", "scraped": "s"}
TIPOS = {"name", "email", "address", "input", "birthdate", "textarea"}


def limpia(texto):
    return "\n".join(linea.strip() for linea in str(texto).strip().splitlines() if linea.strip())


def convertir(ficha):
    salida = {
        "s": ficha["slug"],
        "n": limpia(ficha["name"]).replace("\n", " "),
        "a": limpia(ficha.get("address", "")),
        "p": sorted(set(ficha.get("relevant-countries", []))),
        "q": CALIDAD.get(ficha.get("quality"), "s"),
    }
    correo = str(ficha.get("email", "")).strip()
    if correo and "@" in correo and " " not in correo:
        salida["e"] = correo
    for origen, clave in (("web", "w"), ("webform", "f")):
        valor = str(ficha.get(origen, "")).strip()
        if valor.startswith("https://") or valor.startswith("http://"):
            salida[clave] = valor
    if ficha.get("categories"):
        salida["c"] = list(ficha["categories"])
    if ficha.get("runs"):
        salida["m"] = [limpia(m).replace("\n", " ") for m in ficha["runs"] if str(m).strip()]
    canal = CANAL.get(ficha.get("suggested-transport-medium"))
    if canal:
        salida["t"] = canal
    if ficha.get("needs-id-document") is True:
        salida["i"] = True
    campos = []
    for campo in ficha.get("required-elements", []):
        tipo = campo.get("type") if campo.get("type") in TIPOS else "input"
        campos.append([limpia(campo.get("desc", "")), tipo, 1 if campo.get("optional") else 0])
    if campos:
        salida["r"] = campos
    if ficha.get("request-language"):
        salida["l"] = ficha["request-language"]
    # Las fuentes que son discusiones del propio repo de datos no sirven al usuario.
    fuentes = [
        f for f in ficha.get("sources", [])
        if isinstance(f, str) and f.startswith("http") and "github.com/datenanfragen" not in f
    ]
    if fuentes:
        salida["u"] = fuentes[:3]
    return salida


def main():
    if len(sys.argv) != 2:
        sys.exit("uso: importar_empresas.py <ruta al clon de datenanfragen/data>")
    origen = Path(sys.argv[1])
    raiz = Path(__file__).resolve().parent.parent
    destino = raiz / "Acuse" / "Recursos"

    commit = subprocess.run(
        ["git", "-C", str(origen), "rev-parse", "HEAD"], capture_output=True, text=True, check=True
    ).stdout.strip()
    if commit != COMMIT_FIJADO:
        sys.exit(f"el clon está en {commit}, se esperaba {COMMIT_FIJADO}")
    fecha_commit = subprocess.run(
        ["git", "-C", str(origen), "log", "-1", "--format=%cs"], capture_output=True, text=True, check=True
    ).stdout.strip()

    empresas, descartadas_nsfw, sin_contacto = [], 0, 0
    for ruta in sorted((origen / "companies").glob("*.json")):
        ficha = json.loads(ruta.read_text(encoding="utf-8"))
        if ficha.get("nsfw") is True:
            descartadas_nsfw += 1
            continue
        if ficha["slug"] in FICHAS_FUERA:
            continue
        empresa = convertir(ficha)
        if empresa["s"] in CORREOS_PERSONALES:
            empresa.pop("e")
            empresa.pop("t", None)
            # «℅ Nombre Apellido» también es una persona.
            empresa["a"] = "\n".join(l for l in empresa["a"].splitlines() if not l.startswith("℅"))
        if not (empresa.get("e") or empresa.get("f") or empresa["a"]):
            sin_contacto += 1
            continue
        empresas.append(empresa)

    slugs = [e["s"] for e in empresas]
    if len(slugs) != len(set(slugs)):
        sys.exit("hay slugs repetidos")

    (destino / "empresas.json").write_text(
        json.dumps(empresas, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8"
    )
    meta = {
        "commit": commit,
        "fechaCommit": fecha_commit,
        "generado": fecha_commit,
        "total": len(empresas),
        "origen": "https://github.com/datenanfragen/data",
        "licencia": "CC0-1.0",
    }
    (destino / "empresas.meta.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"{len(empresas)} fichas; {descartadas_nsfw} nsfw descartadas; {sin_contacto} sin contacto")


if __name__ == "__main__":
    main()
