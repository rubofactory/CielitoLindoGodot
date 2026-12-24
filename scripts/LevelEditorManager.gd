## Port de LevelEditorManager.cs: editor de niveles de usuario de Main (estado InLevelEditor). Coloca en la
## rejilla los elementos de la brocha seleccionada (tiles de plataforma y escalera, o instancias de los prefabs de
## brocha), respeta los máximos de jugador, co-jugador y puertas, y carga, guarda y vacía los niveles U{n}.csv.
## Es el nodo LevelEditor de Main; en Unity, el componente de ese GameObject.
class_name LevelEditorManager
extends Node2D

## Brochas del editor; no reordenar (mismo orden que en el original)
enum Brush {
	Platform, Ladder, Rock, Terrain, Demon, Saint, Gargoyle, Player, CoPlayer, Eraser, Door
}

## Brocha activa de la paleta; la elige LevelEditorBrush y la usa PlaceLevelElementOnGrid.
static var selectedBrush: Brush = Brush.Platform

## Tilemap del editor (capa Editor del Grid), donde se pintan plataformas y escaleras.
@export var editorTilemap: TileMapLayer
## Tile de escalera del editor (nombre del asset de Unity en el metadato unity_tiles, como en LevelManager).
@export var ladderTile: String
## Tile de plataforma del editor (RuleTile).
@export var platformTile: String

## Prefabs que se instancian al colocar cada tipo de elemento con su brocha
@export var rockBrushPrefab: PackedScene
@export var terrainBrushPrefab: PackedScene
@export var demonBrushPrefab: PackedScene
@export var gargoyleBrushPrefab: PackedScene
@export var saintBrushPrefab: PackedScene
@export var playerBrushPrefab: PackedScene
@export var coPlayerBrushPrefab: PackedScene
@export var doorBrushPrefab: PackedScene

## Instancia única del editor (la de la escena Main cargada)
static var instance: LevelEditorManager

## Texto con el número del nivel de usuario que se está editando
static var userLevelText: Label
## Aviso de que no se pueden añadir más elementos de un tipo; se muestra y oculta con su visibilidad (el
## MeshRenderer del original) y su texto es el TextMesh
static var cantAddElementText: Label
## StartCoroutine/StopCoroutine del aviso (design D4): cada aviso nuevo incrementa la generación y el anterior,
## al terminar su espera, ya no oculta el texto
static var _generacionAviso: int = 0

## Número de puertas colocadas (máximo 2)
static var doorCounter: int = 0
## Número de jugadores colocados (máximo 1)
static var playerCounter: int = 0
## Número de co-jugadores colocados (máximo 1)
static var coPlayerCounter: int = 0

## Celdas de la rejilla del editor (x de 0 a 10, y de 17 a 24, en celdas de Unity): BoundsInt(0, 17, 0, 11, 8, 1)
const zonaNivel := Rect2i(0, 17, 11, 8)

## Tiles de zonaNivel mientras se vacía o se carga el nivel entero, para pintarlos de una vez con SetTilesBlock
## (design D2). Es null fuera de esas operaciones: entonces cada tile se pinta al momento con SetTile.
static var tilesEnLote = null

## Instancias de prefab desactivadas, por brocha, listas para reutilizarse en lugar de destruirlas y crearlas
static var poolInstancias: Dictionary = {} # Brush -> Array (pila) de Node2D

## Elementos colocados en la rejilla del editor, por celda (x de 0 a 10, y de 17 a 24).
## Sirve para saber si una celda ya está ocupada, para borrarla y para generar el CSV al guardar.
static var levelElements: Dictionary[Vector2i, EditorElement] = {}


## Awake: busca las referencias de la escena, registra el singleton, reinicia el diccionario, los contadores y la
## brocha (plataforma) y carga el nivel de usuario GameManager.currentUserLevel. Si falta alguna referencia de la
## escena, avisa en consola y no carga el nivel.
func _ready() -> void:
	# Se ejecuta antes de comprobar el duplicado, así que un duplicado también sobrescribe las referencias estáticas
	var referenciasEncontradas := findAndLoadReferencedGameObjects()

	if is_instance_valid(instance) and instance != self:
		# Ya existe otro LevelEditorManager: solo puede haber uno, así que se destruye este
		queue_free()
		return

	# Establecemos la referencia estática a este objeto
	instance = self

	# Reiniciamos el diccionario y los contadores
	levelElements = {}
	doorCounter = 0
	playerCounter = 0
	coPlayerCounter = 0
	_generacionAviso += 1 # cantAddElementCoroutine = null
	tilesEnLote = null
	poolInstancias = {}

	# selectedBrush es estático y conserva la brocha de la última visita al editor; al entrar,
	# el selector de la escena empieza sobre la brocha de plataforma
	selectedBrush = Brush.Platform

	if not referenciasEncontradas:
		return

	LoadUserLevelFromCSV(GameManager.currentUserLevel)


## OnApplicationPause(true): guarda en disco los PlayerPrefs (entre ellos el nivel de usuario seleccionado) cuando
## la aplicación pasa a segundo plano. Los botones de nivel siguiente y anterior solo los cambian en memoria.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		PlayerPrefs.Save()


## OnDestroy: guarda en disco los PlayerPrefs al salir de la escena
func _exit_tree() -> void:
	if instance == self:
		PlayerPrefs.Save()


## Obtiene, por grupo (etiqueta), las referencias a objetos que siempre existen en la escena.
## Devuelve true si se han encontrado todas; si falta alguna, la indica en consola y devuelve false.
func findAndLoadReferencedGameObjects() -> bool:
	editorTilemap = BuscaComponentePorEtiqueta("EditorTileMap") as TileMapLayer
	userLevelText = _labelDe(BuscaComponentePorEtiqueta("UserLevelText"), "UserLevelText")
	cantAddElementText = _labelDe(BuscaComponentePorEtiqueta("CantAddElementText"), "CantAddElementText")

	return editorTilemap != null and userLevelText != null and cantAddElementText != null


## GameObject.FindWithTag: primer nodo del grupo, o null (con un error en consola) si no hay ninguno
func BuscaComponentePorEtiqueta(tag: String) -> Node:
	var objeto := get_tree().get_first_node_in_group(tag)
	if objeto == null:
		push_error("LevelEditorManager: no hay ningún GameObject con la etiqueta " + tag)
	return objeto


## TextMesh de un GameObject (Node2D con TextMesh/Label), o null con un error si no lo tiene
static func _labelDe(objeto: Node, tag: String) -> Label:
	if objeto == null:
		return null
	var l := objeto.get_node_or_null("TextMesh/Label") as Label
	if l == null:
		push_error("LevelEditorManager: el GameObject con la etiqueta " + tag + " no tiene TextMesh")
	return l


## Muestra un aviso durante unos segundos y después lo oculta.
## textToShow: texto ya traducido que se muestra; waitSeconds: segundos que el aviso permanece visible.
static func showCantAddElementText(textToShow: String, waitSeconds: float) -> void:
	var generacion := _generacionAviso
	cantAddElementText.text = textToShow
	# Mostramos el texto
	cantAddElementText.visible = true
	# Esperamos un poco
	await instance.get_tree().create_timer(waitSeconds, false).timeout
	if generacion != _generacionAviso or not is_instance_valid(cantAddElementText):
		return # StopCoroutine: otro aviso lo ha sustituido, o la escena ya no existe
	# Ocultamos el texto
	cantAddElementText.visible = false


## Muestra durante 2 segundos el aviso traducido de la clave i18nKey. Si ya había un aviso en pantalla, lo
## sustituye y vuelve a contar los 2 segundos.
static func MuestraAvisoNoSePuedeAnadir(i18nKey: String) -> void:
	_generacionAviso += 1
	showCantAddElementText(I18n.Fields[i18nKey], 2.0)


## Pone un tile en una celda (de Unity) del editorTilemap. Durante un lote (ver IniciaLote) solo lo apunta en
## tilesEnLote; si no, lo pinta al momento. tile: nombre del tile, o "" para vaciar la celda.
static func PonTile(cellPos: Vector2i, tile: String) -> void:
	if tilesEnLote != null and zonaNivel.has_point(cellPos):
		# GetTilesBlock y SetTilesBlock ordenan las celdas por filas: primero varía x y después y
		var indice := (cellPos.x - zonaNivel.position.x) + (cellPos.y - zonaNivel.position.y) * zonaNivel.size.x
		tilesEnLote[indice] = tile
	else:
		RuleTile.SetTile(instance.editorTilemap, LevelManager._celda(cellPos), tile)


## Empieza a apuntar los tiles de zonaNivel en tilesEnLote, partiendo de los que hay ahora (GetTilesBlock), para
## pintarlos todos de una vez en TerminaLote.
static func IniciaLote() -> void:
	var tiles: Array[String] = []
	for y in range(zonaNivel.position.y, zonaNivel.end.y):
		for x in range(zonaNivel.position.x, zonaNivel.end.x):
			tiles.append(RuleTile.GetTile(instance.editorTilemap, LevelManager._celda(Vector2i(x, y))))
	tilesEnLote = tiles


## Pinta de una vez los tiles apuntados desde IniciaLote y vuelve a pintar cada tile al momento.
static func TerminaLote() -> void:
	RuleTile.SetTilesBlock(instance.editorTilemap, LevelManager._bloque(zonaNivel), tilesEnLote)
	tilesEnLote = null


## Devuelve una instancia del prefab de la brocha en la posición (global) indicada: reutiliza una desactivada de
## poolInstancias si la hay y, si no, crea una nueva bajo LevelEditor (design D3), delante de la rejilla.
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
	# El +1 en z del original lo separa del Tilemap: queda detrás de la rejilla para el ratón
	var area := nueva.get_node_or_null("BoxCollider2D") as BoxCollider2DRaton
	var rejilla := instance.editorTilemap.get_node_or_null("BoxCollider2D") as BoxCollider2DRaton
	if area != null:
		area.profundidad = (rejilla.profundidad if rejilla != null else 0.0) + 1.0
	return nueva


## Desactiva una instancia de prefab que se quita del nivel y la guarda en poolInstancias para reutilizarla.
static func DevuelveInstancia(brush: Brush, instancia: Node2D) -> void:
	LevelManager._setActive(instancia, false)
	if not poolInstancias.has(brush):
		poolInstancias[brush] = []
	poolInstancias[brush].push_back(instancia)


## Aplica la brocha selectedBrush a una celda (de Unity) de la rejilla del editor.
## Si la brocha es de jugador, co-jugador o puerta y ya se ha llegado al máximo, muestra un aviso y no hace nada.
## Si no, borra lo que hubiera en la celda (actualizando los contadores) y coloca el nuevo elemento: un tile para
## plataforma y escalera, una instancia de prefab para el resto, y nada para el borrador.
static func PlaceLevelElementOnGrid(cellPos: Vector2i) -> void:
	# Si queremos añadir un jugador, un co-jugador o una puerta y su contador ha llegado al máximo,
	# no añadimos más elementos y lo notificamos
	match LevelEditorManager.selectedBrush:
		Brush.Player:
			if LevelEditorManager.playerCounter >= 1:
				MuestraAvisoNoSePuedeAnadir("Main.LevelEditor.CantAddElementText.cantAddMorePlayers") # "No se pueden añadir más Muertes"
				return
		Brush.CoPlayer:
			if LevelEditorManager.coPlayerCounter >= 1:
				MuestraAvisoNoSePuedeAnadir("Main.LevelEditor.CantAddElementText.cantAddMoreCoPlayers") # "No se pueden añadir más Parcas"
				return
		Brush.Door:
			if LevelEditorManager.doorCounter >= 2:
				MuestraAvisoNoSePuedeAnadir("Main.LevelEditor.CantAddElementText.cantAddMoreDoors") # "No se pueden añadir más Puertas"
				return
		_:
			pass

	# CellToWorld devuelve la esquina inferior izquierda de la celda. Como las celdas miden 2 unidades,
	# sumar 1 en x e y deja el prefab en el centro de la celda. El +1 en z lo pone ObtenInstancia (profundidad).
	var worldPos := LevelManager._aUnity(LevelManager.CellToWorld(instance.editorTilemap, cellPos))
	var positionInWorldFixed := LevelManager._aGodot(Vector2(worldPos.x + 1, worldPos.y + 1))

	# La key de cada celda es un vector con sus coordenadas
	var keyCelda := Vector2i(cellPos.x, cellPos.y)

	# 1. Si ya hay un elemento en la celda, lo eliminamos
	if levelElements.has(keyCelda):
		var editorElement: EditorElement = levelElements[keyCelda]
		# Si es una instancia de un prefab, se devuelve la instancia a la reserva
		if editorElement.type == EditorElement.EditorElementType.Prefab:
			# Si es una puerta, un jugador o un co-jugador, descontamos su contador
			match editorElement.brush:
				Brush.Player:
					playerCounter -= 1
				Brush.CoPlayer:
					coPlayerCounter -= 1
				Brush.Door:
					doorCounter -= 1
				_:
					pass

			DevuelveInstancia(editorElement.brush, editorElement.prefabInstance)
		elif editorElement.type == EditorElement.EditorElementType.Tile:
			PonTile(cellPos, "")
		# Quitamos el elemento del diccionario
		levelElements.erase(keyCelda)

	# 2. Colocamos el elemento gráfico y 3. lo añadimos al diccionario
	var Prefab := EditorElement.EditorElementType.Prefab
	match LevelEditorManager.selectedBrush:
		Brush.Platform:
			# 2. Añadimos el elemento gráfico a la matriz
			PonTile(cellPos, instance.platformTile)
			# 3. Añadimos al diccionario el nuevo elemento
			levelElements[keyCelda] = EditorElement.new(EditorElement.EditorElementType.Tile, Brush.Platform, null)
		Brush.Ladder:
			PonTile(cellPos, instance.ladderTile)
			levelElements[keyCelda] = EditorElement.new(EditorElement.EditorElementType.Tile, Brush.Ladder, null)
		Brush.Eraser:
			pass # El borrador no añade nada: la celda ya se ha vaciado en el paso 1
		Brush.Rock:
			# 2. Añadimos en este caso una instancia del prefab (nueva o reutilizada) que servirá como elemento gráfico
			var rockInstance := ObtenInstancia(Brush.Rock, instance.rockBrushPrefab, positionInWorldFixed)
			# 3. Añadimos al diccionario el nuevo elemento
			levelElements[keyCelda] = EditorElement.new(Prefab, Brush.Rock, rockInstance)
		Brush.Terrain:
			var terrainInstance := ObtenInstancia(Brush.Terrain, instance.terrainBrushPrefab, positionInWorldFixed)
			levelElements[keyCelda] = EditorElement.new(Prefab, Brush.Terrain, terrainInstance)
		Brush.Demon:
			var demonInstance := ObtenInstancia(Brush.Demon, instance.demonBrushPrefab, positionInWorldFixed)
			levelElements[keyCelda] = EditorElement.new(Prefab, Brush.Demon, demonInstance)
		Brush.Gargoyle:
			var gargoyleInstance := ObtenInstancia(Brush.Gargoyle, instance.gargoyleBrushPrefab, positionInWorldFixed)
			levelElements[keyCelda] = EditorElement.new(Prefab, Brush.Gargoyle, gargoyleInstance)
		Brush.Saint:
			var saintInstance := ObtenInstancia(Brush.Saint, instance.saintBrushPrefab, positionInWorldFixed)
			levelElements[keyCelda] = EditorElement.new(Prefab, Brush.Saint, saintInstance)
		Brush.Player:
			var playerInstance := ObtenInstancia(Brush.Player, instance.playerBrushPrefab, positionInWorldFixed)
			levelElements[keyCelda] = EditorElement.new(Prefab, Brush.Player, playerInstance)
			# Jugador, co-jugador y puerta llevan la cuenta para respetar sus máximos
			playerCounter += 1
		Brush.CoPlayer:
			var coPlayerInstance := ObtenInstancia(Brush.CoPlayer, instance.coPlayerBrushPrefab, positionInWorldFixed)
			levelElements[keyCelda] = EditorElement.new(Prefab, Brush.CoPlayer, coPlayerInstance)
			coPlayerCounter += 1
		Brush.Door:
			var doorInstance := ObtenInstancia(Brush.Door, instance.doorBrushPrefab, positionInWorldFixed)
			levelElements[keyCelda] = EditorElement.new(Prefab, Brush.Door, doorInstance)
			doorCounter += 1
		_:
			pass


## Carga en la rejilla el nivel de usuario U{level}.csv (si existe; si no, la deja vacía), pone su número en
## userLevelText y conserva la brocha seleccionada. Lo pinta todo de una vez con un lote de tiles.
static func LoadUserLevelFromCSV(level: int) -> void:
	var brochaSeleccionada := selectedBrush

	IniciaLote()
	VaciaNivel() # vacía la rejilla y el diccionario

	userLevelText.text = I18n.Fields["Main.LevelEditor.UserLevelText.text.userLevel"] + str(level) # "Nivel: U" + level

	# Como al jugarlo (LevelManager.cargaNivelDesdeCsv): si el port no tiene U{level}.csv, antes se importa el de Unity
	var path := PersistenceManager.instance.RutaNivelDeUsuario(level)

	if FileAccess.file_exists(path):
		CargaCeldasDesdeCsv(LeeLineas(path))

	# Se pinta lo cargado y se vuelve a pintar cada tile al momento (el finally del original)
	TerminaLote()
	selectedBrush = brochaSeleccionada


## Coloca en la rejilla las celdas de las líneas de un U{n}.csv (LeeCeldasDesdeCsv), en el orden del fichero
static func CargaCeldasDesdeCsv(dataLines: PackedStringArray) -> void:
	var celdas := LeeCeldasDesdeCsv(dataLines)
	for celda in celdas:
		selectedBrush = celdas[celda]
		PlaceLevelElementOnGrid(celda)


## Vacía la rejilla del nivel que se está editando (botón borrar) sin tocar su fichero.
static func ClearUserLevel() -> void:
	IniciaLote()
	VaciaNivel()
	TerminaLote()


## Quita todos los elementos de la rejilla y del diccionario, celda a celda con el borrador, y conserva la brocha
static func VaciaNivel() -> void:
	var brochaSeleccionada := selectedBrush

	# El borrador vacía la celda porque PlaceLevelElementOnGrid primero borra y después coloca
	selectedBrush = Brush.Eraser

	# Recorre las mismas celdas que LoadUserLevelFromCSV, con los mismos índices i y j que las líneas y columnas del CSV
	for i in range(1, 10 - 1):
		for j in range(2, 14 - 1):
			var cellPosX := j - 2
			var cellPosY := 25 - i
			PlaceLevelElementOnGrid(Vector2i(cellPosX, cellPosY))

	selectedBrush = brochaSeleccionada


## Guarda el nivel que se está editando en Application.persistentDataPath/U{n}.csv, donde n es
## GameManager.currentUserLevel. Sobrescribe el fichero si ya existe.
static func SaveCurrentUserLevel() -> void:
	var userLevelFileName := "U" + str(GameManager.currentUserLevel) + ".csv"
	MakeTextFile(userLevelFileName, generateLevelCSVString())


## Escribe content en Application.persistentDataPath/filename. Crea el fichero si no existe y lo sobrescribe
## si ya existe. Como File.WriteAllText: UTF-8 sin BOM, el texto tal cual.
static func MakeTextFile(filename: String, content: String) -> void:
	var path := PersistenceManager.instance.carpetaDatos.path_join(filename)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("LevelEditorManager: no se pudo escribir %s. %s" % [path, error_string(FileAccess.get_open_error())])
		return
	f.store_string(content)
	f.close()


## Parte de CargaCeldasDesdeCsv que no es visual (design formato-niveles D4): devuelve la brocha de cada celda
## de las líneas de un fichero U{n}.csv, en el orden del fichero. CargaCeldasDesdeCsv recorre este diccionario
## con PlaceLevelElementOnGrid.
## Se saltan la primera y la última línea (borde de P) y, en cada línea, las columnas 0 (número de nivel),
## 1 y la última (borde de P). La línea i va a la celda y = 25 - i (de 24 a 17) y la columna j a x = j - 2
## (de 0 a 10). Un fichero editado a mano con más líneas o columnas da celdas fuera de esos rangos, como en
## el original.
static func LeeCeldasDesdeCsv(dataLines: PackedStringArray) -> Dictionary[Vector2i, Brush]:
	var celdas: Dictionary[Vector2i, Brush] = {}
	for i in range(1, dataLines.size() - 1):
		var data := dataLines[i].split(",")
		for j in range(2, data.size() - 1):
			# Valor leído del CSV, sin espacios al final. Si el código no se reconoce, la celda se queda vacía.
			var brocha: Brush
			match data[j].strip_edges(false, true):
				"P": brocha = Brush.Platform
				"L": brocha = Brush.Ladder
				"T": brocha = Brush.Terrain
				"R": brocha = Brush.Rock
				"D": brocha = Brush.Demon
				"G": brocha = Brush.Gargoyle
				"S": brocha = Brush.Saint
				"PL": brocha = Brush.Player
				"CP": brocha = Brush.CoPlayer
				"DR": brocha = Brush.Door
				_: brocha = Brush.Eraser
			celdas[Vector2i(j - 2, 25 - i)] = brocha
	return celdas


## Líneas de un fichero como File.ReadAllLines: quita el BOM, parte por "\r\n", "\n" o "\r" y un salto de
## línea final no da una última línea vacía.
static func LeeLineas(path: String) -> PackedStringArray:
	var texto := FileAccess.get_file_as_string(path)
	if not texto.is_empty() and texto.unicode_at(0) == 0xFEFF: # sin literal "\uFEFF": ver LevelManager._quitaBOM
		texto = texto.substr(1)
	texto = texto.replace("\r\n", "\n").replace("\r", "\n")
	var lineas := texto.split("\n")
	if texto.ends_with("\n") or texto.is_empty():
		lineas.resize(lineas.size() - 1)
	return lineas


## Genera el texto del U{n}.csv del nivel que se está editando: 10 líneas de 14 columnas con el número de
## nivel delante, borde de P y las 11 x 8 celdas del editor.
static func generateLevelCSVString() -> String:
	var levelCSVString := ""

	var sb := PackedStringArray()

	# Metemos una primera fila de P
	sb.append(str(GameManager.currentUserLevel))
	sb.append(",P,P,P,P,P,P,P,P,P,P,P,P,P\n")

	# Filas de la celda y = 24 (arriba) a y = 17 (abajo) y columnas x = 0 a 10
	for row in range(24, 16, -1):
		for col in range(0, 11):
			# En la primera columna metemos delante el número de nivel y una P de borde
			if col == 0:
				sb.append(str(GameManager.currentUserLevel))
				sb.append(",P,")

			# Si la celda está vacía no metemos nada
			var keyCelda := Vector2i(col, row)
			var editorElement: EditorElement = levelElements.get(keyCelda)
			if editorElement != null:
				# Añadimos el código de celda del elemento
				match editorElement.brush:
					Brush.Platform:
						sb.append("P")
					Brush.Ladder:
						sb.append("L")
					Brush.Eraser:
						pass # No añadimos nada en este caso
					Brush.Rock:
						sb.append("R")
					Brush.Terrain:
						sb.append("T")
					Brush.Demon:
						sb.append("D")
					Brush.Gargoyle:
						sb.append("G")
					Brush.Saint:
						sb.append("S")
					Brush.Player:
						sb.append("PL")
					Brush.CoPlayer:
						sb.append("CP")
					Brush.Door:
						sb.append("DR")
					_:
						pass

			# Ponemos una coma en todo caso
			sb.append(",")
			# En la última columna metemos una P de borde y un salto de línea
			if col == 10:
				sb.append("P\n")

	# Metemos una última fila de P
	sb.append(str(GameManager.currentUserLevel))
	sb.append(",P,P,P,P,P,P,P,P,P,P,P,P,P\n")

	levelCSVString = "".join(sb)
	return levelCSVString
