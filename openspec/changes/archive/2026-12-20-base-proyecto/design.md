# Design

## Context

- El proyecto Godot está vacío: 4.8, renderer GL Compatibility y un `project.godot` por defecto. No es un repositorio git.
- En Unity, el estado global vive en campos `static` (`GameManager`) y en singletons con `DontDestroyOnLoad` (`PersistenceManager`, `AudioManager`, `CursorVisibility`). Hay una copia del objeto en casi todas las escenas y sobrevive la primera que se carga. `I18n` es una clase estática con constructor estático. `PlayerPrefs` guarda idioma, nivel de usuario y escala de resolución.
- Los enums globales de C# están repartidos: `GameState`, `GamePlatform`, `GameLicense`, `PCControlsInfo` y `MenuItem` en `GameManager.cs`; `PlayerControlID` en `GameInputManager.cs`; `LevelRanking` y `LevelResolution` en `LevelManager.cs`. Las escenas guardan `MenuItem` como entero.
- Datos medidos en el original (inventario de la skill):
  - cámara ortográfica de tamaño 9 (Logo: 5); PPU 16 en el juego; `AspectUtility` fuerza 1.85:1;
  - `Fixed Timestep` 0,02 y `Maximum Allowed Timestep` 0,1;
  - pantalla completa en ventana; 173 de 181 texturas con filtro Point;
  - `Main.mixer` con 11 grupos bajo Master, solo efectos de atenuación;
  - la primera instancia de `AudioManager` (escena Logo) tiene asignados todos los clips;
  - la música del final arcade es `ArcadeEnding.mod`, un módulo tracker.
- Herramientas: la skill `unity2d-to-godot` (copia y conversión, ya probadas con este proyecto). En la máquina hay ffmpeg 9.1 con libopenmpt y Godot 4.8 en `D:\Dev\Godot\Godot_v4.8-stable_win64\`.

## Goals / Non-Goals

**Goals:**
- Un estado global y servicios que los scripts portados después puedan llamar con la misma forma que en C#: `GameManager.currentLevel`, `PersistenceManager.instance.CargarProgresoDeNiveles()`, `AudioManager.PlayRockHit()`, `I18n.Fields["clave"]`.
- Comprobaciones automáticas (headless) de lo que se puede comprobar sin escenas: formato de guardado, lectura de idiomas, nivel máximo y ejes de entrada.

**Non-Goals:**
- Cámaras de las escenas: solo se fija la convención de zoom; cada escena la aplica al portarse.
- Selector de resolución (`ResolutionSettings`): solo se reserva su preferencia.
- Diferenciar la versión Lite en la exportación (`licencia-y-export`): aquí solo se lee la licencia.

## Decisions

### D1. Estructura de carpetas espejo
- `res://assets/` = `Assets/` de Unity (lo crea `copy_assets.py`).
- `res://scripts/` = `Assets/Scripts/`, con un `.gd` por `.cs` y el mismo nombre de fichero.
- `res://scenes/` para escenas (`scenes/autoload/` para las de servicios).
- `res://.port/` para los metadatos de conversión e inventario, versionados en git.
- `res://tests/` para las comprobaciones headless.

Alternativa descartada: reorganizar a la manera de Godot. Rompe la trazabilidad fichero a fichero que exige el proyecto.

### D2. Nombres idénticos al C#
Clases, campos, métodos y valores de enum conservan el nombre exacto del original, incluidas las mayúsculas (`PlayLevelMusic`, `CargarProgresoDeNiveles`, `currentLevel`). GDScript lo admite. Se aparta de la guía de estilo de Godot (snake_case) a cambio de que cada llamada se pueda buscar igual en los dos proyectos.

### D3. Estático con `class_name` + `static var`, y autoload solo para el ciclo de vida
Los `static var` de GDScript duran toda la sesión, como los `static` de C#. Por eso:
- **`GameManager`:** `class_name GameManager extends Node` con todos los campos como `static var` y los métodos `static func`. El mismo script se registra como autoload con el nombre **`GameManagerSingleton`**, para tener `_ready` (el Awake: `debugMode`, `nivelMax`) y `_process` (el Update: quitar el control fuera de `InGame`). Godot no permite que un autoload se llame igual que un `class_name`, de ahí el sufijo.
- **`PersistenceManager`:** `class_name` con `static var instance` y métodos de instancia, como en C#. Autoload `PersistenceManagerSingleton`, que asigna `instance` en `_init`.
- **`AudioManager`:** `class_name` con métodos `static func` que usan `instance`. El autoload es la escena `scenes/autoload/AudioManager.tscn` (nombre `AudioManagerSingleton`), con los clips exportados y asignados como en Logo.
- **`I18n`:** `class_name I18n` con `static var Fields` y `static func _static_init()` (equivale al constructor estático) que llama a `LoadLanguage()`. No necesita autoload.

Así se cubre también el orden: los autoloads están listos antes que cualquier escena, como la primera instancia `DontDestroyOnLoad` de Unity. Los objetos `GameManager`/`PersistenceManager`/`AudioManager` de cada escena de Unity **no se portan** en las escenas.

Alternativa descartada: un autoload con el nombre de la clase (`GameManager`) sin `class_name`. Los enums no se podrían usar como tipos (`var s: GameManager.GameState`).

### D4. Enums globales en el script de su fichero de origen
Cada enum global de C# va en el `.gd` del fichero `.cs` donde está declarado, y se usa cualificado: `GameManager.MenuItem.ArcadeMode`, `GameInputManager.PlayerControlID.MainPlayer`, `LevelManager.LevelResolution.Resolved`. En este cambio se crean `GameInputManager.gd` y `LevelManager.gd` solo con sus enums; los completarán sus cambios. Las clases de datos de nivel superior (`GameDataSaved`, `LevelStatus`) tienen su propio fichero con `class_name`. Los valores y su orden se copian tal cual (spec `game-state`).

### D5. `PlayerPrefs` como clase estática sobre `ConfigFile`
`class_name PlayerPrefs` con `SetInt/GetInt/SetString/GetString/HasKey/DeleteKey/Save` y la misma semántica de valor por defecto. Por debajo usa `user://PlayerPrefs.cfg` y escribe en cada `Set*` (Unity guarda al salir; escribir siempre evita perder la preferencia si el juego se cierra mal). Las claves son las del original: `Language`, `CurrentUserLevel` y `ResolutionScaleIndex`. Los métodos son los que usa el C# (`HasKey`, `GetString`, `SetString`, `GetInt`, `SetInt`, `Save`) y `DeleteKey`.

Alternativa descartada: leer `PlayerPrefs` del registro de Windows. El formato es interno de Unity y la spec no lo pide.

### D6. Carpeta de datos de usuario
`application/config/use_custom_user_dir = true` y `custom_user_dir_name = "RuboFactory/CielitoLindo"`. En Windows queda `%APPDATA%\RuboFactory\CielitoLindo\` y en Linux `~/.local/share/RuboFactory/CielitoLindo/`, separada de la de Unity (`LocalLow`, `~/.config/unity3d`). Así las dos versiones conviven y la importación (spec `progress-persistence`) lee la de Unity sin tocarla. `application/config/name = "CielitoLindo"`, igual que `productName`.

### D7. Guardado JSON compatible
- **Estructura:** se construyen `Dictionary` con las claves en el orden de `JsonUtility` (`levelStatusArray`, `lastLevelLoaded`, `version`) y, en cada estado, `resolutionTime` como float y `levelRanking`/`levelState` como `int`. Se serializa con `JSON.stringify` sin sangría.
- **Lectura:** se pasa cada número por `int()`/`float()`, porque `JSON.parse_string` devuelve todos los números como float.
- **Escritura atómica:** se escribe `levelsStatusPC.json.tmp` y se renombra con `DirAccess.rename_absolute`. Si el renombrado falla con el destino existente, se borra y se renombra (mismo plan B que el C#). Cualquier fallo se registra con `push_warning` y no se propaga.
- **Importación:** si `user://levelsStatusPC.json` no existe, se busca el de Unity en `OS.get_environment("USERPROFILE")` (Windows) o `OS.get_environment("HOME")` (Linux) y se copia byte a byte.
- **Fichero antiguo:** la migración de `levelsStatus.dat` (BinaryFormatter) no se porta.

### D8. Audio: buses + `AudioSource` emulado
- **Buses:** `default_bus_layout.tres` con Master (−0,3976 dB) y los 11 buses con los dB del snapshot del mixer, con salida a Master.
- **Clase `AudioSource`:** se crea `class_name AudioSource extends Node`, un emulador mínimo con `clip`, `loop`, `pitch`, `Play()`, `PlayDelayed(t)`, `Stop()`, `PlayOneShot(clip, volumeScale = 1)` e `isPlaying`. Contiene dos `AudioStreamPlayer` en el mismo bus:
  - uno para `clip` (Play/Stop);
  - otro con `AudioStreamPolyphonic` para los one-shots, con `play_stream(clip, 0, linear_to_db(volumeScale))`.
- **Tono:** `pitch` cambia el `pitch_scale` de ambos players, y eso afecta también a los one-shots que ya suenan. Es lo mismo que hace `AudioSource.pitch` en Unity.
- **Fuentes:** `AudioManager` crea once `AudioSource` en `_ready`, como los `AddComponent<AudioSource>()` del Awake.
- **Aleatoriedad:** `Random.Range(int a, int b)` → `randi_range(a, b - 1)` y `Random.Range(float, float)` → `randf_range`.

Alternativa descartada: un `AudioStreamPlayer` con `max_polyphony`. No admite volumen por disparo (los `volumeScale` 0,25 y 0,7) ni separa el clip principal de los one-shots.

### D9. `ArcadeEnding.mod` → OGG
Se renderiza con `ffmpeg -i ArcadeEnding.mod -c:a libvorbis -q:a 6 ArcadeEnding.ogg` (libopenmpt) a `res://assets/Audio/Music/ArcadeEnding.ogg`, con `loop = true` en su import. El `.mod` se lee del proyecto Unity y el OGG se escribe en el proyecto Godot.

Alternativa descartada: una GDExtension de reproducción de trackers. Añade una dependencia nativa para una sola pista.

### D10. Pantalla
- **Viewport base:** 1332×720 (exactamente 1.85:1), stretch `canvas_items` y aspecto `keep`. Las bandas negras las pone el propio stretch, como `AspectUtility`. `canvas_items` dibuja a la resolución real de la pantalla, igual que Unity sin Pixel Perfect Camera.
- **Convención de cámara:** `Camera2D.zoom = 720 / (2 × orthographicSize × 16)`, es decir, 2,5 en las escenas de tamaño 9 y 4,5 en Logo. No se activa el snap a píxel, porque Unity tampoco lo hace.
- **Ventana:** `window/size/mode = 3` (pantalla completa sin bordes, la equivalente a FullScreenWindow). Al lanzar el juego desde el editor (etiqueta `editor_runtime`), el autoload `VentanaDesarrollo` (sin equivalente en Unity) lo pasa a ventana de 1332×720 centrada para probar. Godot 4.8 no aplica las *overrides* `.editor`/`.editor_runtime` a este ajuste (comprobado), y por eso se hace en ejecución.
- **Texturas:** `default_texture_filter = Nearest`. Las 7 texturas "por defecto" del informe se revisan una a una.
- **Física:** `physics_ticks_per_second = 50`, `max_physics_steps_per_frame = 5` y gravedad `9,81 × 16 = 156,96` px/s².
- **Capas:** las capas 2D con nombre en la posición Unity + 1 (Platforms 9, Ladders 10, Demons 11, Rocks 12, Terrain 13, Player 14…).
- **`FPSLimitter`:** se porta como autoload, que aplica su `Start` una vez al arrancar. En Unity se ejecuta en Logo y en Main con los mismos valores (`tweakEnabled` apagado), así que el efecto es el mismo. Si `DisplayServer.screen_get_refresh_rate()` devuelve −1, se trata como "desconocido" (sin V-Sync y con `max_fps` 60), igual que `hz > 0` en el C#.
- **`CursorVisibility`:** se porta como autoload con el mismo contador de 60 fotogramas. Locked + invisible → `MOUSE_MODE_CAPTURED`; None + visible → `MOUSE_MODE_VISIBLE`.

### D11. Entrada
- **Acciones:** se crea una acción del InputMap por cada tecla del original, con el nombre del `KeyCode` (`LeftArrow`, `Return`, `KeypadEnter`, `Escape`, `Space`, `C`, `R`, `Q`, `G`, `Z`, `X`, `D`…). Así `Input.GetKeyDown(KeyCode.R)` pasa a ser `Input.is_action_just_pressed("R")`. Además, `Fire1` (Ctrl izquierdo + botón 0).
- **Ejes:** se añaden las acciones `Horizontal-`/`Horizontal+`/`Vertical-`/`Vertical+` (flechas y WASD) y el autoload `UnityInput`, con `static func GetAxis(nombre)`. Ese autoload actualiza los ejes en `_process` con `process_priority` mínima, para ir antes que el resto, como Unity actualiza la entrada antes de `Update`.
- **Reglas del InputManager de Unity:** sensibilidad 3, gravedad 3 y *snap* para el teclado. Para el stick, valor crudo con zona muerta 0,19. El eje final es la fuente de mayor valor absoluto, como Unity con ejes del mismo nombre.

### D12. Comprobaciones
Scripts `extends SceneTree` en `res://tests/`, ejecutados con `--headless --script`. Cada uno sale con código 1 si falla:
- **Persistencia:** ida y vuelta del formato, lectura de un fichero con el formato de Unity, fichero dañado, fichero corto e importación.
- **Idiomas:** las mismas claves en los cinco ficheros, sin repetidas, y la regla del primer `=`.
- **Nivel máximo:** comparado con el que calcula un script Python sobre el CSV del original.
- **Ejes:** simulando la entrada con `Input.parse_input_event`.

## Risks / Trade-offs

- [Al lanzar desde el editor, la ventana arranca a pantalla completa y cambia a ventana en el primer fotograma] → Solo afecta al desarrollo; las exportaciones no tienen la etiqueta `editor_runtime`.
- [`rename_absolute` sobre un fichero existente puede fallar en Windows] → Plan B de borrar y renombrar (D7); probado en el test de persistencia.
- [El render de libopenmpt puede diferir un poco del reproductor tracker de Unity (interpolación, punto de bucle)] → Comparar a oído el final arcade; ajustar `-filter`/interpolación de ffmpeg si se nota.
- [Los `static var` no se reinician al recargar scripts en caliente desde el editor] → Solo afecta al desarrollo; reiniciar la ejecución.
- [Las mayúsculas de D2 generan avisos de estilo en algunos editores] → Aceptado; la trazabilidad tiene prioridad.
- [`_static_init` de `I18n` se ejecuta al cargar la clase, antes de que exista el árbol] → Solo usa `PlayerPrefs`, `FileAccess` y `OS`, que no necesitan árbol.
