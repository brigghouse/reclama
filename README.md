# Acuse

App de iPhone que redacta solicitudes de protección de datos (RGPD y UK GDPR: acceso,
rectificación, supresión y oposición), las registra con número y fecha y avisa cuando vence
el plazo de respuesta. **Tú envías** la carta desde tu propio correo: la app no envía nada,
no tiene cuentas ni servidores y no abre conexiones de red.

No es asesoramiento jurídico. Las fechas que calcula son orientativas.

El repositorio se llama `reclama` (nombre provisional del proyecto); la app se llama Acuse
(`com.brighouse.acuse`).

## Estado

En desarrollo. La app crea solicitudes (acceso, rectificación, supresión y oposición), propone
el destinatario, redacta la carta en español o inglés, lleva el registro y calcula plazos
orientativos. Faltan la exportación y la importación desde Ajustes.

## Estructura

```
project.yml          Definición del proyecto (XcodeGen). El .xcodeproj no se guarda en git.
Nucleo/              Paquete AcuseNucleo: plazos, plantillas, empresas, registro, copia (se prueba en Linux)
Acuse/
  App/               Punto de entrada y raíz con las pestañas
  Servicios/         Correo, PDF, avisos locales
  Pantallas/         Una carpeta por pantalla
  Diseno/            Tokens y componentes de interfaz (código Swift)
  Recursos/          Localizable.xcstrings (es/en), PrivacyInfo.xcprivacy, Assets.xcassets
AcuseTests/          Pruebas unitarias
AcuseUITests/        Pruebas de interfaz
herramientas/        Scripts de datos
LICENCIAS/           Licencias de terceros
Diseno/              Material del diseñador (no se compila)
.github/workflows/   ci.yml e iphone-lab.yml
```

## Compilar

Requisitos: Xcode 26 y [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodegen generate
xcodebuild test -project Acuse.xcodeproj -scheme Acuse \
  -destination 'platform=iOS Simulator,name=iPhone 13'
```

No hace falta Mac para contribuir: el flujo `ci` de GitHub Actions genera el proyecto, lo
compila para el simulador en `macos-26` y pasa las pruebas unitarias y de interfaz en cada
push a `main` (o a mano desde la pestaña Actions). El flujo `iphone-lab` abre la app en un
simulador para verla desde el navegador; solo se lanza a mano.

## Datos de empresas

`empresas.json` sale de [datenanfragen/data](https://github.com/datenanfragen/data) (CC0 1.0), en
un commit fijado, con `herramientas/importar_empresas.py`. `empresas-propias.json` es un
suplemento propio de España y Reino Unido: cada canal se ha leído en la política de privacidad
oficial, cuya URL y fecha van en la ficha (`herramientas/validar_propias.py --en-linea`).

## Privacidad

Sin red, sin analítica, sin SDK de terceros. Los datos se guardan solo en el iPhone.
`Acuse/Recursos/PrivacyInfo.xcprivacy` declara que no se recoge ningún dato ni se rastrea.

## Licencia

El código es MIT (`LICENSE`). Lo que no es código propio conserva su licencia:

| Qué | Licencia | Texto |
|---|---|---|
| `Acuse/Recursos/empresas.json`, derivado de [datenanfragen/data](https://github.com/datenanfragen/data) (Datenanfragen.de e. V.) | CC0 1.0 | `LICENCIAS/CC0-datenanfragen.txt` |
| Tipografía Newsreader | SIL OFL 1.1 | `LICENCIAS/OFL-Newsreader.txt` |
| Tipografía IBM Plex Mono | SIL OFL 1.1 | `LICENCIAS/OFL-IBMPlexMono.txt` |
