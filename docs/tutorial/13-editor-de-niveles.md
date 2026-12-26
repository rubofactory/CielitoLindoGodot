# 13. Editor de niveles

> **Lo que aprenderás:**
> - A construir una herramienta de creación **dentro** del juego.
> - Del clic del ratón a la celda de la rejilla.
> - Brochas, borrado y límites (un solo jugador, dos puertas).
> - Un diccionario de celdas como modelo del nivel.
> - *Object pooling*: reutilizar nodos en vez de crearlos y destruirlos.
> - Pintar muchos tiles de una vez (lotes).
> - Guardar y cargar el nivel en el mismo CSV que usa el juego, y probarlo al instante.
>
> **Ficheros:** [LevelEditorManager.gd](../../scripts/LevelEditorManager.gd), [EditorTileMap.gd](../../scripts/EditorTileMap.gd),
> [LevelEditorBrush.gd](../../scripts/LevelEditorBrush.gd), [EditorButton.gd](../../scripts/EditorButton.gd),
> [EditorElement.gd](../../scripts/EditorElement.gd)

## Qué es

Desde el título, "Editor de niveles" (solo en la versión completa) lleva a `Main` en el estado `InLevelEditor`. La
cámara se coloca sobre una zona con una rejilla de 11 × 8 celdas, una **paleta** de brochas (plataforma, escalera,
roca, terreno, demonio, santo, gárgola, jugador, co-jugador, puerta, borrador) y botones para jugar, guardar, borrar y
cambiar entre los 200 niveles de usuario. El ratón se hace visible solo aquí.

Un editor dentro del juego es la mejor prueba de que los niveles son **datos**: el editor no hace más que producir un
CSV, y el juego ya sabe jugar cualquier CSV.

## Del clic a la celda

La rejilla es la capa `Editor` del `Grid`, con un `BoxCollider2DRaton` que la cubre entera. Al hacer clic,
[EditorTileMap.gd](../../scripts/EditorTileMap.gd) recibe `OnMouseDown`, pasa el punto de la pantalla al mundo y del
mundo a la celda:

<!-- fuente: scripts/EditorTileMap.gd -->
```gdscript
	# Camera.ScreenToWorldPoint(Input.mousePosition): el punto de la pulsación, pasado al mundo
	var pos := get_viewport().get_canvas_transform().affine_inverse() * BoxCollider2DRaton.puntoPulsado

	var cellPos := WorldToCell(pos)

	LevelEditorManager.PlaceLevelElementOnGrid(cellPos)
```

<!-- fuente: scripts/EditorTileMap.gd -->
```gdscript
func WorldToCell(pos: Vector2) -> Vector2i:
	var capa := get_parent() as TileMapLayer
	var c := capa.local_to_map(capa.to_local(pos))
	return Vector2i(c.x, -c.y - 1)
```

Pantalla → mundo (inversa de la transformación del canvas) → local de la capa (`to_local`) → celda (`local_to_map`) →
celda de Unity. Es la cadena que usarás en cualquier juego donde se hace clic sobre una rejilla: estrategia, *tower
defense*, puzles.

Las brochas de la paleta son sprites con su propio collider y un [LevelEditorBrush.gd](../../scripts/LevelEditorBrush.gd)
que, al pulsarlo, cambia `LevelEditorManager.selectedBrush` y mueve el marcador de selección encima.

## El modelo: un diccionario de celdas

Lo que hay en la rejilla se guarda en un diccionario **tipado** cuya clave es la celda:

<!-- fuente: scripts/LevelEditorManager.gd -->
```gdscript
static var levelElements: Dictionary[Vector2i, EditorElement] = {}
```

Cada valor es un [EditorElement](../../scripts/EditorElement.gd): qué brocha es, si es un tile o una instancia de
escena, y la instancia si la hay. Con esto se sabe si una celda está ocupada, cómo borrarla y qué escribir al guardar.
La parte visual (tiles e instancias) es solo una **vista** de este modelo.

> **Diseño de software.** Separar el *modelo* (los datos: el diccionario) de la *vista* (lo que se dibuja) es una de
> las ideas más útiles en programación de interfaces y herramientas. Guardar el nivel no necesita mirar los nodos: lee
> el diccionario.

## Colocar un elemento

[`PlaceLevelElementOnGrid`](../../scripts/LevelEditorManager.gd#L224) sigue siempre tres pasos:

1. **Límites**: si la brocha es jugador, co-jugador o puerta y ya hay el máximo (1, 1, 2), avisa y no hace nada.
2. **Vaciar la celda**: si había algo, lo quita (y descuenta el contador si era jugador o puerta).
3. **Poner lo nuevo**: un tile para plataforma y escalera, una instancia para el resto, nada para el borrador. Y lo
   apunta en el diccionario.

<!-- fuente: scripts/LevelEditorManager.gd -->
```gdscript
		Brush.Door:
			if LevelEditorManager.doorCounter >= 2:
				MuestraAvisoNoSePuedeAnadir("Main.LevelEditor.CantAddElementText.cantAddMoreDoors") # "No se pueden añadir más Puertas"
				return
```

El borrador funciona solo con el paso 2: "colocar nada" después de vaciar. Un truco elegante que también se usa para
vaciar el nivel entero: se selecciona el borrador y se "pinta" cada celda ([`VaciaNivel`](../../scripts/LevelEditorManager.gd#L357)).

Los límites son **reglas de diseño** que el editor impone para que no se puedan crear niveles imposibles de jugar
(¿qué puerta sería el destino con tres puertas?).

## Reutilizar nodos: *object pooling*

Pintar y borrar demonios cien veces crearía y destruiría cien nodos. Crear nodos tiene un coste (memoria, `_ready`,
entrar en el árbol). El editor, en vez de destruir, **desactiva y guarda** la instancia en una pila por brocha, y la
próxima vez que se necesita una, saca la última:

<!-- fuente: scripts/LevelEditorManager.gd -->
```gdscript
static func ObtenInstancia(brush: Brush, prefab: PackedScene, posicion: Vector2) -> Node2D:
	var pila: Array = poolInstancias.get(brush, [])
	if not pila.is_empty():
		var reutilizada: Node2D = pila.pop_back()
		reutilizada.global_position = posicion
		reutilizada.global_rotation = 0.0
		LevelManager._setActive(reutilizada, true)
		return reutilizada
	var nueva := prefab.instantiate() as Node2D
	instance.add_child(nueva)
	nueva.global_position = posicion
```

<!-- fuente: scripts/LevelEditorManager.gd -->
```gdscript
static func DevuelveInstancia(brush: Brush, instancia: Node2D) -> void:
	LevelManager._setActive(instancia, false)
	if not poolInstancias.has(brush):
		poolInstancias[brush] = []
	poolInstancias[brush].push_back(instancia)
```

Es el **pool de objetos**, una técnica básica en juegos con muchas balas, partículas o enemigos. La regla: si un objeto
se crea y se destruye a menudo, recíclalo. Lo importante al reutilizar es **reiniciar su estado** (aquí, posición y
rotación).

Las instancias del editor no son las escenas del juego (no son demonios de verdad, que caerían), sino unas
"brochas" visuales sin comportamiento, en [scenes/prefabs/LevelEditor/](../../scenes/prefabs/LevelEditor/).

## Pintar muchos tiles de una vez

Cargar un nivel coloca hasta 88 elementos, y cada tile con reglas refresca sus 8 vecinos. Hacerlo celda a celda es
lento y además cada refresco intermedio es trabajo perdido. El editor apunta los tiles en un array (un **lote**) y los
pinta todos al final con un solo `SetTilesBlock`, que refresca cada celda afectada una vez:

<!-- fuente: scripts/LevelEditorManager.gd -->
```gdscript
static func PonTile(cellPos: Vector2i, tile: String) -> void:
	if tilesEnLote != null and zonaNivel.has_point(cellPos):
		# GetTilesBlock y SetTilesBlock ordenan las celdas por filas: primero varía x y después y
		var indice := (cellPos.x - zonaNivel.position.x) + (cellPos.y - zonaNivel.position.y) * zonaNivel.size.x
		tilesEnLote[indice] = tile
	else:
		RuleTile.SetTile(instance.editorTilemap, LevelManager._celda(cellPos), tile)
```

La fórmula `x + y × ancho` convierte una posición 2D en un índice de un array 1D: es como se guardan casi todas las
rejillas en memoria. Fuera de un lote (`tilesEnLote == null`), cada clic pinta al momento.

## Guardar y cargar

Guardar es recorrer la rejilla y escribir el código de cada celda, con un borde de plataforma alrededor y el número de
nivel delante, como el formato de [NivelesPC.csv](../../assets/Resources/NivelesPC.csv):

<!-- fuente: scripts/LevelEditorManager.gd -->
```gdscript
	for row in range(24, 16, -1):
		for col in range(0, 11):
			# En la primera columna metemos delante el número de nivel y una P de borde
			if col == 0:
				sb.append(str(GameManager.currentUserLevel))
				sb.append(",P,")
```

El texto se va acumulando en un `PackedStringArray` y se une al final con `"".join(sb)`. Concatenar cadenas una a una
crea muchas copias intermedias; juntar trozos al final es más eficiente (el equivalente del `StringBuilder` de C#).

Se escribe en `user://U{n}.csv` ([`MakeTextFile`](../../scripts/LevelEditorManager.gd#L382)). Cargar es lo contrario:
leer líneas, convertir cada código en una brocha y "pintar" con `PlaceLevelElementOnGrid`, dentro de un lote. La parte
de lectura ([`LeeCeldasDesdeCsv`](../../scripts/LevelEditorManager.gd#L399)) está separada de la de pintar, para poder
probarla sin escena.

La ruta del fichero no se construye a mano: se pide a `PersistenceManager`, igual que cuando se juega el nivel
([LevelEditorManager.gd:331](../../scripts/LevelEditorManager.gd#L331)):

<!-- fuente: scripts/LevelEditorManager.gd -->
```gdscript
	# Como al jugarlo (LevelManager.cargaNivelDesdeCsv): si el port no tiene U{level}.csv, antes se importa el de Unity
	var path := PersistenceManager.instance.RutaNivelDeUsuario(level)
```

[`RutaNivelDeUsuario`](../../scripts/PersistenceManager.gd#L190) copia antes el `U{n}.csv` de la versión Unity si el
port aún no lo tiene (capítulo 11). Al principio el editor construía la ruta por su cuenta y no importaba nada: abría
la rejilla vacía, y al guardar escribía ese nivel vacío encima, así que el de Unity ya no se importaba nunca. Es una
buena lección: **si dos partes del juego leen el mismo fichero, que pasen por la misma función.**

### Probar el nivel

El botón **Jugar** guarda, espera 0,75 s y lanza la transición `enterLevelFromEditorCR`: el `LevelManager` carga el
nivel de usuario con `cargaYDibujaNivelFromEditor` y pasa al estado `InGame`. Al completarlo, en lugar del siguiente
nivel, se vuelve al editor ([LevelManager.gd:750](../../scripts/LevelManager.gd#L750)). Este ciclo **editar → jugar →
volver** en segundos es lo que hace que un editor sea agradable de usar.

Los botones tienen tiempos mínimos distintos entre pulsaciones según lo que hacen (jugar 2 s, guardar 1,5 s, cambiar
de nivel 0,125 s) y siempre dan feedback (se encogen, se vuelven naranjas y suenan) aunque la acción se ignore:

<!-- fuente: scripts/EditorButton.gd -->
```gdscript
func OnMouseDown() -> void:
	spriteRenderer.scale = originalScale * 0.95 # Reducimos un poco el tamaño del botón al pulsarlo
	spriteRenderer.self_modulate = Color(1.0, 0.6, 0.0, 1.0) # Naranja mientras está pulsado
	AudioManager.PlayMenuClip()
```

## Pruébalo tú

1. Entra en el editor (versión completa), dibuja un nivel pequeño con un jugador y un demonio y pulsa Jugar. Luego
   abre `U1.csv` en la carpeta de datos de usuario y compáralo con lo que dibujaste.
2. Intenta poner tres puertas. Busca en [es.txt](../../assets/Resources/I18n/es.txt) el texto del aviso y cámbialo.
3. Ejecuta `godot --headless --path . --fixed-fps 50 --script res://tests/test_editor.gd`.
4. Reto: añade un contador de demonios al editor que muestre cuántos hay colocados. Pista: cuenta en el diccionario
   `levelElements` los elementos con `brush == Brush.Demon`.

## Resumen

- Un editor de niveles en el juego solo tiene que producir el mismo formato de datos que el juego ya lee.
- Pantalla → mundo → local → celda: la cadena de conversiones del clic.
- Modelo (diccionario de celdas) separado de la vista (tiles e instancias).
- *Object pooling* para no crear y destruir nodos sin parar.
- Lotes para pintar muchos tiles con reglas de una vez.

Siguiente: [14. Escenas generadas por código](14-escenas-generadas.md).
