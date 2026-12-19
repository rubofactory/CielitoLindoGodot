# Notas del port

Decisiones y hallazgos que afectan a cambios posteriores. Ver también `openspec/changes/*/design.md`.

## Texturas con filtro bilineal en Unity (tarea base-proyecto 4.2)

El proyecto usa `default_texture_filter = Nearest`. Estas texturas tienen `filterMode: -1` (por defecto = Bilinear)
en Unity, así que el nodo que las dibuje debe tener `texture_filter = TEXTURE_FILTER_LINEAR`:

| Textura | Tamaño | Uso probable |
|---|---|---|
| `assets/References/referencia_fondo.png` | 1500×1200 | imagen de referencia, inactiva en Main |
| `assets/Sprites/Dead/deadBN.png` | 32×44 | Muerte (blanco y negro) |
| `assets/Sprites/Dead/deadIcon.png` | 44×44 | icono de la Muerte |
| `assets/Sprites/Dead/deadWalking01.png` | 32×44 | Muerte caminando (fotograma suelto) |
| `assets/Sprites/FondoCalaveras.png` | 557×292 | fondo de calaveras |
| `assets/Sprites/Logo/logo.png` | 745×762 | logo |
| `assets/UI/Sprites/DPad Background.png` | 369×183 | controles táctiles (no se portan) |

## Textos (I18n)

- Los cinco ficheros (`en`, `es`, `fr`, `it`, `pt`) tienen las mismas 58 claves y ninguna repetida (`tests/test_i18n.gd`); no hay diferencias que anotar.
- Los `.txt` no son recursos importados: Godot no los mete en la exportación por defecto. En el cambio `licencia-y-export` hay que añadir `assets/Resources/I18n/*.txt` (y los `.csv` de niveles, que usan el importador `keep`) a los filtros de inclusión de los presets.
- `\n` en un valor se convierte en `"\n"`, no en `Environment.NewLine` (`"\r\n"` en Windows), porque los `Label` de Godot muestran el `\r`.
