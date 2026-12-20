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

## Audio

- Cada `AudioSource` emulada admite 32 one-shots a la vez (`AudioStreamPolyphonic.polyphony`); a partir de ahí el disparo nuevo no suena. En Unity el límite es global (voces reales del proyecto) y se roba la voz de menor prioridad. En el juego no se llega a 32 disparos simultáneos en una fuente.
- `AudioSource.loop` manda sobre el ajuste del clip, como en Unity: el reproductor del clip usa una copia del stream con `loop` fijado (los datos de audio se comparten).
- El `AudioManager` usa `PROCESS_MODE_ALWAYS`: el audio sigue aunque el árbol esté en pausa, como en Unity con `Time.timeScale = 0`.

## Escena principal provisional

- `scenes/Arranque.tscn` es una escena vacía que hace de escena principal hasta que se porte `Logo` (la primera de la lista de compilación de Unity). El cambio que porte Logo debe poner `run/main_scene = res://scenes/Logo.tscn` y borrar `Arranque.tscn`.
- Desde `main-escena-y-niveles`, `Arranque` ya no está vacía: lee el último nivel cargado si hace falta, fija la pantalla de destino (`--pantalla=selector|editor|partida` tras `--` en la línea de órdenes) y carga `Main`. Es provisional, igual que `SceneManager`: mientras no exista la escena pedida (`Title`, `Ending10`, …), `SceneManager.LoadScene` avisa y carga `Arranque`, que vuelve a abrir `Main`. Ambos se revisan al portar `Logo` y `Title`.

## Escena de juego (Main)

- `scenes/Main.tscn` la genera `tools/construir_main.gd` a partir del volcado de `Main.unity`; los prefabs, `tools/construir_prefabs_main.gd`. Para cambiar la escena se cambia el generador y se vuelve a ejecutar, no se edita el `.tscn` a mano.
- Las celdas del grid miden 2 unidades de Unity (32 px); la cámara y las posiciones se dan en unidades de Unity (16 px).
- Grupo del jugador: Godot no deja quitar en una instancia un grupo heredado del prefab, así que `Player.tscn` no tiene grupo y cada instancia de Main pone el suyo (`Player` o `CoPlayer`).
- Luces: `LuzInfernal` solo afecta al fondo; `LuzCelestial` (inactiva al empezar) a fondo, terreno, rocas, escaleras, demonios, jugador y Default, no a las puertas. Son `PointLight2D` con `texture_scale` 2 y el desplazamiento de la textura del original.
- `KeyControlCanvas` usa tamaño de píxel constante (`CanvasScaler.gd`); en pantalla completa con bandas negras la escala puede diferir un poco de Unity.
- La fuente Arial integrada de Unity (texto de FPS) se sustituye por la fuente por defecto de Godot. El separador decimal de los FPS es siempre el punto; en Unity dependía de la cultura del sistema.
- No se portan: GodGoku (llega con el modo arcade), el lienzo de controles táctiles, la `Global Light 2D` (blanca, intensidad 1: con *Sprite-Lit* da lo mismo que sin luz), el EventSystem y la imagen `referencia_fondo` (inactiva). `FPSLimitter` y `CursorVisibility` son autoloads.
- Si las cortinas se destruyen con un cambio de escena mientras se mueven, la corrutina de `CurtainsManager` termina sin error; en Unity terminaba con una excepción por referencia destruida.
- Ayuda de controles: la spec del original describe la tecla `C` solo con segundo jugador (`PCControlsInfoTextBehaviour`), pero ninguna escena usa ese script. Se porta lo que se ve en el juego: el panel de `UIManager`, que en partida muestra siempre la tecla de pasar guadaña.
- `GameManager.time` hace de `Time.time` (tiempo de juego sumado en `process_frame`, antes de cualquier `_process`); `LevelManager.tiempo()` lo usa para los bloqueos de pulsaciones.
- `SceneManager.LoadScene` cambia de escena diferido, como Unity al final del fotograma: el código que sigue a la llamada aún ve la escena actual.
- `AudioSource.Stop` para siempre el reproductor de one-shots: al cerrar el juego los reproductores ya han salido del árbol (`playing` es false) y la reproducción polifónica quedaba en pausa en el AudioServer, con aviso de recursos sin liberar.
- Pruebas: `test_telon`, `test_selector` y `test_transiciones` necesitan `--fixed-fps 50` (delta exacto de 0,02 s); `test_capturas_main`, `test_cursor` y `test_pantalla` necesitan ventana. Las pruebas que abren Main usan su propia carpeta de datos (`user://tests/<nombre>`).
- Capturas de Main (`tests/test_capturas_main.gd`: niveles 1, 2, 100 y 200, selector y panel de teclas) revisadas por el usuario frente a la versión Unity: sin diferencias que corregir. La única diferencia encontrada antes de la revisión (UI del arcade visible fuera de ese modo) se corrigió portando `muestraUIArcade`.
