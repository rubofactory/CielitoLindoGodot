# Proposal

## Why

Todas las fases siguientes (jugabilidad de `Main`, selector de niveles, editor de niveles) parten de leer un nivel del CSV. El port ya tiene `NivelesPC.csv` en `res://assets/Resources/` y calcula el nivel máximo, pero todavía no sabe convertir un nivel en datos ni leer o escribir los niveles de usuario `U{n}.csv`. Esta fase porta esa capa de datos sola, sin escenas, para que se pueda probar fila a fila contra el original antes de dibujar nada.

## What Changes

- Portar `LevelDTO` y `LevelElementDTO` a GDScript con los mismos campos de datos (listas de celdas por tipo de elemento, `player`, `coPlayer`, `number`). Las listas de instancias (`...InstancesList`) se añaden en el cambio de jugabilidad, que es quien crea esas instancias.
- Portar la lectura de `cargaNivelDesdeCsv` de `LevelManager.cs`: buscar el nivel en `NivelesPC.csv` (partido en líneas una vez por sesión) o en `U{n}.csv`, y rellenar un `LevelDTO` con las mismas reglas que el original, incluidas sus particularidades: hasta 15 columnas leídas, la fila separadora vacía que cuenta como del último nivel, espacios finales ignorados y códigos desconocidos como fondo vacío. También el contador de enemigos (`demonsAlive`). El guardado del último nivel cargado y el texto de demonios que hace el original al final de esa función se añaden en el cambio de jugabilidad, que es quien carga `levelStatusArray`: guardarlo antes con el array vacío borraría el progreso.
- Portar la parte de ficheros del editor de `LevelEditorManager.cs`: generar el texto de `U{n}.csv` (`generateLevelCSVString`), escribirlo (`MakeTextFile`, `SaveCurrentUserLevel`) y convertir un `U{n}.csv` en las brochas de las 11 × 8 celdas editables. La parte visual del editor (tiles, prefabs, interfaz) queda para el cambio del editor.
- Los niveles de usuario se guardan en la carpeta de datos del port. Si al leer `U{n}.csv` el port no lo tiene y la carpeta de la versión Unity sí, se copia (sin tocar el original), igual que el progreso.
- Pruebas headless que cargan niveles reales de `NivelesPC.csv` (primero, último y alguno con decoraciones) y casos límite en CSV de prueba, y comprueban celda a celda lo que leería el código C# del original.

No se incluyen: dibujar los niveles (tilemaps, prefabs, cámara), la jugabilidad, el selector ni la interfaz del editor. `Niveles.csv`, `NivelesPC_PrePecor.csv` y `LostLevels.csv` siguen sin uso, como en el original.

## Capabilities

### New Capabilities
- `level-format`: formato CSV de los niveles del juego y de usuario, cómo se leen a datos de nivel y cómo se escriben los niveles de usuario, con su ubicación e importación desde la versión Unity.

### Modified Capabilities

(ninguna)

## Impact

- Nuevos: `scripts/DTOs/LevelDTO.gd`, `scripts/DTOs/LevelElementDTO.gd`, `scripts/LevelEditorManager.gd` (solo la parte de ficheros), `scripts/EditorElement.gd`, `tests/test_formato_niveles.gd` y sus CSV de prueba.
- `scripts/LevelManager.gd`: deja de ser solo enums; gana `cargaNivelDesdeCsv`, `levelDTO`, `demonsAlive` y la caché de líneas.
- `scripts/PersistenceManager.gd`: se reutiliza su carpeta de datos y la de la versión Unity para los `U{n}.csv`.
- `.port/inventario/port-checklist.md`: `LevelDTO`, `LevelElementDTO` marcados; `LevelManager` y `LevelEditorManager` siguen pendientes (parciales).
