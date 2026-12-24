## Port de LevelManager.cs: carga, dibujo y borrado de los niveles de Main, selector de niveles, textos de la
## partida y transiciones con el telón (cambio main-escena-y-niveles; la lectura del CSV es de formato-niveles).
## El contador de enemigos y la victoria (restaUnDemonYEvaluaEstado, evaluaEstado) son de elementos-de-nivel.
## El modo arcade (temporizador, truenos, game over y fin del arcade) y GodGoku son de modo-arcade-y-finales.
## Como en C#, casi todo es estático y se usa desde otros scripts: LevelManager.siguienteNivel(), LevelManager.nivel...
## Coordenadas: las celdas de las funciones son las de Unity (y hacia arriba); _celda() las pasa a Godot.
class_name LevelManager
extends Node

## Se guardan como enteros en levelsStatusPC.json: no reordenar
enum LevelRanking {
	Gold, Silver, Copper, NotRanked
}

## Se guardan como enteros en levelsStatusPC.json: no reordenar
enum LevelResolution {
	Resolved, Pending, NotPlayed
}

const RUTA_NIVELES_PC: String = "res://assets/Resources/NivelesPC.csv"
const PX: float = 16.0 # píxeles por unidad de Unity

@export var MainCamera: Camera2D

## GodGoku (Sprite2D en la capa que no recibe la luz global, design D3 de modo-arcade-y-finales)
@export var godGoku: Node2D
## Distancia horizontal, en unidades de mundo, a la que GodGoku golpea a un NPC mientras cruza la pantalla
## de derecha a izquierda: el NPC cae cuando GodGoku está a esta distancia o menos a su derecha, o ya lo ha pasado.
@export var godGokuKillDistance: float = 4.0
## Global Light 2D -> CanvasModulate (D3): solo cambia durante el cruce de GodGoku
@export var globalLight: CanvasModulate

## Esta clase es un singleton (de escena: no persiste entre escenas)
static var instance: LevelManager

static var nivel: int = 1 #nivel actual

@export var numberSelectPrefab: PackedScene #prefab del numero de nivel

@export var selectorPrefab: PackedScene # prefab del recuadro selector de nivel
var selector: Node2D #referencia al recuadro selector de nivel, resultante de la instancia del prefab

var levelInput: GameInputManager #gestiona los inputs sobre la UI del selector de niveles

## progreso de los niveles (índice = nivel - 1); lo carga Start. Máximo de 300, aunque el juego tendrá siempre menos
static var levelStatusArray: Array = []

static var terrainTilemap: TileMapLayer
static var laddersTilemap: TileMapLayer
static var platformTilemap: TileMapLayer
static var backgroundTilemap: TileMapLayer

@export_group("Tiles Construccion Nivel")
## Tiles por su nombre de asset de Unity (metadato unity_tiles del TileSet; ver RuleTile.gd)
@export var ladderTile: String = "Ladders2"
@export var platformTile: String = "PlatformsRuleTileGrey"
@export var backgroundTile: String = "Background_Grey"
@export var backgroundGreenTile: String = "Background_Green"

@export_group("Prefabs Construccion Nivel")
@export var rockPrefab: PackedScene
@export var terrainPrefab: PackedScene
@export var doorPrefab: PackedScene
@export var candlePrefab: PackedScene
@export var mark1Prefab: PackedScene
@export var spiderWebLeftPrefab: PackedScene
@export var spiderWebRightPrefab: PackedScene
@export var pileOfBonesBigPrefab: PackedScene
@export var pileOfBonesSmallPrefab: PackedScene
@export var pileOfBonesLeftPrefab: PackedScene
@export var pileOfBonesRightPrefab: PackedScene
@export var demonPrefab: PackedScene
@export var saintPrefab: PackedScene
@export var gargoylePrefab: PackedScene
@export_group("")

## Text de uGUI -> Label; Text.enabled -> visible
static var levelText: Label #Texto que muestra el numero de nivel ingame
static var demonsText: Label #Texto que muestra el nummero de demonios ingame
static var selectLevelText: Label
static var levelStatusText: Label

#UI del modo arcade: opcional; si falta algún objeto (arcadeUIDisponible), el arcade se juega en modo historia
static var timerText: Label #temporizador del modo arcade
static var timerTextAnimator: AnimationPlayer #se activa al bajar de panicThreshold segundos
static var addedTimeText: Label #rótulo temporal "+ 30" / "- 10"
static var thunderImage: TextureRect #icono del trueno (GodGoku disponible)
static var numberOfThundersText: Label #truenos disponibles, "x3"
static var numberOfThundersTextAnimator: AnimationPlayer #solo se anima al ganar un trueno
static var arcadeUIDisponible: bool #true si Main tiene todos los objetos de la UI del arcade

static var levelInGameStatus: int = 0 #0 In progress, 1 Complete. Estado de nivel ingame

## TextMesh "¡Nivel completado!": Node2D del GameObject; MeshRenderer.enabled -> visible del Label, TextMesh -> Label
static var levelCompletedText: Node2D
static var levelCompletedTextMeshRenderer: Label
static var levelCompletedTextTextMesh: Label

## datos del nivel cargado por cargaNivelDesdeCsv (Objeto de carga de datos desde fichero)
static var levelDTO: LevelDTO

## NivelesPC.csv partido en líneas; se lee una vez por sesión
static var lineasNivelesPC: PackedStringArray = PackedStringArray()

#zona de juego de los tilemaps (celdas de Unity x 1-13, y 1-10), que clearLevel borra de una vez
const zonaDeJuego: Rect2i = Rect2i(1, 1, 13, 10)
## demonios y santos vivos en la pantalla; util para determinar si se ha completado el nivel
static var demonsAlive: int = 0

#bloqueo del selector para no lanzar n corutinas
var selectorLock: bool = false
#variables para controlar la pulsacion repetida del boton de enter o de salida "Q"
var initialtime: float = 0
var waitingSecondsInPulsations: float = 1.0

var frameInterval: int = 4 #comprobamos cada 4 frames
var _startHecho: bool = false # Start se ejecuta una vez, antes del primer Update

## Fila superior del nivel en el grid: la fila r del csv se pinta en la celda y = filaSuperiorY - r
const filaSuperiorY: int = 10

#Personaje y co-personaje; se buscan por grupo la primera vez y se reutilizan en cada carga de nivel
static var playerTransform: Node2D
static var coPlayerTransform: Node2D

static var loadFromEditor: bool = false


static func _static_init() -> void:
	levelStatusArray.resize(300)


## True si el nivel cargado tiene co-jugador (celda CP). Si no lo tiene, el co-jugador se aparca fuera de pantalla
static func levelHasCoPlayer() -> bool:
	return levelDTO != null and levelDTO.coPlayer != null


## Puertas (DR) instanciadas en el nivel cargado, o null si no hay nivel
static func doorsInstances() -> Variant:
	if levelDTO == null:
		return null
	return levelDTO.doorsInstancesList


## Registra una luz celestial instanciada por un santo para que clearLevel la destruya al cambiar de nivel.
## Si no hay nivel cargado, destruye la luz en el momento.
static func registraLuzCelestial(luz: Node) -> void:
	if levelDTO == null:
		luz.queue_free()
		return
	levelDTO.celestialLightsInstancesList.append(luz)


## Time.time de Unity: segundos de juego al empezar el fotograma (GameManager.time)
static func tiempo() -> float:
	return GameManager.time


# --- Ciclo de vida ---

## Awake; Start se llama diferido, cuando ya han hecho su Awake (_ready) el resto de nodos de la escena
func _ready() -> void:
	#Controlamos si ya existe otra instancia...
	if instance != null and is_instance_valid(instance) and instance != self:
		#...si existe nos destruimos y salimos: solo puede haber un LevelManager
		queue_free()
		return

	instance = self

	#Busca en la escena y carga los nodos que el LevelManager va a usar.
	#Va después de la comprobación para que un duplicado no sobrescriba las referencias estáticas
	findAndLoadReferencedGameObjects()

	if GameManager.arcadeMode and not arcadeUIDisponible:
		push_error("LevelManager: Main no tiene la UI del modo arcade; se juega en modo historia")
		GameManager.arcadeMode = false
	if GameManager.arcadeMode:
		nivel = 1 #el arcade empieza siempre en el primer nivel
		GameManager.gameOver = false
	else:
		nivel = GameManager.currentLevel
	if GameManager.gamePlatform == GameManager.GamePlatform.PC:
		GameManager.MobileInputCanvasEnabled(false)
		showPCControlsInfo(true)
	elif GameManager.gamePlatform == GameManager.GamePlatform.Mobile:
		showPCControlsInfo(false)
	Start.call_deferred()


func _exit_tree() -> void:
	if instance == self:
		instance = null


static func showPCControlsInfo(show: bool) -> void:
	if show:
		if GameManager.currentGameState == GameManager.GameState.InGame:
			if GameManager.players == 1:
				GameManager.pcControlsInfo = GameManager.PCControlsInfo.InGameOnePlayer
			elif GameManager.players == 2:
				GameManager.pcControlsInfo = GameManager.PCControlsInfo.InGameWithCoPlayer
		elif GameManager.currentGameState == GameManager.GameState.InLevelSelector:
			GameManager.pcControlsInfo = GameManager.PCControlsInfo.InLevelSelector
	else:
		GameManager.pcControlsInfo = GameManager.PCControlsInfo.None


## Busca en la escena y carga los nodos que el levelmanager va a usar. Si falta algún grupo (tag) en la escena,
## buscaPorTag registra un error con su nombre.
func findAndLoadReferencedGameObjects() -> void:
	platformTilemap = buscaPorTag("PlatformsTileMap") as TileMapLayer
	laddersTilemap = buscaPorTag("LaddersTileMap") as TileMapLayer
	terrainTilemap = buscaPorTag("TerrainTileMap") as TileMapLayer
	backgroundTilemap = buscaPorTag("BackgroundTileMap") as TileMapLayer
	levelText = buscaPorTag("LevelText") as Label
	demonsText = buscaPorTag("DemonsText") as Label

	selectLevelText = buscaPorTag("SelectLevelText") as Label
	selectLevelText.text = I18n.Fields["Main.InGameCanvas.SelectLevelText.text.chooseLevel"]

	levelStatusText = buscaPorTag("LevelStatusText") as Label
	levelCompletedText = buscaPorTag("LevelCompletedText") as Node2D
	levelCompletedTextMeshRenderer = levelCompletedText.get_node("TextMesh/Label") as Label
	levelCompletedTextTextMesh = levelCompletedTextMeshRenderer

	#UI del modo arcade: opcional, para que Main funcione en modo historia aunque falte
	timerText = buscaOpcionalPorTag("TimerText") as Label
	timerTextAnimator = timerText.get_node_or_null("AnimationPlayer") as AnimationPlayer if timerText != null else null
	addedTimeText = buscaOpcionalPorTag("AddedTimeText") as Label
	numberOfThundersText = buscaOpcionalPorTag("NumberOfThundersText") as Label
	numberOfThundersTextAnimator = numberOfThundersText.get_node_or_null("AnimationPlayer") as AnimationPlayer if numberOfThundersText != null else null
	thunderImage = buscaOpcionalPorTag("ThunderImage") as TextureRect
	arcadeUIDisponible = timerText != null and timerTextAnimator != null and addedTimeText != null \
			and numberOfThundersText != null and numberOfThundersTextAnimator != null and thunderImage != null


## GameObject.FindWithTag: el primer nodo activo del grupo (un GameObject inactivo no se encuentra;
## en Godot, un nodo inactivo tiene el procesado desactivado, ver tools/construir_main.gd)
static func _buscaActivoPorGrupo(tag: String) -> Node:
	var arbol := Engine.get_main_loop() as SceneTree
	for n in arbol.get_nodes_in_group(tag):
		if n.can_process():
			return n
	return null


## Como buscaPorTag, pero para objetos opcionales: si no hay objeto, avisa y devuelve null
static func buscaOpcionalPorTag(tag: String) -> Node:
	var encontrado := _buscaActivoPorGrupo(tag)
	if encontrado == null:
		push_warning("LevelManager: falta el objeto del modo arcade con el tag " + tag)
	return encontrado


## Busca un nodo por grupo (tag) y, si no lo encuentra, registra un error con el nombre del grupo.
static func buscaPorTag(tag: String) -> Node:
	var encontrado := _buscaActivoPorGrupo(tag)
	if encontrado == null:
		push_error("LevelManager: no hay ningún nodo con el tag " + tag + " en la escena")
	return encontrado


## Método unity start (antes del primer Update: lo llama el primero de _process o la llamada diferida de _ready)
func Start() -> void:
	if _startHecho:
		return
	_startHecho = true
	#if UNITY_EDITOR: al lanzar Main directamente desde el editor de Godot (F6), sin pasar por Title
	if OS.has_feature("editor_runtime"):
		#currentLevel valdría 1 y, al cargar el nivel, se guardaría 1 como último nivel cargado.
		#En ese caso seguimos en el último nivel guardado.
		if not GameManager.currentLevelLeidoDelProgreso and not GameManager.arcadeMode:
			GameManager.currentLevel = PersistenceManager.instance.ultimoNivelCargado()
			GameManager.currentLevelLeidoDelProgreso = true
			nivel = GameManager.currentLevel
		#sin pasar por Title el estado sigue en InTitle: empezamos en partida para colocar la cámara y dar el control
		if GameManager.currentGameState == GameManager.GameState.InTitle:
			GameManager.currentGameState = GameManager.GameState.InGame

	AudioManager.SetLevelMusicPitch(1.0) #puede venir de un game over con la música acelerada
	if arcadeUIDisponible:
		muestraUIArcade(false)

	levelInput = GameInputManager.instance
	if GameManager.currentGameState == GameManager.GameState.InGame:
		#Posicionamos la cámara sobre el nivel a jugar
		_colocaCamara(15, 12)
		if GameManager.arcadeMode:
			muestraUIArcade(true)
	elif GameManager.currentGameState == GameManager.GameState.InLevelSelector:
		#Posicionamos la cámara en el selector de niveles
		_colocaCamara(15, _aUnity(getPosicionCursor(nivel)).y)
	elif GameManager.currentGameState == GameManager.GameState.InLevelEditor:
		#Posicionamos la cámara en el editor de niveles
		_colocaCamara(16, 42)

	openCurtainsFromTitle(40.0) # abrimos las cortinas desde la carga

	#Cargamos los datos persistidos de los niveles
	levelStatusArray = PersistenceManager.instance.CargarProgresoDeNiveles().levelStatusArray

	#modo arcade: contadores a cero, 3 truenos y temporizador en marcha
	if GameManager.arcadeMode:
		GameManager.arcadeModeLevelsCounter = 0
		GameManager.arcadeModeDaemonsCounter = 0
		GameManager.arcadeModeThundersAvailable = 3 #3 truenos al empezar
		numberOfThundersSetNumber(GameManager.arcadeModeThundersAvailable)
		startTimer()

	cargaYDibujaNivel()
	dibujaSelectorDeNiveles()
	posicionaCursor(nivel)

	if GameManager.currentGameState == GameManager.GameState.InGame:
		AudioManager.PlayLevelMusic()


## Método unity Update
func _process(_delta: float) -> void:
	if not _startHecho:
		Start()
	#Procesamos las entradas del interfaz si estamos en el selector de niveles
	if GameManager.currentGameState == GameManager.GameState.InLevelSelector:
		ProcessSelectorMovement()
		if Engine.get_process_frames() % frameInterval == 0: #código que se ejecuta cada N frames
			levelText.visible = false
			demonsText.visible = false
			selectLevelText.visible = true
	elif GameManager.currentGameState == GameManager.GameState.InGame:
		if Engine.get_process_frames() % frameInterval == 0: #código que se ejecuta cada N frames
			levelText.visible = true
			demonsText.visible = true
			selectLevelText.visible = false
	elif GameManager.currentGameState == GameManager.GameState.InLevelEditor:
		if Engine.get_process_frames() % frameInterval == 0: #código que se ejecuta cada N frames
			levelText.visible = false
			demonsText.visible = false
			selectLevelText.visible = false
		if levelInput.keyExit and (tiempo() > initialtime + waitingSecondsInPulsations):
			initialtime = tiempo() #si hacemos alguna acción reseteamos el contador de tiempo de accion
			ExitToTitle()
			GameManager.currentMenuItem = GameManager.MenuItem.LevelEditor
			GameManager.currentGameState = GameManager.GameState.InTitle


static func ExitToTitle() -> void:
	if GameManager.arcadeMode:
		instance.stopTimer() #que no salte el game over mientras se cierran las cortinas
	instance.closeCurtainsAndExit(40.0)


# --- Selector de niveles: entrada ---

## Procesamos las entradas y colocamos la cámara siguiendo el selector
func ProcessSelectorMovement() -> void:
	var nivelDePartida := nivel #nivelAnterior en el original: en GDScript taparía la función nivelAnterior()

	if levelInput.keyExit and (tiempo() > initialtime + waitingSecondsInPulsations):
		initialtime = tiempo() #si hacemos alguna acción reseteamos el contador de tiempo de accion
		AudioManager.PlayMenuClip()
		ExitToTitle()
		GameManager.currentMenuItem = GameManager.MenuItem.SelectLevel
		GameManager.currentGameState = GameManager.GameState.InTitle
	if levelInput.keyRight and not selectorLock:
		AudioManager.PlayMenuClip()
		if nivel < GameManager.nivelMax:
			nivel += 1
			selectorLock = true
			moveCursorCR(nivelDePartida, nivel)
	if levelInput.keyLeft and not selectorLock:
		AudioManager.PlayMenuClip()
		if nivel > GameManager.nivelMin:
			nivel -= 1
			selectorLock = true
			moveCursorCR(nivelDePartida, nivel)
	if levelInput.keyUp and not selectorLock:
		AudioManager.PlayMenuClip()
		if nivel >= GameManager.nivelMin + 4:
			nivel = nivel - 4 #la matriz es de 4 celdas de ancho
			selectorLock = true
			moveCursorCR(nivelDePartida, nivel)
	if levelInput.keyDown and not selectorLock:
		AudioManager.PlayMenuClip()
		if nivel <= GameManager.nivelMax - 4:
			nivel = nivel + 4
			selectorLock = true
			moveCursorCR(nivelDePartida, nivel)

	if levelInput.keyEnter and (tiempo() > initialtime + waitingSecondsInPulsations):
		initialtime = tiempo() #si hacemos alguna acción reseteamos el contador de tiempo de accion
		AudioManager.PlayMenuClip()
		instance.enterLevelCurtains("enterLevelFromSelectorCR")


# --- Carga de niveles ---

## Limpia el nivel actual, carga desde csv el nivel actual del manager, lo dibuja y establece el control en el mainplayer
static func cargaYDibujaNivel() -> void:
	loadFromEditor = false
	clearLevel()
	levelCompletedTextMeshRenderer.visible = false
	levelInGameStatus = 0 # in progress
	actualizaTextoEstado()
	levelDTO = null #borramos los datos del nivel actual
	cargaNivelDesdeCsv(nivel, false)
	dibujaNivel()
	levelText.text = I18n.Fields["Main.InGameCanvas.LevelText.text.level"] + str(nivel) #"Nivel: "+ nivel
	GameManager.setPlayerControlIDToMainPlayer() #Establecemos el control en el mainPlayer


static func cargaYDibujaNivelFromEditor(userLevel: int) -> void:
	loadFromEditor = true
	clearLevel()
	levelCompletedTextMeshRenderer.visible = false
	levelInGameStatus = 0 # in progress
	actualizaTextoEstado()
	levelDTO = null #borramos los datos del nivel actual
	cargaNivelDesdeCsv(userLevel, true)
	dibujaNivel()
	levelText.text = I18n.Fields["Main.InGameCanvas.LevelText.text.userLevel"] + str(userLevel) #"Nivel: U" + userLevel
	GameManager.setPlayerControlIDToMainPlayer() #Establecemos el control en el mainPlayer


## Pasa el juego al siguiente nivel
static func siguienteNivel() -> void:
	if GameManager.arcadeMode:
		#nivelMax ya tiene en cuenta la licencia: en la versión Lite el arcade termina en nivelMaxInFreeMode
		if nivel == GameManager.nivelMax:
			cargaEscenaFinArcade("EndingArcadeMode")
			return #no cargamos un nivel que se destruiría con la escena
		nivel += 1
		instance.startTimer()
		cargaYDibujaNivel()
		return
	if nivel == GameManager.nivelMax:
		#contamos en memoria: levelStatusArray ya incluye el nivel recién completado y el fichero aún no
		if nivelesCompletadosEnMemoria() == GameManager.nivelMax:
			if GameManager.gameLicense == GameManager.GameLicense.Pay:
				SceneManager.LoadScene("Ending10")
			elif GameManager.gameLicense == GameManager.GameLicense.Free:
				SceneManager.LoadScene("Ending10Free")
		else:
			nivel = GameManager.nivelMin
	else:
		nivel += 1
	instance.posicionaCursor(nivel)
	cargaYDibujaNivel()


## Cuenta los niveles del modo historia resueltos según el progreso en memoria (levelStatusArray),
## que ya incluye el nivel recién completado; el fichero de progreso no lo guarda hasta cargar el siguiente
static func nivelesCompletadosEnMemoria() -> int:
	var completados := 0
	for i in GameManager.nivelMax:
		if levelStatusArray[i] != null and levelStatusArray[i].levelState == LevelResolution.Resolved:
			completados += 1
	return completados


## Se usa para ser llamado desde un invoke
func invokeSiguienteNivel() -> void:
	siguienteNivel()


## Avanza al siguiente nivel por completar
static func siguienteNivelNoCompletado() -> void:
	nivel = PersistenceManager.instance.primerNivelNoCompletado()
	if nivel == -1: #-1: no queda ningún nivel sin completar
		nivel = GameManager.nivelMin
	instance.posicionaCursor(nivel)
	if GameManager.arcadeMode:
		instance.startTimer()
	cargaYDibujaNivel()


## Se usa para ser llamado desde un invoke
func invokeSiguienteNivelNoCompletado() -> void:
	siguienteNivelNoCompletado()


## Pasa al nivel anterior
static func nivelAnterior() -> void:
	if nivel == GameManager.nivelMin:
		nivel = GameManager.nivelMax
	else:
		nivel -= 1
	instance.posicionaCursor(nivel)
	if GameManager.arcadeMode:
		instance.startTimer()
	cargaYDibujaNivel()


## Con este metodo vamos a crear objetos de nivel, cargando los datos de un csv
## nivelACargar: número de nivel a cargar del csv. isUserLevel: si es un nivel de usuario U{n}.csv.
static func cargaNivelDesdeCsv(nivelACargar: int, isUserLevel: bool) -> void:
	#Valor leido de csv
	var valueFromCsv: String

	var dataLines: PackedStringArray
	if isUserLevel:
		var path := PersistenceManager.instance.RutaNivelDeUsuario(nivelACargar)
		if FileAccess.file_exists(path):
			dataLines = _quitaBOM(FileAccess.get_file_as_string(path)).split("\n")
		else:
			#sin fichero se carga un nivel vacío en lugar de lanzar una excepción
			push_error("LevelManager: no existe el nivel de usuario " + path)
			dataLines = PackedStringArray()
	else:
		#NivelesPC.csv se parte en líneas una sola vez por sesión
		if lineasNivelesPC.is_empty():
			lineasNivelesPC = _quitaBOM(FileAccess.get_file_as_string(RUTA_NIVELES_PC)).split("\n")
		dataLines = lineasNivelesPC

	var numeroDeNivel := -1

	#construimos el objeto de carga
	levelDTO = LevelDTO.new()

	var lineaDentroDeNivel := 0 # fila del nivel que se está leyendo; es la fila r del DTO (celda y = 10 - r)

	#vamos recorriendo el fichero y vamos leyendo los datos de linea
	for i in dataLines.size():
		var data := dataLines[i].split(",")
		#si la columna 0 no es un número se mantiene el número de nivel de la línea anterior
		#(por eso la línea separadora ",,,," que hay tras cada nivel cuenta como su fila 10)
		var numeroLeido: Variant = _tryParseInt(data[0])
		if numeroLeido != null:
			numeroDeNivel = numeroLeido
		if numeroDeNivel == nivelACargar:
			levelDTO.number = numeroDeNivel
		#leemos 15 columnas máximo del csv: la de índice 14 (vacía en NivelesPC.csv) también es fondo
		var dataLength := data.size()
		if dataLength > 15:
			dataLength = 15
		if numeroDeNivel == nivelACargar:
			for j in range(1, dataLength):
				#Pintamos el fondo
				levelDTO.backgroundList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
				#quitamos espacios en blanco del final de la cadena (TrimEnd)
				valueFromCsv = data[j].strip_edges(false, true)
				match valueFromCsv:
					"P":
						levelDTO.platformsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"L":
						levelDTO.laddersList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"T":
						levelDTO.terrainsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"R":
						levelDTO.rocksList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"DR":
						levelDTO.doorsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"CD":
						levelDTO.candlesList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"M1":
						levelDTO.mark1List.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"SPWL":
						levelDTO.spiderWebLeftList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"SPWR":
						levelDTO.spiderWebRightList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"POBB":
						levelDTO.pileOfBonesBigList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"POBS":
						levelDTO.pileOfBonesSmallList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"POBL":
						levelDTO.pileOfBonesLeftList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"POBR":
						levelDTO.pileOfBonesRightList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"D":
						levelDTO.demonsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
						demonsAlive += 1
					"S":
						levelDTO.saintsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
						demonsAlive += 1
					"G":
						levelDTO.gargoylesList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
						demonsAlive += 1
					"PL":
						levelDTO.player = LevelElementDTO.new(lineaDentroDeNivel, j)
					"CP":
						levelDTO.coPlayer = LevelElementDTO.new(lineaDentroDeNivel, j)
					_:
						pass # texto no parseado: la celda queda solo como fondo
			lineaDentroDeNivel += 1
	#fin del for
	#Establecemos el nivel a cargar como el último nivel cargado
	if not isUserLevel and not GameManager.arcadeMode:
		#Persistimos el progreso de niveles si no estamos en un nivel de usuario ni en el modo arcade
		PersistenceManager.instance.GuardarProgresoDeNiveles(levelStatusArray, nivelACargar)
	actualizaTextoDemons()


## int.TryParse con el estilo por defecto de .NET (NumberStyles.Integer): espacios delante y detrás, signo
## opcional y dígitos, dentro del rango de Int32. Devuelve el número o null si no es válido.
static func _tryParseInt(s: String) -> Variant:
	var blancos := " \t\n\v\f\r"
	var ini := 0
	var fin := s.length()
	while ini < fin and blancos.contains(s[ini]):
		ini += 1
	while fin > ini and blancos.contains(s[fin - 1]):
		fin -= 1
	var negativo := false
	if ini < fin and (s[ini] == "+" or s[ini] == "-"):
		negativo = s[ini] == "-"
		ini += 1
	if ini >= fin:
		return null
	var valor := 0
	for k in range(ini, fin):
		var c := s.unicode_at(k)
		if c < 48 or c > 57:
			return null
		valor = valor * 10 + (c - 48)
		if valor > 2147483648:
			return null
	if negativo:
		valor = -valor
	if valor > 2147483647 or valor < -2147483648:
		return null
	return valor


## Quita la marca BOM inicial, como TextAsset.text y File.ReadAllText. Se mira el código del carácter y no un
## literal "\uFEFF": en la exportación los scripts van en binario y ese literal llega vacío.
static func _quitaBOM(texto: String) -> String:
	return texto.substr(1) if not texto.is_empty() and texto.unicode_at(0) == 0xFEFF else texto


# --- Borrado y dibujo del nivel ---

## Limpia el nivel actual
static func clearLevel() -> void:
	#limpiamos la zona de juego de los tilemaps de una vez (SetTilesBlock)
	var zona := _bloque(zonaDeJuego)
	RuleTile.SetTilesBlock(backgroundTilemap, zona, "")
	RuleTile.SetTilesBlock(platformTilemap, zona, "")
	RuleTile.SetTilesBlock(laddersTilemap, zona, "")
	RuleTile.SetTilesBlock(terrainTilemap, zona, "")
	if levelDTO == null:
		return #si el nivel no tiene instancia no hacemos nada mas y retornamos aqui
	#destruimos las instancias de los prefabs
	destruyeInstancias(levelDTO.demonsInstancesList)
	destruyeInstancias(levelDTO.gargoylesInstancesList)
	destruyeInstancias(levelDTO.saintsInstancesList)
	destruyeInstancias(levelDTO.terrainInstancesList)
	destruyeInstancias(levelDTO.rocksInstancesList)
	destruyeInstancias(levelDTO.doorsInstancesList)
	destruyeInstancias(levelDTO.candlesInstancesList)
	destruyeInstancias(levelDTO.mark1InstancesList)
	destruyeInstancias(levelDTO.spiderWebLeftInstancesList)
	destruyeInstancias(levelDTO.spiderWebRightInstancesList)
	destruyeInstancias(levelDTO.pileOfBonesBigInstancesList)
	destruyeInstancias(levelDTO.pileOfBonesSmallInstancesList)
	destruyeInstancias(levelDTO.pileOfBonesLeftInstancesList)
	destruyeInstancias(levelDTO.pileOfBonesRightInstancesList)
	#luces celestiales de los santos que han subido al cielo; si no se destruyen se acumulan toda la sesión
	destruyeInstancias(levelDTO.celestialLightsInstancesList)

	#limpiamos las listas de objetos
	vaciaLista(levelDTO.backgroundList)
	vaciaLista(levelDTO.platformsList)
	vaciaLista(levelDTO.laddersList)
	vaciaLista(levelDTO.terrainsList)
	vaciaLista(levelDTO.rocksList)
	vaciaLista(levelDTO.demonsList)
	vaciaLista(levelDTO.saintsList)
	vaciaLista(levelDTO.gargoylesList)
	vaciaLista(levelDTO.doorsList)
	vaciaLista(levelDTO.candlesList)
	vaciaLista(levelDTO.mark1List)
	vaciaLista(levelDTO.spiderWebLeftList)
	vaciaLista(levelDTO.spiderWebRightList)
	vaciaLista(levelDTO.pileOfBonesBigList)
	vaciaLista(levelDTO.pileOfBonesSmallList)
	vaciaLista(levelDTO.pileOfBonesLeftList)
	vaciaLista(levelDTO.pileOfBonesRightList)

	#ponemos a cero el numero de demons
	demonsAlive = 0
	actualizaTextoDemons()


## Destruye los nodos de la lista de instancias y la vacía (Destroy de Unity destruye al final del fotograma: queue_free)
static func destruyeInstancias(instancias: Array[Node]) -> void:
	for obj in instancias:
		if is_instance_valid(obj): #puede estar ya destruido (por ejemplo, una luz celestial)
			#queue_free espera al final del fotograma: sin proceso, un NPC viejo no termina de morir (desactivaYRestaDemon)
			#sobre el contador del nivel nuevo si se recarga en el mismo fotograma
			obj.process_mode = Node.PROCESS_MODE_DISABLED
			obj.queue_free()
	instancias.clear()


## Vacía una lista de elementos del nivel cargados del csv
static func vaciaLista(elementos: Array[LevelElementDTO]) -> void:
	elementos.clear()


static func actualizaTextoDemons() -> void:
	#sin escena (pruebas de formato-niveles) no hay texto: design D10
	if demonsText == null or not is_instance_valid(demonsText):
		return
	demonsText.text = I18n.Fields["Main.InGameCanvas.DemonsText.text.daemons"] + str(demonsAlive) #"Daemons: " + demonsAlive


## Lo llama NPCBehaviour.desactivaYRestaDemon cuando un NPC golpeado sale de la pantalla
static func restaUnDemonYEvaluaEstado() -> void:
	demonsAlive -= 1
	if GameManager.arcadeMode:
		GameManager.arcadeModeDaemonsCounter += 1 #se muestra en GameOver y EndingArcadeMode
	actualizaTextoDemons()
	evaluaEstado()


## Si no quedan enemigos, el nivel se ha completado: sonido, rótulo, nadie con el control y transición con el
## telón al nivel siguiente (o al editor, en un nivel de usuario). El progreso no se escribe aquí: lo guarda la
## carga del siguiente nivel (cargaNivelDesdeCsv). Devuelve levelInGameStatus (0 en curso, 1 completado)
static func evaluaEstado() -> int:
	if demonsAlive == 0:
		if GameManager.arcadeMode:
			if GameManager.gameOver:
				levelInGameStatus = 0 #tras el game over el nivel no cuenta como completado
				actualizaTextoEstado()
				return levelInGameStatus
			instance.extendTime()
			instance.stopTimer()
			paraAnimacionTimer()
			AudioManager.SetLevelMusicPitch(1.0) #sin esperar al siguiente tic del temporizador
			AudioManager.PlayLevelUp()
			GameManager.arcadeModeLevelsCounter += 1
			#cada numberOfLevelsToObtainThunder niveles se gana un trueno (GodGoku)
			if GameManager.arcadeModeLevelsCounter % GameManager.numberOfLevelsToObtainThunder == 0:
				GameManager.arcadeModeThundersAvailable += 1
				instance.animateNumberOfThunders(0.75, GameManager.arcadeModeThundersAvailable, Color.GREEN, 2.0)
		else:
			AudioManager.PlayLevelCompleted()
		levelInGameStatus = 1
		#activamos el texto de nivel completado
		levelCompletedTextMeshRenderer.visible = true
		if loadFromEditor:
			levelCompletedTextTextMesh.text = I18n.Fields["Main.LevelCompletedText.levelCompleted"] #"¡Nivel completado!"
		else:
			levelCompletedTextTextMesh.text = I18n.Fields["Main.LevelCompletedText.levelCompleted.part1"] + str(nivel) \
					+ I18n.Fields["Main.LevelCompletedText.levelCompleted.part2"] #"¡Nivel " + nivel + " completado!"

		#quitamos el control al player
		GameManager.setPlayerControlIDToNoControl()

		if loadFromEditor:
			#si es un nivel del editor volveremos al editor
			instance.enterLevelCurtains("enterEditorFromLevelCR")
		else:
			#si es un nivel de juego normal: estado del nivel para la persistencia
			#(el modo arcade no toca el progreso del modo historia)
			if not GameManager.arcadeMode:
				var levelStatus := LevelStatus.new()
				levelStatus.levelState = LevelResolution.Resolved
				levelStatusArray[nivel - 1] = levelStatus
			instance.enterLevelCurtains("nextLevelCR")
	else:
		levelInGameStatus = 0
	actualizaTextoEstado()
	return levelInGameStatus


## Huevo de pascua con GodGoku cruzando la pantalla de derecha a izquierda y cargándose todos los NPC
## (demonios, gárgolas y santos) a medida que pasa junto a ellos, según godGokuKillDistance.
static func GodGoku() -> void:
	AudioManager.PlayGodGoku()
	# moveGodGoku debe arrancar primero: coloca a GodGoku en su posición inicial antes de que el barrido lea su X
	instance.moveGodGoku(16.0, true) #StartCoroutine: no se esperan
	instance.godGokuSweepCR()


## Cruce de GodGoku a la altura de la cámara, de +30 a -30 unidades de ella, a incrementoX unidades por segundo.
## Con strobe, la luz global (CanvasModulate, design D3) toma cada fotograma una intensidad al azar entre 0 y 1,5.
func moveGodGoku(incrementoX: float, strobe: bool) -> void:
	var camara := _aUnity(MainCamera.global_position)
	var initialPosX := camara.x + 30
	var finalPosX := camara.x - 30
	var posY := camara.y
	#buscamos los componentes una sola vez, no en cada frame del cruce
	var estela := godGoku.get_node("Trail/TrailRenderer") as EstelaUnity #GetComponentInChildren<TrailRenderer>
	var luzGlobal: CanvasModulate = globalLight if strobe else null
	estela.enabled = true
	var positionX := initialPosX
	while positionX >= finalPosX:
		godGoku.global_position = _aGodot(Vector2(positionX, posY))
		if strobe:
			var intensidad := randf_range(0.0, 1.5)
			luzGlobal.color = Color(intensidad, intensidad, intensidad)
		await get_tree().process_frame
		positionX = positionX - incrementoX * get_process_delta_time()
	if strobe:
		luzGlobal.color = Color.WHITE # intensidad normal de la luz

	#esperamos un poco y le ponemos en la posicion inicial,
	#con la estela desactivada para que no se vea el recorrido de la cola (se reactiva al empezar el siguiente cruce)
	await get_tree().create_timer(1.0, false).timeout
	estela.enabled = false
	godGoku.global_position = _aGodot(Vector2(initialPosX, posY))
	await get_tree().process_frame


## Barrido de GodGoku: cada frame golpea (hacia la izquierda) a los NPC del nivel junto a los que ya ha pasado
## GodGoku, es decir, cuando su X más a la izquierda alcanzada es menor o igual que la X del NPC más
## godGokuKillDistance. Usa la X mínima y no la actual porque al terminar moveGodGoku devuelve a GodGoku a la
## derecha; así los NPC que rechazaron el golpe (gárgolas esperando o volando) se siguen intentando hasta que
## caen. Termina cuando no quedan pendientes o cuando cambia el nivel.
func godGokuSweepCR() -> void:
	var nivelBarrido := levelDTO #si cambia, el nivel se ha limpiado o recargado y paramos
	if nivelBarrido == null:
		return

	var pendientes: Array[NPCBehaviour] = []
	addPendientes(pendientes, nivelBarrido.demonsInstancesList)
	addPendientes(pendientes, nivelBarrido.gargoylesInstancesList)
	addPendientes(pendientes, nivelBarrido.saintsInstancesList)

	var minGodGokuX := INF #posición más a la izquierda que ha alcanzado GodGoku en este barrido
	while pendientes.size() > 0 and levelDTO == nivelBarrido:
		minGodGokuX = minf(minGodGokuX, _aUnity(godGoku.global_position).x)
		for i in range(pendientes.size() - 1, -1, -1):
			var npc := pendientes[i]
			#destruido, desactivado (ya murió) o ya golpeado por otra vía: no queda nada que hacer con él
			if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc.can_process() or npc.hit:
				pendientes.remove_at(i)
				continue
			if minGodGokuX <= _aUnity(npc.global_position).x + godGokuKillDistance:
				npc.GoToHeavenOrHell(-1) #GodGoku va de derecha a izquierda
				if npc.hit:
					pendientes.remove_at(i) #si lo rechaza (gárgola volando) se reintenta el próximo frame
		await get_tree().process_frame


## Añade a pendientes el NPCBehaviour de cada instancia de la lista, si lo tiene
static func addPendientes(pendientes: Array[NPCBehaviour], instancias: Array) -> void:
	if instancias == null:
		return
	for obj in instancias:
		if obj != null and is_instance_valid(obj) and obj is NPCBehaviour:
			pendientes.append(obj)


## Golpea (dirección 1) a todos los demonios, gárgolas y santos del nivel. En el original solo lo llama un botón del
## inspector; aquí lo usan las pruebas
static func killAllDaemons() -> void:
	if levelDTO == null:
		return #si el nivel no tiene instancias no hacemos nada
	for lista in [levelDTO.demonsInstancesList, levelDTO.gargoylesInstancesList, levelDTO.saintsInstancesList]:
		for obj in lista:
			if obj != null and is_instance_valid(obj) and obj.has_method("GoToHeavenOrHell"):
				obj.call("GoToHeavenOrHell", 1)


static func actualizaTextoEstado() -> void:
	if levelInGameStatus == 0:
		levelStatusText.text = "Level Status: In progress"
	elif levelInGameStatus == 1:
		levelStatusText.text = "Level Status: Completed!"


## A partir de lo que se ha cargado en el leveldto se hace la construccion gráfica tile
## y los prefabs de las rocas, terreno y demons
static func dibujaNivel() -> void:
	pintaTiles(levelDTO.backgroundList, backgroundTilemap, instance.backgroundTile)
	pintaTiles(levelDTO.platformsList, platformTilemap, instance.platformTile)
	pintaTiles(levelDTO.laddersList, laddersTilemap, instance.ladderTile)

	#el orden de instanciado se mantiene: afecta al orden de los _ready y de la jerarquía
	instanciaElementos(levelDTO.rocksList, instance.rockPrefab, levelDTO.rocksInstancesList)
	instanciaElementos(levelDTO.doorsList, instance.doorPrefab, levelDTO.doorsInstancesList)
	instanciaElementos(levelDTO.candlesList, instance.candlePrefab, levelDTO.candlesInstancesList)
	instanciaElementos(levelDTO.mark1List, instance.mark1Prefab, levelDTO.mark1InstancesList)
	instanciaElementos(levelDTO.spiderWebLeftList, instance.spiderWebLeftPrefab, levelDTO.spiderWebLeftInstancesList)
	instanciaElementos(levelDTO.spiderWebRightList, instance.spiderWebRightPrefab, levelDTO.spiderWebRightInstancesList)
	instanciaElementos(levelDTO.pileOfBonesBigList, instance.pileOfBonesBigPrefab, levelDTO.pileOfBonesBigInstancesList)
	instanciaElementos(levelDTO.pileOfBonesSmallList, instance.pileOfBonesSmallPrefab, levelDTO.pileOfBonesSmallInstancesList)
	instanciaElementos(levelDTO.pileOfBonesLeftList, instance.pileOfBonesLeftPrefab, levelDTO.pileOfBonesLeftInstancesList)
	instanciaElementos(levelDTO.pileOfBonesRightList, instance.pileOfBonesRightPrefab, levelDTO.pileOfBonesRightInstancesList)
	instanciaElementos(levelDTO.terrainsList, instance.terrainPrefab, levelDTO.terrainInstancesList)
	instanciaElementos(levelDTO.demonsList, instance.demonPrefab, levelDTO.demonsInstancesList)
	instanciaElementos(levelDTO.gargoylesList, instance.gargoylePrefab, levelDTO.gargoylesInstancesList)
	instanciaElementos(levelDTO.saintsList, instance.saintPrefab, levelDTO.saintsInstancesList)

	if levelDTO.player != null:
		playerTransform = colocaPersonaje(playerTransform, "Player", levelDTO.player.col, levelDTO.player.row)

	#sin co-player en el nivel lo dejamos fuera de la pantalla, arriba a la izquierda
	if levelDTO.coPlayer != null:
		coPlayerTransform = colocaPersonaje(coPlayerTransform, "CoPlayer", levelDTO.coPlayer.col, levelDTO.coPlayer.row)
	else:
		coPlayerTransform = colocaPersonaje(coPlayerTransform, "CoPlayer", -2, -2) # fila -2 -> celda y = 10 + 2
	#sin co-player en el nivel lo desactivamos: no ejecuta Update ni Animator ni entra en la física.
	#Se coloca antes de activarlo para que no se vea un frame en la posición anterior
	if coPlayerTransform != null:
		_setActive(coPlayerTransform, levelDTO.coPlayer != null)


## Convierte una celda del csv (columna, fila) en posición del mundo, con el desplazamiento de los prefabs
## desplazamientoY: 1 para los prefabs del nivel, 0 para los personajes
static func celdaAMundo(col: int, row: int, desplazamientoY: float) -> Vector2:
	var posicion := _aUnity(CellToWorld(terrainTilemap, Vector2i(col, filaSuperiorY - row)))
	return _aGodot(Vector2(posicion.x + 1, posicion.y + desplazamientoY))


## Pinta el tile en el tilemap en cada elemento de la lista
static func pintaTiles(elementos: Array[LevelElementDTO], tilemap: TileMapLayer, tile: String) -> void:
	for elemento in elementos:
		RuleTile.SetTile(tilemap, _celda(Vector2i(elemento.col, filaSuperiorY - elemento.row)), tile)


## Instancia el prefab en cada elemento de la lista y lo guarda en la lista de instancias, que clearLevel usa para destruirlo
static func instanciaElementos(elementos: Array[LevelElementDTO], prefab: PackedScene, instancias: Array[Node]) -> void:
	for elemento in elementos:
		instancias.append(Instantiate(prefab, celdaAMundo(elemento.col, elemento.row, 1)))


## Mueve el personaje a la celda (columna, fila) del csv y reinicia su estado de movimiento, para que no siga
## un paso o una caída del nivel anterior. Usa el nodo guardado y solo lo busca por grupo (tag) si aún no se
## tiene o si ya no existe (por ejemplo, tras recargar la escena). Devuelve el nodo (el ref de C#).
static func colocaPersonaje(personaje: Variant, tag: String, col: int, row: int) -> Node2D:
	#sin tipo: puede llegar un nodo ya liberado (el de la carga anterior de Main), que se busca de nuevo
	if personaje == null or not is_instance_valid(personaje):
		var encontrado := _buscaActivoPorGrupo(tag) as Node2D
		if encontrado == null:
			push_warning("LevelManager: no hay ningún nodo con el tag " + tag)
			return null
		personaje = encontrado
	personaje.global_position = celdaAMundo(col, row, 0)
	(personaje as PlayerMovementCR).ReiniciaMovimiento()
	return personaje


# --- Selector de niveles: rejilla y cursor ---

func dibujaSelectorDeNiveles() -> void:
	#dibujamos el background
	var initialCellX := -6 #posicion de celda en el grid, no coordenada real
	var initialCellY := -2 #posicion de celda en el grid, no coordenada real
	var finalCellX := 21 #posicion de celda en el grid, no coordenada real
	var finalCellY := -204 #posicion de celda en el grid, no coordenada real

	#rellenamos el rectángulo de una vez con SetTilesBlock en lugar de un SetTile por celda
	var anchoCeldas := finalCellX - initialCellX #27 celdas: x -6..20
	var altoCeldas := initialCellY - finalCellY #202 celdas: y -203..-2
	var zonaSelector := _bloque(Rect2i(initialCellX, finalCellY + 1, anchoCeldas, altoCeldas))
	RuleTile.SetTilesBlock(backgroundTilemap, zonaSelector, instance.backgroundTile)
	RuleTile.SetTilesBlock(platformTilemap, zonaSelector, instance.platformTile)
	dibujaRecuadrosNiveles()


func dibujaRecuadrosNiveles() -> void:
	var initialCellX := 2
	var initialCellY := -5
	var finalCellX := 12 #posicion de celda en el grid, no coordenada real
	var finalCellY := -200

	var levelCounter := 1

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
			var positionInWorld := CellToWorld(terrainTilemap, Vector2i(i + 1, j))
			var levelNumberSelect := Instantiate(numberSelectPrefab, positionInWorld)
			(levelNumberSelect.get_node("TextMesh/Label") as Label).text = str(levelCounter)
			#pintamos de verde los niveles completados
			#(completado = estado Resolved; un null o NotPlayed es un nivel sin completar)
			if levelStatusArray[levelCounter - 1] != null \
					and levelStatusArray[levelCounter - 1].levelState == LevelResolution.Resolved:
				#si el nivel actual está completado ponemos el background en verde
				RuleTile.SetTile(backgroundTilemap, _celda(Vector2i(i, j)), instance.backgroundGreenTile)
				RuleTile.SetTile(backgroundTilemap, _celda(Vector2i(i + 1, j)), instance.backgroundGreenTile)
				RuleTile.SetTile(backgroundTilemap, _celda(Vector2i(i, j - 1)), instance.backgroundGreenTile)
				RuleTile.SetTile(backgroundTilemap, _celda(Vector2i(i + 1, j - 1)), instance.backgroundGreenTile)

			#dibujamos el selector en el nivel actual
			if levelCounter == nivel:
				selector = Instantiate(selectorPrefab, positionInWorld)
			levelCounter += 1
			i = i + 3
		j = j - 3


## Posición del recuadro de un nivel en el selector (también la de la cámara al entrar en el selector)
func getPosicionCursor(nivelArg: int) -> Vector2:
	var positionInWorld := Vector2.ZERO
	var initialCellX := 2
	var initialCellY := -5
	var finalCellX := 12 #posicion de celda en el grid, no coordenada real
	var finalCellY := -200

	var levelCounter := 1

	var j := initialCellY
	while j > finalCellY:
		var i := initialCellX
		while i <= finalCellX:
			positionInWorld = CellToWorld(terrainTilemap, Vector2i(i + 1, j))
			if levelCounter == nivelArg:
				return positionInWorld
			levelCounter += 1
			i = i + 3
		j = j - 3

	return positionInWorld


## Coloca el recuadro selector sobre el nivel indicado y, si se está en el selector de niveles, mueve la cámara con él
func posicionaCursor(nivelArg: int) -> void:
	#el recuadro solo se crea si nivel está entre 1 y nivelMax (ver dibujaRecuadrosNiveles)
	if selector == null or not is_instance_valid(selector):
		push_warning("LevelManager: no hay recuadro selector para el nivel " + str(nivelArg))
		return
	#getPosicionCursor sale del bucle al encontrar el nivel, en lugar de recorrer toda la rejilla
	selector.global_position = getPosicionCursor(nivelArg)
	if GameManager.currentGameState == GameManager.GameState.InLevelSelector:
		_colocaCamara(15, _aUnity(selector.global_position).y)


func moveCursorCR(nivelInicialArg: int, nivelFinalArg: int) -> void:
	#variable para controlar que no se queda en algun caso dando vueltas infinitamente
	var initialTime := tiempo()
	var moveSecurityTime := 0.2 # segundos como máximo para llegar a la otra posicion
	var finalTime := initialTime + moveSecurityTime

	var movementVelocity := 50.0
	if nivelInicialArg % 4 == 0:
		movementVelocity = movementVelocity * 2

	#posición final deseada (en unidades de Unity); el selector parte de donde esté ahora
	var finalPosition := _aUnity(getPosicionCursor(nivelFinalArg))
	#movemos el selector hacia ella hasta llegar (comparando su posición real) o hasta agotar moveSecurityTime
	while _aUnity(selector.global_position).distance_to(finalPosition) > 0.2 and (tiempo() < finalTime):
		var actual := _aUnity(selector.global_position)
		#Vector3.MoveTowards; como depende del dibujado de frames usamos deltatime
		selector.global_position = _aGodot(actual.move_toward(finalPosition, movementVelocity * get_process_delta_time()))
		_colocaCamara(15, _aUnity(selector.global_position).y)
		await get_tree().process_frame

	selector.global_position = _aGodot(finalPosition)
	if GameManager.currentGameState == GameManager.GameState.InLevelSelector:
		_colocaCamara(15, _aUnity(selector.global_position).y)

	selectorLock = false
	await get_tree().process_frame


# --- Transiciones con telón (D6) ---

## Transición entre pantallas de Main: oculta los controles y el InGameCanvas, cierra las cortinas, lanza la
## corrutina indicada por nombre (que carga el nivel o cambia de estado), abre las cortinas y vuelve a mostrar la UI.
## Con nextLevelCR espera 2 s antes de cerrar, para que se vea el rótulo de nivel completado.
func enterLevelCurtains(coroutineName: String) -> void:
	if coroutineName == "nextLevelCR":
		await get_tree().create_timer(2.0, false).timeout
	else:
		await get_tree().create_timer(0.5, false).timeout

	#ocultamos controles
	if GameManager.gamePlatform == GameManager.GamePlatform.Mobile:
		GameManager.MobileInputCanvasEnabled(false)
	elif GameManager.gamePlatform == GameManager.GamePlatform.PC:
		showPCControlsInfo(false)

	#ocultamos el inGameCanvas
	GameManager.InGameCanvasEnabled(false)

	await CurtainsManager.instance.closeCurtainsCR(CurtainsManager.defaultCurtainsSpeed)

	call(coroutineName) #StartCoroutine(nombre): no se espera

	#abrimos cortinas
	await CurtainsManager.instance.openCurtainsCR(CurtainsManager.defaultCurtainsSpeed)

	#Mostramos controles
	if GameManager.gamePlatform == GameManager.GamePlatform.Mobile:
		GameManager.MobileInputCanvasEnabled(true)
	elif GameManager.gamePlatform == GameManager.GamePlatform.PC:
		showPCControlsInfo(true)

	#Mostramos el inGameCanvas
	GameManager.InGameCanvasEnabled(true)


func openCurtainsFromTitle(_stepX: float) -> void:
	#ocultamos controles
	if GameManager.gamePlatform == GameManager.GamePlatform.Mobile:
		GameManager.MobileInputCanvasEnabled(false)
	elif GameManager.gamePlatform == GameManager.GamePlatform.PC:
		showPCControlsInfo(false)

	#ocultamos el inGameCanvas
	GameManager.InGameCanvasEnabled(false)

	await CurtainsManager.instance.openCurtainsCR(CurtainsManager.defaultCurtainsSpeed)

	#Mostramos controles
	if GameManager.gamePlatform == GameManager.GamePlatform.Mobile:
		GameManager.MobileInputCanvasEnabled(true)
	elif GameManager.gamePlatform == GameManager.GamePlatform.PC:
		showPCControlsInfo(true)

	#Mostramos el inGameCanvas
	GameManager.InGameCanvasEnabled(true)


## Corrutina que cierra cortinas y sale de la escena
func closeCurtainsAndExit(_stepX: float) -> void:
	await CurtainsManager.instance.closeCurtainsCR(CurtainsManager.defaultCurtainsSpeed)

	#salimos del nivel o del selector de niveles; el arcade no cambia el nivel del modo historia
	if not GameManager.arcadeMode:
		GameManager.currentLevel = LevelManager.nivel
	GameManager.loadSceneFromGame = true
	SceneManager.LoadScene("Title")


func nextLevelCR() -> void:
	siguienteNivel()
	await get_tree().process_frame


func enterLevelFromSelectorCR() -> void:
	cargaYDibujaNivel()
	GameManager.currentGameState = GameManager.GameState.InGame
	#Posicionamos la cámara en la zona ingame
	_colocaCamara(15, 12)
	CurtainsManager.instance.initialize() #reposicionamos las cortinas siguiendo la camara

	AudioManager.PlayLevelMusic()
	await get_tree().process_frame


func enterEditorFromLevelCR() -> void:
	GameManager.currentGameState = GameManager.GameState.InLevelEditor
	#Posicionamos la cámara en el editor de niveles
	_colocaCamara(16, 42)
	CurtainsManager.instance.initialize() #reposicionamos las cortinas siguiendo la camara

	AudioManager.PlayTitleMusic()
	await get_tree().process_frame


func enterLevelFromEditorCR() -> void:
	cargaYDibujaNivelFromEditor(GameManager.currentUserLevel)
	GameManager.currentGameState = GameManager.GameState.InGame
	#Posicionamos la cámara en la zona ingame
	_colocaCamara(15, 12)
	CurtainsManager.instance.initialize() #reposicionamos las cortinas siguiendo la camara

	AudioManager.PlayLevelMusic()
	await get_tree().process_frame


# --- Modo arcade ---

#segundos que quedan en el modo arcade; empieza en 30 (el LevelManager se recrea al cargar Main)
var currentTimeInSeconds: int = 30
#timeExtension y penaltyTimeInReload no coinciden con sus rótulos ("+ 30" y "- 10") a propósito: es un ajuste de juego
var timeExtension: int = 31 #segundos que se suman al completar un nivel
var penaltyTimeInReload: int = 9 #segundos que se restan al recargar el nivel
var panicThreshold: int = 10 #desde aquí se acelera la música y se anima el marcador

#textos "m:ss" ya creados, indexados por segundos: el temporizador no crea cadenas nuevas cada segundo.
#Acotado a 99:59 para que no crezca sin límite
static var textosTemporizador: PackedStringArray = []

## Invoke/CancelInvoke de updateTimer (design D1): Timer de un disparo de 1 s, hijo de este nodo
var _timerArcade: Timer
## StartCoroutine/StopCoroutine de showAddedTime y fadeText (design D2): cada rótulo nuevo incrementa la
## generación y el anterior termina en su siguiente fotograma
var _generacionRotulo: int = 0


## Muestra u oculta el temporizador y los truenos del arcade, sin animaciones
static func muestraUIArcade(mostrar: bool) -> void:
	timerText.visible = mostrar
	thunderImage.visible = mostrar
	numberOfThundersText.visible = mostrar
	addedTimeText.visible = false #solo lo muestra showAddedTime
	paraAnimacionTimer()
	numberOfThundersTextAnimator.active = false #Animator.enabled = false
	numberOfThundersText.scale = Vector2.ONE


## Para la animación de pánico del temporizador y lo devuelve a su tamaño normal
static func paraAnimacionTimer() -> void:
	if timerTextAnimator == null:
		return
	timerTextAnimator.active = false
	timerText.scale = Vector2.ONE #el Animator lo deja escalado al desactivarlo


## Arranca (o reinicia) el temporizador del modo arcade: muestra el tiempo restante y programa
## updateTimer para dentro de 1 s. No reinicia currentTimeInSeconds.
func startTimer() -> void:
	stopTimer()
	writeTimer(currentTimeInSeconds)
	_timerDelArcade().start(1.0)


## Para el temporizador del modo arcade cancelando la llamada pendiente a updateTimer
func stopTimer() -> void:
	if _timerArcade != null:
		_timerArcade.stop()


## Suma timeExtension segundos al temporizador y muestra el rótulo "+ 30" en verde
func extendTime() -> void:
	currentTimeInSeconds += timeExtension
	showAddedTime(0.4, Color.GREEN, "+ 30")


## Resta penaltyTimeInReload segundos (sin bajar de 0) y muestra el rótulo "- 10" en rojo.
## La llama PlayerMovementCR al recargar el nivel en modo arcade
static func penaltyInReloadTime() -> void:
	instance.currentTimeInSeconds = maxi(0, instance.currentTimeInSeconds - instance.penaltyTimeInReload)
	instance.showAddedTime(0.5, Color.RED, "- 10")
	AudioManager.PlayPenaltyOnTimeClip()


## Muestra un rótulo con el tiempo añadido o restado y lo desvanece hasta ocultarlo. Un rótulo nuevo corta
## el anterior (StopCoroutine de coroutine y de subCoroutine)
## fadeSpeed: alfa que pierde el texto por segundo (de 1 a 0)
func showAddedTime(fadeSpeed: float, color: Color, text: String) -> void:
	_generacionRotulo += 1
	var generacion := _generacionRotulo
	addedTimeText.visible = true
	addedTimeText.text = text
	addedTimeText.add_theme_color_override("font_color", color) #Text.color
	var terminado: bool = await fadeText(addedTimeText, fadeSpeed, generacion) #no sigue hasta que termina el fundido
	if terminado:
		addedTimeText.visible = false


## Baja el alfa del texto de 1 a 0 a razón de fadeSpeed por segundo, sin cambiar su color. Devuelve false si
## lo ha cortado un rótulo nuevo
func fadeText(textComponent: Label, fadeSpeed: float, generacion: int) -> bool:
	var alpha := 1.0
	var initialColor := textComponent.get_theme_color("font_color")
	while alpha > 0:
		if generacion != _generacionRotulo:
			return false
		alpha -= fadeSpeed * get_process_delta_time()
		textComponent.add_theme_color_override("font_color", Color(initialColor.r, initialColor.g, initialColor.b, alpha))
		await get_tree().process_frame
		if not is_instance_valid(textComponent):
			return false
	return generacion == _generacionRotulo


## Resta un segundo al temporizador y lo muestra. Al llegar a 0 lanza el game over; por debajo de
## panicThreshold acelera la música y anima el marcador. Se vuelve a programar cada segundo
func updateTimer() -> void:
	if currentTimeInSeconds > 0:
		currentTimeInSeconds -= 1
	writeTimer(currentTimeInSeconds)
	if currentTimeInSeconds == 0:
		gameOver() #StartCoroutine: no se espera
		return
	if currentTimeInSeconds <= panicThreshold:
		AudioManager.SetLevelMusicPitch(1.1)
		timerTextAnimator.active = true
	else:
		AudioManager.SetLevelMusicPitch(1.0)
		paraAnimacionTimer()
	_timerDelArcade().start(1.0) #se vuelve a programar: así se ejecuta cada segundo


## Escribe el tiempo como m:ss reutilizando las cadenas de textosTemporizador
func writeTimer(segundos: int) -> void:
	if textosTemporizador.is_empty():
		textosTemporizador.resize(100 * 60)
	segundos = clampi(segundos, 0, textosTemporizador.size() - 1)
	var texto := textosTemporizador[segundos]
	if texto == "":
		texto = str(segundos / 60) + ":" + "%02d" % (segundos % 60)
		textosTemporizador[segundos] = texto
	timerText.text = texto


## Game over del modo arcade: quita el control al jugador, devuelve la música y los marcadores a su estado normal,
## suena el clip de game over y, tras 2 s, cierra las cortinas y carga la escena GameOver
func gameOver() -> void:
	GameManager.gameOver = true
	GameManager.setPlayerControlIDToNoControl() #quitamos el control al jugador
	AudioManager.SetLevelMusicPitch(1.0)
	paraAnimacionTimer()
	numberOfThundersTextAnimator.active = false
	numberOfThundersText.scale = Vector2.ONE
	AudioManager.PlayGameOverClip()
	await get_tree().create_timer(2.0, false).timeout
	await CurtainsManager.instance.closeCurtainsCR(CurtainsManager.defaultCurtainsSpeed)
	cargaEscenaFinArcade("GameOver")


## Carga GameOver o EndingArcadeMode dejando el menú de PC listo para su "Volver" con teclado
static func cargaEscenaFinArcade(escena: String) -> void:
	GameManager.loadSceneFromGame = true
	GameManager.currentGameState = GameManager.GameState.InCredits
	GameManager.currentMenuItem = GameManager.MenuItem.ArcadeMode_Back
	SceneManager.LoadScene(escena)


## Muestra en la UI el número de truenos (GodGoku) disponibles en el modo arcade, como "x3"
static func numberOfThundersSetNumber(number: int) -> void:
	if numberOfThundersText != null:
		numberOfThundersText.text = "x" + str(number)


## Tras initialDelay segundos actualiza el número de truenos y lo resalta con colorArg y su animación durante wait segundos
func animateNumberOfThunders(initialDelay: float, number: int, colorArg: Color, wait: float) -> void:
	await get_tree().create_timer(initialDelay, false).timeout #que se note después del rótulo de tiempo
	numberOfThundersSetNumber(number)
	var initialColor := numberOfThundersText.get_theme_color("font_color")
	numberOfThundersText.add_theme_color_override("font_color", colorArg) #Text.color
	numberOfThundersTextAnimator.active = true
	AudioManager.PlayLevelUp()
	await get_tree().create_timer(wait, false).timeout
	numberOfThundersTextAnimator.active = false
	numberOfThundersText.scale = Vector2.ONE
	numberOfThundersText.add_theme_color_override("font_color", initialColor)


func _timerDelArcade() -> Timer:
	if _timerArcade == null:
		_timerArcade = Timer.new()
		_timerArcade.name = "Invoke_updateTimer"
		_timerArcade.one_shot = true
		_timerArcade.timeout.connect(updateTimer)
		add_child(_timerArcade)
	return _timerArcade


# --- Utilidades de Unity ---

## Object.Instantiate(prefab, posición, Quaternion.identity) sin padre: en la raíz de la escena (la de Main)
static func Instantiate(prefab: PackedScene, posicion: Vector2) -> Node2D:
	var n := prefab.instantiate() as Node2D
	n.position = posicion
	instance.get_parent().add_child(n)
	return n


## GridLayout.CellToWorld: esquina inferior izquierda de la celda de Unity, en coordenadas globales de Godot
static func CellToWorld(capa: TileMapLayer, celdaUnity: Vector2i) -> Vector2:
	var tam := Vector2(capa.tile_set.tile_size)
	var centro := capa.to_global(capa.map_to_local(_celda(celdaUnity)))
	return centro + Vector2(-tam.x / 2.0, tam.y / 2.0)


## Celda de Unity (y hacia arriba) -> celda de Godot
static func _celda(c: Vector2i) -> Vector2i:
	return Vector2i(c.x, -c.y - 1)


## BoundsInt de Unity (x, y, ancho, alto) -> Rect2i de celdas de Godot
static func _bloque(b: Rect2i) -> Rect2i:
	return Rect2i(b.position.x, -b.position.y - b.size.y, b.size.x, b.size.y)


## Posición de Godot (px, y hacia abajo) <-> unidades de Unity (y hacia arriba)
static func _aUnity(p: Vector2) -> Vector2:
	return Vector2(p.x / PX, -p.y / PX)


static func _aGodot(p: Vector2) -> Vector2:
	return Vector2(p.x * PX, -p.y * PX)


## MainCamera.transform.SetPositionAndRotation(new Vector3(x, y, z), Quaternion.identity), en unidades de Unity
func _colocaCamara(x: float, y: float) -> void:
	MainCamera.global_position = _aGodot(Vector2(x, y))
	MainCamera.rotation = 0


## GameObject.SetActive: inactivo -> oculto y sin procesar (tampoco entra en la física)
static func _setActive(n: Node, activo: bool) -> void:
	if n is CanvasItem:
		n.visible = activo
	n.process_mode = Node.PROCESS_MODE_INHERIT if activo else Node.PROCESS_MODE_DISABLED
