# 6. Niveles

> **Lo que aprenderás:**
> - A guardar niveles como datos (un CSV) en lugar de escenas, y por qué.
> - A leer un fichero de texto y convertirlo en objetos (un *DTO*).
> - `TileMap`, `TileSet` y `TileMapLayer`: dibujar un mundo de celdas.
> - Qué son los *autotiles* o reglas de tiles, y cómo los implementa el juego.
> - A pasar de celdas a posiciones del mundo, instanciar elementos y borrarlo todo al cambiar de nivel.
> - Cómo se dibuja el selector de 200 niveles con el mismo sistema.
>
> **Ficheros:** [NivelesPC.csv](../../assets/Resources/NivelesPC.csv), [LevelManager.gd](../../scripts/LevelManager.gd),
> [LevelDTO.gd](../../scripts/DTOs/LevelDTO.gd), [RuleTile.gd](../../scripts/RuleTile.gd),
> [Main_tilemaps.tscn](../../assets/Tilemaps/Main_tilemaps.tscn)

## Niveles como datos

Hay dos formas de hacer los niveles de un juego:

1. **Una escena por nivel**: los diseñas en el editor, colocando nodos.
2. **Un fichero de datos** que el juego lee y convierte en nodos al cargar.

Cielito Lindo usa la segunda. Sus 200 niveles están en un solo fichero, [NivelesPC.csv](../../assets/Resources/NivelesPC.csv),
y el editor de niveles del juego escribe ficheros con el mismo formato. Ventajas: cambiar un nivel es editar texto,
añadir uno no toca el proyecto, y los jugadores pueden crear los suyos. La desventaja es que necesitas código que
lea y "dibuje" el nivel, que es lo que veremos en este capítulo.

## El formato CSV

CSV (*comma-separated values*) es una tabla en texto: cada línea es una fila y las comas separan columnas. Así
empieza el nivel 1:

<!-- fuente: assets/Resources/NivelesPC.csv -->
```
1,P,P,P,P,P,P,P,P,P,P,P,P,P,,1,LEGACY,,PLAYER,PL,CANDLE,CD
1,P,P,P,P,P,P,P,P,P,P,P,P,P,,1,LEGACY,,COPLAYER,CP,SPIDERWEBLEFT,SPWL
1,P,P,P,P,P,P,P,P,P,P,P,P,P,,1,LEGACY,,DEMON,D,SPIDERWEBRIGHT,SPWR
1,P,P,P,P,P,P,P,P,P,P,P,P,P,,1,LEGACY,,SAINT,S,PILEOFBONESBIG,POBB
1,P,P,,,CD,,,,CD,,,P,P,,1,LEGACY,,GARGOYLE,G,PILEOFBONESSMALL,POBS
1,P,P,,PL,,D,,R,,M1,D,P,P,,1,LEGACY,,PLATFORM,P,PILEOFBONESLEFT,POBL
1,P,P,P,P,P,P,P,P,POBS,P,P,P,P,,1,LEGACY,,LADDER,L,PILEOFBONESRIGHT,POBR
```

- **Columna 0**: el número de nivel.
- **Columnas 1 a 13**: las 13 celdas de la fila. Vacía = solo fondo. (La 14, vacía en este fichero, también cuenta
  como fondo.)
- **De la 15 en adelante**: notas para el diseñador (aquí, una leyenda de códigos). El juego las ignora.
- Cada nivel tiene **10 filas**, de arriba abajo. La décima es la línea separadora `,,,,,...` que va detrás de cada
  nivel: como su columna 0 no es un número, conserva el número de la línea anterior.

Si miras con atención la fila `1,P,P,,PL,,D,,R,,M1,D,P,P`, puedes "ver" el nivel: Muerte (`PL`) en la columna 4, un
demonio, una roca, una marca decorativa y otro demonio, todo entre paredes de plataforma.

| Código | Elemento | Cómo se dibuja |
|---|---|---|
| `P` | Plataforma (pared, suelo, techo) | Tile en la capa `Platforms` |
| `L` | Escalera | Tile en la capa `Ladders` |
| `T` | Terreno que la guadaña rompe | Escena `Terrain.tscn` |
| `R` | Roca | Escena `Rock.tscn` |
| `DR` | Puerta | Escena `Door.tscn` |
| `D`, `S`, `G` | Demonio, santo, gárgola (cuentan como enemigos) | Escenas `Daemon`, `Saint`, `Gargoyle` |
| `PL`, `CP` | Jugador y co-jugador | Se mueven los que ya están en `Main` |
| `CD`, `M1`, `SPWL`, `SPWR`, `POBB`, `POBS`, `POBL`, `POBR` | Decoración: vela, marca, telarañas, huesos | Escenas de `prefabs/Decorators/` |

> **Diseño de niveles.** Un formato tan simple tiene una virtud enorme: puedes diseñar en una hoja de cálculo, ver el
> nivel de un vistazo y comparar dos versiones con un `diff`. Muchos juegos de puzles (Sokoban, por ejemplo) usan
> formatos de texto parecidos.

## De texto a objetos: el DTO

Leer el CSV y dibujar a la vez mezclaría dos trabajos. El juego los separa: primero lee todo en un objeto de datos,
el **DTO** (*Data Transfer Object*), y después lo dibuja. [LevelDTO.gd](../../scripts/DTOs/LevelDTO.gd) tiene una
lista de celdas por cada tipo de elemento:

<!-- fuente: scripts/DTOs/LevelDTO.gd -->
```gdscript
class_name LevelDTO
extends RefCounted

var number: int
#celdas leídas del csv; todas usan LevelElementDTO (fila y columna)
var backgroundList: Array[LevelElementDTO] = []
var platformsList: Array[LevelElementDTO] = []
var laddersList: Array[LevelElementDTO] = []
# ...
var player: LevelElementDTO
var coPlayer: LevelElementDTO

#instancias creadas por dibujaNivel; clearLevel las destruye
var demonsInstancesList: Array[Node] = []
```

`Array[LevelElementDTO]` es un **array tipado**: solo admite ese tipo, y el editor avisa si metes otra cosa.
`LevelElementDTO` es solo una fila y una columna ([LevelElementDTO.gd](../../scripts/DTOs/LevelElementDTO.gd)).

El DTO guarda también las **instancias** creadas al dibujar. Así, para borrar el nivel, basta recorrer esas listas.

### Leer el fichero

[`cargaNivelDesdeCsv`](../../scripts/LevelManager.gd#L496) lee el fichero, lo parte en líneas y cada línea en
columnas:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
		#NivelesPC.csv se parte en líneas una sola vez por sesión
		if lineasNivelesPC.is_empty():
			lineasNivelesPC = _quitaBOM(FileAccess.get_file_as_string(RUTA_NIVELES_PC)).split("\n")
		dataLines = lineasNivelesPC
```

- `FileAccess.get_file_as_string(ruta)` lee un fichero entero como texto. Con `res://` lee del proyecto (o del
  paquete exportado); con `user://`, de la carpeta de datos del jugador.
- `split("\n")` lo parte en líneas, y `split(",")` cada línea en columnas.
- El resultado se guarda en una variable estática: el fichero se lee una sola vez por sesión, no en cada nivel.
- `_quitaBOM` quita la marca invisible que algunos editores ponen al principio de los ficheros UTF-8
  ([LevelManager.gd:626](../../scripts/LevelManager.gd#L626)). Si no se quita, el primer número no se reconoce.

Después recorre las líneas y, para las del nivel pedido, clasifica cada celda con un `match` (el `switch` de
GDScript):

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
			for j in range(1, dataLength):
				#Pintamos el fondo
				levelDTO.backgroundList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
				#quitamos espacios en blanco del final de la cadena (TrimEnd)
				valueFromCsv = data[j].strip_edges(false, true)
				match valueFromCsv:
					"P":
						levelDTO.platformsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
# ...
					"D":
						levelDTO.demonsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
						demonsAlive += 1
# ...
					_:
						pass # texto no parseado: la celda queda solo como fondo
```

Cada demonio, santo o gárgola suma uno a `demonsAlive`: es el contador de enemigos que decide cuándo se completa el
nivel. Y un código desconocido no rompe nada: la celda queda como fondo. Ser tolerante con los datos es importante
cuando los escriben personas (o el editor de niveles).

Al terminar, si es un nivel del modo historia, se guarda como "último nivel cargado"
([LevelManager.gd:587](../../scripts/LevelManager.gd#L587)).

## TileMaps: dibujar con celdas

Un **TileMap** es una rejilla donde cada celda muestra un trozo de imagen (un **tile**). Es la forma eficiente de
dibujar fondos y paredes: en vez de cientos de `Sprite2D`, un solo nodo dibuja todas las celdas de golpe.

En Godot 4 hay tres piezas:

- **`TileSet`**: el catálogo de tiles disponibles (las imágenes, su tamaño, colisiones...). Es un recurso.
- **`TileMapLayer`**: un nodo con una rejilla que usa un `TileSet`. Cada celda guarda qué tile tiene.
- Una escena con varias capas, una encima de otra.

[Main_tilemaps.tscn](../../assets/Tilemaps/Main_tilemaps.tscn) tiene una capa por tipo de cosa, cada una en su
grupo para que el código la encuentre:

| Capa | Grupo | Qué tiene |
|---|---|---|
| `Background` | `BackgroundTileMap` | El fondo gris (y el verde de los niveles resueltos en el selector) |
| `Platforms` | `PlatformsTileMap` | Paredes, suelos y techos |
| `Ladders` | `LaddersTileMap` | Escaleras |
| `Terrain` | `TerrainTileMap` | Se usa como referencia de la rejilla (el terreno son escenas) |
| `Editor` | `EditorTileMap` | La rejilla del editor de niveles |

Las operaciones básicas de `TileMapLayer`:

```gdscript
# Ejemplo genérico, no del proyecto
capa.set_cell(Vector2i(3, 5), id_fuente, Vector2i(0, 0))   # pone un tile
capa.erase_cell(Vector2i(3, 5))                            # lo quita
capa.get_cell_source_id(Vector2i(3, 5))                    # -1 si está vacía
capa.local_to_map(posicion_local)                          # posición -> celda
capa.map_to_local(celda)                                   # celda -> centro de la celda
```

### Celdas de Unity y celdas de Godot

Las celdas también tienen el problema del eje Y. En Unity la celda `(x, y)` tiene `y` hacia arriba y la celda
`(0, 0)` empieza en el origen hacia arriba; en Godot, hacia abajo. La equivalencia es `(x, -y - 1)`:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
## Celda de Unity (y hacia arriba) -> celda de Godot
static func _celda(c: Vector2i) -> Vector2i:
	return Vector2i(c.x, -c.y - 1)
```

El nivel ocupa las celdas de Unity con `x` de 1 a 13 e `y` de 1 a 10. La fila `r` del CSV (0 arriba) se pinta en
`y = 10 - r` (`filaSuperiorY`). Y para colocar una escena en el centro de una celda:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
static func celdaAMundo(col: int, row: int, desplazamientoY: float) -> Vector2:
	var posicion := _aUnity(CellToWorld(terrainTilemap, Vector2i(col, filaSuperiorY - row)))
	return _aGodot(Vector2(posicion.x + 1, posicion.y + desplazamientoY))
```

`CellToWorld` da la esquina inferior izquierda de la celda; sumar 1 unidad (media celda) lleva al centro. A los
personajes se les pasa `desplazamientoY = 0` porque su pivote está en los pies.

## Reglas de tiles (autotiling)

Mira las plataformas del juego: los bordes tienen esquinas y remates distintos según haya pared al lado o no. Pintar
cada celda con el tile correcto a mano sería un infierno. La solución es el **autotiling**: dices "aquí hay
plataforma" y el sistema elige la imagen según los **vecinos** de la celda.

Unity lo hace con los `RuleTile`: cada tile tiene una lista de reglas, y cada regla mira las 8 celdas vecinas con tres
valores posibles: *This* (el vecino es el mismo tile), *NotThis* (es otro o está vacío) o *DontCare* (da igual). Gana
la primera regla que encaja; si ninguna, el tile por defecto.

Godot 4 tiene su propio sistema (los **terrenos** del `TileSet`), pero funciona de otra forma y no daría exactamente
los mismos tiles. Así que el port reimplementa las reglas de Unity en [RuleTile.gd](../../scripts/RuleTile.gd):

<!-- fuente: scripts/RuleTile.gd -->
```gdscript
static func RefreshTile(capa: TileMapLayer, celda: Vector2i) -> void:
	var nombre := GetTile(capa, celda)
	if nombre.is_empty():
		return
	var info: Dictionary = _tiles(capa).get(nombre, {})
	if info.get("kind", "") != "RuleTile":
		return
	var vecinos: Array[String] = []
	for off in VECINOS:
		vecinos.append(GetTile(capa, celda + off))
	var fuente: int = info.get("default", -1)
	for regla: Dictionary in info.get("rules", []):
		if _encaja(regla["neighbors"], vecinos, nombre):
			fuente = int(regla["source"])
			break
	if fuente != -1 and capa.get_cell_source_id(celda) != fuente:
		capa.set_cell(celda, fuente, Vector2i.ZERO)
```

¿De dónde salen las reglas? Las herramientas del port las extrajeron de los ficheros de Unity y las guardaron como
**metadatos** del `TileSet` (`unity_tiles`). Cualquier objeto de Godot puede llevar datos extra con
`set_meta`/`get_meta`; es una forma práctica de añadir información a un recurso sin cambiar su tipo.

Cuando pones o quitas un tile con reglas, cambian también sus vecinos: un muro nuevo convierte en "esquina" al de al
lado. Por eso `SetTile` refresca la celda **y sus 8 vecinas** ([RuleTile.gd:43](../../scripts/RuleTile.gd#L43)).

## Dibujar el nivel

Con el DTO lleno, [`dibujaNivel`](../../scripts/LevelManager.gd#L866) pinta los tiles y crea las escenas:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
static func dibujaNivel() -> void:
	pintaTiles(levelDTO.backgroundList, backgroundTilemap, instance.backgroundTile)
	pintaTiles(levelDTO.platformsList, platformTilemap, instance.platformTile)
	pintaTiles(levelDTO.laddersList, laddersTilemap, instance.ladderTile)

	#el orden de instanciado se mantiene: afecta al orden de los _ready y de la jerarquía
	instanciaElementos(levelDTO.rocksList, instance.rockPrefab, levelDTO.rocksInstancesList)
	instanciaElementos(levelDTO.doorsList, instance.doorPrefab, levelDTO.doorsInstancesList)
# ...
	instanciaElementos(levelDTO.demonsList, instance.demonPrefab, levelDTO.demonsInstancesList)
```

Fíjate en el comentario: el **orden** en que se añaden los nodos importa, porque decide el orden del árbol y, con
él, el orden en que se ejecuta su `_process` (capítulo [4](04-tiempo-y-bucle.md)).

El jugador y el co-jugador no se crean: ya existen en `Main` y solo se **mueven** a su celda. Si el nivel no tiene
co-jugador, se aparca fuera de la pantalla y se desactiva ([LevelManager.gd:891](../../scripts/LevelManager.gd#L891)).
Además, al colocarlos se llama a `ReiniciaMovimiento()` para que no sigan un paso o una caída del nivel anterior.

¿Por qué algunas cosas son tiles y otras escenas? Las **plataformas y escaleras nunca se mueven**: un tile es lo más
barato. Las **rocas, el terreno, los enemigos y las puertas** tienen comportamiento (se mueven, se rompen, se animan,
reaccionan): necesitan un script, y por tanto un nodo.

## Borrar el nivel

Antes de cargar otro nivel hay que dejar la pantalla limpia. [`clearLevel`](../../scripts/LevelManager.gd#L633)
vacía las capas de tiles de una vez y destruye las instancias:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
static func destruyeInstancias(instancias: Array[Node]) -> void:
	for obj in instancias:
		if is_instance_valid(obj): #puede estar ya destruido (por ejemplo, una luz celestial)
			#queue_free espera al final del fotograma: sin proceso, un NPC viejo no termina de morir (desactivaYRestaDemon)
			#sobre el contador del nivel nuevo si se recarga en el mismo fotograma
			obj.process_mode = Node.PROCESS_MODE_DISABLED
			obj.queue_free()
	instancias.clear()
```

Dos lecciones aquí:

- **`is_instance_valid(obj)`**: una referencia a un nodo ya liberado no es `null`, es un objeto "muerto" que da error
  al usarlo. Siempre que guardes referencias a nodos que pueden desaparecer, compruébalas así.
- **`queue_free` no borra en el acto**, sino al final del fotograma. Si el nivel se recarga en el mismo fotograma, el
  demonio viejo seguiría ejecutándose un instante y podría restar del contador del nivel nuevo. Desactivar su proceso
  antes lo evita. Es un error sutil que solo aparece con pruebas automáticas o mucha mala suerte.

## El selector de niveles

El selector es una rejilla de 4 columnas con los 200 niveles, por la que se mueve un recuadro. Está dibujado en la
misma escena `Main`, **debajo** del nivel (celdas de Unity con `y` negativa), con los mismos tilemaps:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
	var j := initialCellY
	while j > finalCellY:
		var i := initialCellX
		while i <= finalCellX:
			if levelCounter - 1 >= GameManager.nivelMax: # si no tenemos mas niveles nos saltamos el dibujado
				i = i + 3
				continue
			RuleTile.SetTile(platformTilemap, _celda(Vector2i(i, j)), "")
			RuleTile.SetTile(platformTilemap, _celda(Vector2i(i + 1, j)), "")
			RuleTile.SetTile(platformTilemap, _celda(Vector2i(i, j - 1)), "")
			RuleTile.SetTile(platformTilemap, _celda(Vector2i(i + 1, j - 1)), "")
```

Primero rellena todo el rectángulo de plataforma (`dibujaSelectorDeNiveles`) y luego "abre huecos" de 2 × 2 celdas
cada 3 celdas, uno por nivel. En cada hueco instancia el número del nivel y, si está resuelto según el progreso, pinta
el fondo de verde. Las reglas de tiles se encargan de que los bordes de cada hueco salgan bonitos, sin hacer nada más.

Al pulsar una flecha, el recuadro se mueve con una corrutina hasta el hueco del nuevo nivel y la cámara lo sigue
([`moveCursorCR`](../../scripts/LevelManager.gd#L1030)). Con Enter, el telón se cierra, se dibuja el nivel elegido y
la cámara salta a la zona de juego ([`enterLevelFromSelectorCR`](../../scripts/LevelManager.gd#L1133)).

## Pruébalo tú

1. Copia [NivelesPC.csv](../../assets/Resources/NivelesPC.csv) por seguridad. En el nivel 1, en la fila del suelo que
   pisa Muerte (la que contiene `POBS`), cambia la `P` de la columna 4 por una `L` y juega: ahora hay una escalera
   bajo sus pies. Fíjate en cómo cambian los remates de las plataformas de
   alrededor. Restaura el fichero.
2. Pon un `print(levelDTO.demonsList.size())` al final de `cargaNivelDesdeCsv` y recorre algunos niveles con X en
   modo depuración.
3. Ejecuta `godot --headless --path . --script res://tests/test_formato_niveles.gd` y lee sus comprobaciones: son la
   especificación del formato en forma de código.

## Resumen

- Los niveles son datos (CSV) que se leen en un DTO y luego se dibujan.
- Lo estático va en `TileMapLayer`; lo que tiene comportamiento, en escenas instanciadas.
- Las reglas de tiles eligen la imagen de cada celda según sus 8 vecinas.
- Celda de Unity `(x, y)` = celda de Godot `(x, -y - 1)`; el centro de una celda está a 1 unidad de su esquina.
- Borrar bien es tan importante como crear: `is_instance_valid`, `queue_free` y desactivar el proceso.

Siguiente: [7. El personaje](07-el-personaje.md).
