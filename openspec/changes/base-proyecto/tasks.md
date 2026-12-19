# Tasks

Notas: `<U>` = `D:\Dev\Unity\Unity Projects\CielitoLindo27PC` (solo lectura), `<G>` = este proyecto, `<GD>` = `D:\Dev\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe`, `<SK>` = `.claude/skills/unity2d-to-godot/scripts`.

## 1. Repositorio y estructura

- [x] 1.1 Inicializar git en `<G>` (rama `main`), añadir `*.tmp` y `/.port/tmp/` al `.gitignore` existente y hacer un primer commit con el estado actual; verificar con `git status` limpio y `git log` con un commit
- [x] 1.2 Crear las carpetas `scripts/`, `scripts/I18n/`, `scripts/DTOs/`, `scenes/autoload/`, `tests/` y `.port/` (D1); verificar que existen
- [x] 1.3 Ejecutar `python -I <SK>/inventory.py <U> <G>/.port/inventario`; verificar que existen `inventory.md`, `port-checklist.md` y `guid_index.json`, y que el proyecto Unity no tiene ficheros modificados (fecha de modificación de `<U>/Assets` sin cambios)

## 2. Ajustes del proyecto (spec `display`, D6, D10)

- [x] 2.1 En `project.godot`: `config/name="CielitoLindo"`, `use_custom_user_dir=true`, `custom_user_dir_name="RuboFactory/CielitoLindo"`; verificar con un script headless que `OS.get_user_data_dir()` termina en `RuboFactory/CielitoLindo`
- [x] 2.2 Ventana: viewport 1332×720, stretch `canvas_items`, aspecto `keep`, `window/size/mode=3` y `window/size/mode.editor=0`; verificar ejecutando desde el editor (ventana 1332×720) y la exportación de depuración o `--fullscreen`, con bandas negras al redimensionar a 16:9 y 21:9 (escenarios de `display`)
- [x] 2.3 Render y física: `default_texture_filter` Nearest, `physics_ticks_per_second=50`, `max_physics_steps_per_frame=5`, gravedad 156,96, nombres de capas 2D en la posición Unity + 1 (D10); verificar leyendo los valores con `ProjectSettings.get_setting` en un script headless
- [x] 2.4 Portar `FPSLimitter.cs` → `scripts/FPSLimitter.gd` como autoload `FPSLimitter` (D10, V-Sync si ≤75 Hz, si no 60 FPS máx.); verificar que en este monitor queda el modo esperado imprimiendo `DisplayServer.window_get_vsync_mode()` y `Engine.max_fps`
- [x] 2.5 Portar `CursorVisibility.cs` → `scripts/CursorVisibility.gd` como autoload (contador de 60 fotogramas, `MOUSE_MODE_CAPTURED`/`VISIBLE` según `GameManager.currentGameState`); verificar con un test headless que cambiar el estado a `InLevelEditor` deja el modo `VISIBLE` antes de 61 fotogramas y al volver a `InTitle`, `CAPTURED`

## 3. Entrada (spec `input-bindings`, D11)

- [x] 3.1 Crear en el InputMap las acciones con nombre de `KeyCode` (`LeftArrow`, `RightArrow`, `UpArrow`, `DownArrow`, `Return`, `KeypadEnter`, `Escape`, `Space`, `C`, `R`, `Q`, `G`, `Z`, `X`, `D`), `Fire1` (Ctrl izquierdo + botón 0 del mando) y `Horizontal-`/`Horizontal+`/`Vertical-`/`Vertical+` (flechas + A/D, S/W); verificar que `InputMap.get_actions()` las contiene con esos eventos
- [x] 3.2 Implementar `scripts/UnityInput.gd` (autoload, `process_priority` mínima) con `GetAxis("Horizontal"|"Vertical")`: sensibilidad 3, gravedad 3, snap, zona muerta del stick 0,19 y máximo absoluto entre fuentes; verificar con `tests/test_ejes.gd` los tres escenarios de `Ejes de dirección`

## 4. Recursos (D9)

- [x] 4.1 Ejecutar `copy_assets.py <U> <G> --exclude "Addons/TextMesh Pro/*"` y después `<GD> --headless --path <G> --import`; verificar que no hay errores de importación y que `.port/sprites.json` y `.port/asset_map.json` existen
- [x] 4.2 Revisar las 7 texturas con filtro "por defecto" del informe y fijar filtro lineal en las que en Unity eran Bilinear; anotar la lista en `.port/notas.md`
- [x] 4.3 Ajustar el import de las fuentes según su `fontRenderingMode` de Unity: `ELRIOTT2.TTF` suavizada; `VCR_OSD_MONO_1.001.ttf` sin antialiasing ni hinting suave (Hinted Raster); verificar abriendo cada fuente en el editor y mirando su `.import`
- [x] 4.4 Convertir `<U>/Assets/Audio/Music/ArcadeEnding.mod` con `ffmpeg -i ... -c:a libvorbis -q:a 6 <G>/assets/Audio/Music/ArcadeEnding.ogg` y activar `loop` en su import; verificar que Godot lo importa y que su duración es la del módulo (comparar con `ffprobe` del `.mod`)
- [x] 4.5 Activar `loop` en el import de las músicas (título, nivel, editor y game over); verificar en los `.import` que `loop=true`
- [x] 4.6 Ejecutar `convert_anims.py <U> <G> --index .port/inventario/guid_index.json --report .port/animaciones.md` y `validate_resources.gd -- res://assets`; verificar «0 errores» y 32 `.tres` de animación y 17 `_lib.tres`
- [x] 4.7 Verificar que `res://assets/Resources/I18n/*.txt` son idénticos byte a byte a los del original (hash) y que los `.csv` tienen `importer="keep"`

## 5. GameManager y enums (spec `game-state`, D3, D4)

- [x] 5.1 Crear `scripts/GameInputManager.gd` (`class_name GameInputManager`) solo con `enum PlayerControlID` y `scripts/LevelManager.gd` (`class_name LevelManager`) solo con `LevelRanking` y `LevelResolution`, con los mismos valores; verificar en `tests/test_game_state.gd` los valores numéricos
- [x] 5.2 Portar `GameManager.cs` → `scripts/GameManager.gd` (`class_name GameManager`, enums, `static var` con valores iniciales, `swapPlayerControlID`, `setPlayerControlIDToMainPlayer`, `setPlayerControlIDToNoControl`, `GetPlayerControlID`, `InGameCanvasEnabled` sobre el grupo `InGameCanvas`); omitir `MobileInputCanvasEnabled` (táctil, deja un aviso); verificar en `tests/test_game_state.gd` los valores iniciales y `MenuItem.ArcadeMode == 18`, `Options_Resolution == 20`
- [x] 5.3 Implementar el Awake/Update en el autoload `GameManagerSingleton`: `debugMode = OS.is_debug_build()`, `nivelMax = calculateNivelMax()` (licencia Free si `OS.has_feature("cielito_lite")` → 50) y quitar el control fuera de `InGame` en `_process`; verificar que `nivelMax` coincide con el que calcula un script Python sobre `<U>/Assets/Resources/NivelesPC.csv` (líneas cuya primera columna es entero)

## 6. Persistencia (spec `progress-persistence`, D5, D7)

- [x] 6.1 Implementar `scripts/PlayerPrefs.gd` (`class_name PlayerPrefs` sobre `user://PlayerPrefs.cfg`); verificar en `tests/test_playerprefs.gd` que un valor sobrevive a recargar el `ConfigFile` y que `GetInt` con valor por defecto funciona sin clave
- [x] 6.2 Crear `scripts/LevelStatus.gd` y `scripts/GameDataSaved.gd` con sus campos y valores por defecto (`-1.0`, `NotRanked`, `NotPlayed`, `version = 1`) y conversión desde/hacia `Dictionary`; verificar en el test de persistencia la ida y vuelta de un estado
- [x] 6.3 Portar `PersistenceManager.cs` → `scripts/PersistenceManager.gd` (autoload `PersistenceManagerSingleton`, `instance`): `GuardarProgresoDeNiveles` con temporal + renombrado y plan B, `CargarProgresoDeNiveles` con `Normalizar`, `BorraProgresoDeNiveles`, `primerNivelNoCompletado`, `numeroDeNivelesCompletados`, `ultimoNivelCargado`; sin la migración `.dat`. Verificar con `tests/test_persistencia.gd` los escenarios de vacío, dañado, corto, nivel pendiente, consultas y borrado
- [x] 6.4 Implementar la importación del progreso de Unity (rutas de Windows y Linux) en la primera carga; verificar con el test usando una carpeta Unity simulada en `user://test_unity/` (la ruta se inyecta en el test) que se copia cuando no hay progreso propio y no se copia cuando sí lo hay, y que el origen no cambia
- [x] 6.5 Verificar la compatibilidad de formato: el test lee un JSON con la estructura exacta de `JsonUtility` (con `resolutionTime` como `-1.0` y enums enteros) y comprueba que el fichero que escribe el port tiene 300 estados, enteros sin decimales en `levelRanking`, `levelState`, `lastLevelLoaded` y `version`, y las claves en el mismo orden

## 7. Idiomas (spec `localization`)

- [x] 7.1 Portar `I18n.cs` → `scripts/I18n/I18n.gd` (`class_name I18n`, `_static_init`, `LoadLanguage`, `GetLanguage`, `Get2LetterISOCodeFromSystemLanguage` sobre `OS.get_locale_language()`, respaldo a `en`, separador en el primer `=`, `#`, `\n`, CRLF); verificar con `tests/test_i18n.gd` los escenarios de formato, preferencia guardada, sistema sin fichero y recarga
- [x] 7.2 Verificar con `tests/test_i18n.gd` que los cinco ficheros tienen el mismo conjunto de claves y ninguna repetida (si el original tiene diferencias, listarlas en `.port/notas.md` sin modificar los ficheros)

## 8. Audio (spec `audio`, D8)

- [ ] 8.1 Crear `default_bus_layout.tres` con Master −0,3976 dB y Music −16,8181, Logo −6,5566, Rock −0,3976 y el resto a 0 dB, todos con salida a Master; verificar con `AudioServer.get_bus_volume_db` en un script headless
- [ ] 8.2 Implementar `scripts/AudioSource.gd` (emulador de D8: `clip`, `loop`, `pitch`, `outputBus`, `Play`, `PlayDelayed`, `Stop`, `PlayOneShot(clip, volumeScale)`); verificar con `tests/test_audio.gd` que dos `PlayOneShot` seguidos quedan sonando a la vez, que `Play` reinicia el clip y que `PlayDelayed(0.5)` no suena antes de 0,5 s
- [ ] 8.3 Portar `AudioManager.cs` → `scripts/AudioManager.gd` con todos sus métodos estáticos, tonos aleatorios y escalas de volumen del original, y crear `scenes/autoload/AudioManager.tscn` (autoload `AudioManagerSingleton`) con los clips asignados como en la escena Logo (`dump_asset.py` de Logo) y `ArcadeEnding.ogg`; verificar con `validate_resources.gd -- res://scenes` y con el test que cada `Play*` lanza el clip esperado en el bus esperado con el tono dentro de rango
- [ ] 8.4 Verificar a oído, en una escena de prueba temporal que llama a cada `Play*` con una tecla, que volúmenes, tonos y bucles suenan como en Unity (comparando con el juego original); borrar la escena de prueba después

## 9. Integración

- [ ] 9.1 Registrar los autoloads en este orden: `GameManagerSingleton`, `PersistenceManagerSingleton`, `AudioManagerSingleton`, `UnityInput`, `FPSLimitter`, `CursorVisibility`; verificar que el proyecto arranca sin errores (`<GD> --headless --path <G> --quit-after 120` sin errores en la salida) y que el MCP de Godot ejecuta el proyecto y devuelve su salida
- [ ] 9.2 Ejecutar todos los `tests/*.gd` en headless y verificar código de salida 0 en todos
- [ ] 9.3 Marcar en `.port/inventario/port-checklist.md` los scripts portados (`GameManager`, `PersistenceManager`, `AudioManager`, `I18n`, `FPSLimitter`, `CursorVisibility`) y hacer commit

## Workflow follow-up

- Revisar con el usuario y archivar el cambio (`openspec archive base-proyecto`) cuando las tareas estén hechas.
- Siguiente cambio previsto: `formato-niveles`.
