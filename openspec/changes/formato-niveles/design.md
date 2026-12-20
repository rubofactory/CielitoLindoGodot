# Design

## Context

Motivación y alcance en `proposal.md`; reglas en `specs/level-format/spec.md`.

Estado actual del port:

- `assets/Resources/NivelesPC.csv` es idéntico al original: 2200 líneas con fin `\r\n`, sin BOM, 22 columnas por línea. Tiene una cabecera (`LEVEL,...`), 200 niveles de 10 líneas y una línea separadora vacía (`,,,...`) detrás de cada nivel salvo el último. La columna de índice 14 está siempre vacía y de la 15 en adelante hay notas (`ORDEN ORIGINAL`, `ORIGEN`, la leyenda de códigos).
- `GameManager.calculateNivelMax` ya lee ese fichero con su propio `split("\n")`.
- `LevelManager.gd` solo tiene los enums `LevelRanking` y `LevelResolution`.
- `PersistenceManager` sabe su carpeta de datos (`user://`, que Godot sitúa en `.../RuboFactory/CielitoLindo`) y la de la versión Unity (`AppData/LocalLow/RuboFactory/CielitoLindo` en Windows), y las pruebas las cambian con `ConfigurarCarpetas`.

En el original, la lectura de un nivel está en `LevelManager.cargaNivelDesdeCsv` (estático) y la de ficheros de usuario en `LevelEditorManager` (`generateLevelCSVString`, `MakeTextFile`, `SaveCurrentUserLevel`, `LoadUserLevelFromCSV`, `CargaCeldasDesdeCsv`), mezclada con la colocación visual de tiles y prefabs.

## Goals / Non-Goals

**Goals:**
- Que `cargaNivelDesdeCsv` devuelva, para cualquier nivel y cualquier fichero, las mismas listas de celdas, en el mismo orden, que el C# del original.
- Que los `U{n}.csv` que escribe el port sean idénticos byte a byte a los de la versión Unity para el mismo contenido, en los dos sentidos.
- Dejar la firma y los nombres listos para que el cambio de jugabilidad y el del editor solo añadan la parte visual.

**Non-Goals:**
- Dibujar el nivel, crear instancias o limpiar el nivel (`clearLevel`, que es quien pone `demonsAlive` a 0).
- Guardar el último nivel cargado y `actualizaTextoDemons` (ver D2).
- Brochas, contadores de jugadores y puertas, y la interfaz del editor.

## Decisions

### D1. Mismos nombres, mismos puntos de entrada

`LevelManager.gd` gana `static var levelDTO: LevelDTO`, `static var demonsAlive: int`, `static var lineasNivelesPC: PackedStringArray` y `static func cargaNivelDesdeCsv(nivelACargar: int, isUserLevel: bool)`, con los nombres del C#. `scripts/DTOs/LevelDTO.gd` y `scripts/DTOs/LevelElementDTO.gd` (la misma carpeta que en Unity) son `RefCounted` con `class_name` y los campos de datos del original (`number`, las 15 listas de celdas como `Array[LevelElementDTO]`, `player`, `coPlayer`). Las listas de instancias no se crean todavía: las añade el cambio de jugabilidad junto con el código que las llena.

`LevelEditorManager.gd` (`class_name`, solo estático por ahora) recibe el enum `Brush` en el mismo orden que el original (`Platform, Ladder, Rock, Terrain, Demon, Saint, Gargoyle, Player, CoPlayer, Eraser, Door`), `static var levelElements: Dictionary` (clave `Vector2i(col, row)` con las celdas del editor, x 0–10, y 17–24) y `generateLevelCSVString`, `MakeTextFile`, `SaveCurrentUserLevel`. `EditorElement` y su enum `EditorElementType`, que en Unity están en `EditorTileMap.cs`, van a `scripts/EditorElement.gd` con los campos `type`, `brush` y `prefabInstance` (siempre `null` aquí).

Alternativa descartada: un parser nuevo con nombres de Godot. Rompería la búsqueda de cada llamada en los dos proyectos, que es la regla del port.

### D2. Lo que no se porta todavía de `cargaNivelDesdeCsv`

El C# termina llamando a `PersistenceManager.GuardarProgresoDeNiveles(levelStatusArray, nivelACargar)` y a `actualizaTextoDemons()`. `levelStatusArray` se carga en el `Start` de `LevelManager` y el texto es un nodo de `Main`. Con el array vacío, guardar dejaría el progreso del jugador sin datos, así que las dos llamadas se añaden en el cambio de jugabilidad, en el mismo sitio del cuerpo. Se deja un comentario en ese punto.

### D3. Lectura idéntica al C#

- Las líneas se parten con `split("\n")`, como `Split('\n')`: el `\r` queda al final de la última columna, que nunca se lee como celda, y un fichero que acaba en `\n` deja una última línea vacía que cuenta como fila del último nivel.
- Las columnas se parten con `split(",")`, que conserva los campos vacíos como `Split(',')`.
- `int.TryParse(data[0])` se reproduce con un auxiliar `_tryParseInt` que acepta lo mismo que el estilo por defecto de .NET: espacios delante y detrás, un signo opcional y dígitos. `String.is_valid_int()` no admite los espacios.
- `TrimEnd()` se reproduce con `strip_edges(false, true)`. Quita espacios, tabuladores y `\r`; .NET también quita otros espacios Unicode, que no aparecen en ningún fichero.
- Columnas leídas: de 1 a `min(data.size(), 15) - 1`, igual que el bucle original.
- Si el texto empieza por BOM (`U+FEFF`), se quita antes de partir, como hacen `TextAsset.text` y `File.ReadAllText`. `NivelesPC.csv` no lo tiene, pero un `U{n}.csv` editado a mano sí puede tenerlo.

### D4. Lectura para el editor como datos

`CargaCeldasDesdeCsv` coloca cada celda con `PlaceLevelElementOnGrid`, que es visual. Aquí se porta la conversión sola: `static func LeeCeldasDesdeCsv(dataLines: PackedStringArray) -> Dictionary` devuelve `Vector2i(j - 2, 25 - i)` → `Brush` para las 88 celdas del área editable, con `Eraser` en las vacías o desconocidas. El cambio del editor escribirá `CargaCeldasDesdeCsv` recorriendo ese diccionario. Las líneas se obtienen con un auxiliar equivalente a `File.ReadAllLines` (parte por `\r\n`, `\n` o `\r` y no deja una última línea vacía), porque el editor original usa esa función y no `Split('\n')`.

### D5. Carpeta de los niveles de usuario e importación

`PersistenceManager.ConfigurarCarpetas` guarda también la carpeta de datos (`carpetaDatos`), y `PersistenceManager` gana `RutaNivelDeUsuario(n) -> String`. Antes de devolver la ruta, si `U{n}.csv` no está en `carpetaDatos` y sí en `carpetaUnity`, lo copia (bytes, con el mismo guardado atómico que el progreso). La usan la lectura para jugar, la del editor y el guardado. El guardado no importa: escribe directamente, porque va a sobrescribir.

A diferencia de `ImportarProgresoDeUnity`, un fichero de 0 bytes se copia igual. En la carpeta de la versión Unity de este equipo hay `U8.csv`, `U9.csv` y `U10.csv` vacíos, y en Unity un `U{n}.csv` vacío existe y se abre como nivel vacío sin error. Si no se copiara, el port registraría un error que el original no da.

Alternativa descartada: importar los 200 ficheros al arrancar. Copiaría ficheros que el jugador quizá no vuelva a abrir y haría el arranque dependiente de una carpeta ajena; por nivel solo se toca lo que se usa.

### D6. Escritura byte a byte

`generateLevelCSVString` se porta con la misma secuencia de `Append`, y `MakeTextFile` escribe con `FileAccess.store_string`: UTF-8 sin BOM y `\n`, igual que `File.WriteAllText` en .NET. El resultado del port y el de Unity son el mismo texto, así que los ficheros sirven en las dos versiones.

### D7. Pruebas

`tests/test_formato_niveles.gd` (`extends SceneTree`, como las demás) con carpetas propias en `user://tests/formato_niveles`. Comprueba sobre `NivelesPC.csv`: nivel 1 (154 celdas de fondo, velas en (4,5) y (4,9), jugador, demonios), nivel 2 (con escalera, telaraña y huesos), nivel 200 (sin línea separadora detrás: 140 celdas de fondo), un nivel inexistente y la caché de líneas. Con CSV de prueba en `tests/datos/`: espacios finales, códigos en minúscula, notas con `PL` en la columna 18, dos `PL`, `\r\n`, BOM. Y la ida y vuelta de un nivel de usuario, el texto exacto de `U3.csv`, la importación y la no sobrescritura. Los valores esperados se sacan a mano del CSV y del C#, no del propio código portado.

## Risks / Trade-offs

- [Reproducir particularidades del original, como la fila separadora como fila 10 o la columna 14 como fondo, puede parecer un error] → Están en la spec con su escenario, y un comentario en el código cita la línea del C#. El cambio de jugabilidad decide cómo se dibujan, igual que en Unity.
- [`calculateNivelMax` y `cargaNivelDesdeCsv` leen el mismo fichero cada uno por su lado] → Igual que en el original. No se unifican para no cambiar el orden de arranque ya probado.
- [`demonsAlive` acumula entre cargas mientras no exista `clearLevel`] → Es el comportamiento del original; las pruebas lo ponen a 0 a mano antes de cada carga.
- [Importar con la carpeta de Unity en otro sistema (Linux)] → Se usa la misma `carpetaUnity` que el progreso; si es `""`, no se importa.
