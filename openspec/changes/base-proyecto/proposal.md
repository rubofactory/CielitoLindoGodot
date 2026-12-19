# Proposal

## Why

El proyecto Godot está vacío. Antes de portar escenas o jugabilidad hacen falta los cimientos que todo lo demás usa: la configuración de ventana, imagen, entrada y física equivalente a la de Unity; los recursos del juego importados; y los cuatro servicios globales que en Unity viven como singletons persistentes o estáticos (`GameManager`, `PersistenceManager`, `AudioManager`, `I18n`). Sin ellos ningún script portado después puede funcionar ni compararse con el original.

## What Changes

- Configurar el proyecto Godot para reproducir el original: pantalla completa, aspecto fijo 1.85:1 con bandas negras, vista de 18 unidades de alto (cámara ortográfica de tamaño 9 y 16 píxeles por unidad), filtro de textura sin suavizado, física a 50 Hz, política de V-Sync y límite de 60 FPS de `FPSLimitter`, cursor oculto salvo en el editor de niveles (`CursorVisibility`).
- Definir en el InputMap las teclas y botones que usa el original (flechas, WASD, Enter, Escape, Ctrl/Alt/Shift, C, R, Q, G, Z, X, D, Espacio y mando).
- Importar todos los recursos del juego con la skill `unity2d-to-godot`: texturas, audio, fuentes, textos de idioma y ficheros de niveles en `res://assets/` con la misma estructura de carpetas, y las 32 animaciones y 17 controladores convertidos a `Animation` y `AnimationLibrary`.
- Crear los buses de audio del `Main.mixer` con sus mismos volúmenes y portar `AudioManager` como autoload con la misma API y los clips asignados en la escena Logo.
- Portar `I18n` como autoload con el mismo formato de ficheros, elección de idioma y respaldo al inglés.
- Portar `PersistenceManager` como autoload que lee y escribe `levelsStatusPC.json` en el mismo formato JSON que Unity, y un sustituto de `PlayerPrefs` para las preferencias. En el primer arranque, si existe el progreso de la versión Unity instalada, se importa.
- Portar `GameManager` como autoload con todos sus enums, su estado global, el cálculo del nivel máximo a partir de `NivelesPC.csv`, el modo depuración y el control de jugador.
- Inicializar el repositorio git del proyecto Godot.

No se incluyen: escenas, menús, jugabilidad, tilemaps de `Main`, el selector de resolución de Opciones (`ResolutionSettings`), los controles táctiles ni la diferenciación completa de la versión Lite (cambio `licencia-y-export`). La migración del fichero antiguo `levelsStatus.dat` (BinaryFormatter) no se porta.

## Capabilities

### New Capabilities
- `display`: ventana, aspecto y área visible, nitidez de los píxeles, cadencia de imagen y visibilidad del cursor.
- `input-bindings`: teclas y botones de mando que el juego reconoce, iguales a los del original.
- `audio`: canales de sonido, sus volúmenes y cómo suenan música y efectos (bucle, tono aleatorio, volumen relativo, retardo).
- `localization`: idiomas disponibles, elección del idioma y formato de los ficheros de textos.
- `progress-persistence`: progreso de niveles y preferencias que se conservan entre sesiones, su formato y la importación del progreso de la versión Unity.
- `game-state`: estado de juego compartido entre escenas (estado actual, nivel actual y máximo, jugador con el control, modo depuración y modo arcade).

### Modified Capabilities
(ninguna: el proyecto Godot no tiene specs todavía)

## Impact

- `project.godot`: ventana, stretch, render 2D, física, capas con nombre, InputMap, autoloads y carpeta de datos de usuario.
- Nuevos: `res://assets/` (recursos copiados), `res://.port/` (metadatos de la conversión), `default_bus_layout.tres`, `res://scripts/` (scripts portados) y `res://scenes/autoload/AudioManager.tscn`.
- Ficheros de datos del jugador en `user://`: `levelsStatusPC.json` y el fichero de preferencias.
- Dependencias: la skill `unity2d-to-godot` (Python 3) y Godot 4.8. El proyecto Unity solo se lee.
- `ArcadeEnding.mod` (módulo tracker) no lo reproduce Godot: hay que convertirlo a OGG (ver design.md).
