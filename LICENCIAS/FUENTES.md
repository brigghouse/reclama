# Fuentes empaquetadas en Acuse

Origen: repositorio `google/fonts` en GitHub, commit `ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9`
(descargadas el 25/12/2026). Los ficheros se usan sin modificar; solo se ha cambiado el nombre de
fichero de las dos variables de Newsreader para evitar corchetes y comas en la compilación
(renombrar el fichero no altera la fuente ni su nombre interno).

| Fichero en `Acuse/Recursos/Fuentes/` | Origen en google/fonts | Nombre PostScript | SHA-256 |
|---|---|---|---|
| `Newsreader-VF.ttf` | `ofl/newsreader/Newsreader[opsz,wght].ttf` | `Newsreader16pt-Regular` (ejes `wght` 200–800, `opsz` 6–72) | `8a08d13f8a6c0d51be379a60af84f945f65369a67e509ee3c3bdcc421254d7c1` |
| `Newsreader-Italic-VF.ttf` | `ofl/newsreader/Newsreader-Italic[opsz,wght].ttf` | `Newsreader16pt-Italic` (mismos ejes) | `796668611f80b64d5adf182fde3b6f29ed83b4e7cbec7b96937e84ac01364792` |
| `IBMPlexMono-Regular.ttf` | `ofl/ibmplexmono/IBMPlexMono-Regular.ttf` | `IBMPlexMono-Regular` | `6a3412f058c7d8dfd9170c41e85ade48e5156ecb89356110ca57a0a27734af46` |
| `IBMPlexMono-Medium.ttf` | `ofl/ibmplexmono/IBMPlexMono-Medium.ttf` | `IBMPlexMono-Medium` | `a9b4c49bb299e05b5f6c481e7fb5e78943d2793249a0c8874ab574a2d1ea6755` |

Licencias (copiadas de las mismas carpetas, mismo commit):

- `OFL-Newsreader.txt`: SIL Open Font License 1.1. «Copyright 2020 The Newsreader Project Authors
  (http://github.com/productiontype/Newsreader)».
- `OFL-IBMPlexMono.txt`: SIL Open Font License 1.1. «Copyright © 2017 IBM Corp. with Reserved Font
  Name "Plex"».

Los nombres PostScript y los ejes se leyeron de los ficheros con fontTools. Los dos textos de
licencia se muestran en la app en Ajustes › Licencias.
