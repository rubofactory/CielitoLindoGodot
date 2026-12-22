## Port de GameManager.cs (design D3 y D4).
## Los campos static de C# son static var: duran toda la sesión y se usan igual que en el original
## (GameManager.currentLevel, GameManager.GameState.InGame...). Este mismo script se registra como
## autoload "GameManagerSingleton" para ejecutar el Awake (_ready) y el Update (_process).
## Los objetos GameManager de las escenas de Unity no se portan.
class_name GameManager
extends Node


enum GameState {
	InTitle, InGame, InLevelSelector, InOptions, InCredits, InIntro, InLevelEditor, InLanguageSelection
}

enum GamePlatform {
	PC, Mobile
}

enum GameLicense {
	Free, Pay
}

enum PCControlsInfo {
	InGameOnePlayer, InGameWithCoPlayer, InLevelSelector, None
}

## Las escenas guardan estos valores como enteros: los nuevos van al final
enum MenuItem {
	StartAtLevel, SelectLevel, LevelEditor, Options, Info,
	Options_Language, Options_DeleteProgress, Options_DeleteProgress_YES, Options_DeleteProgress_NO, Options_Back,
	None,
	Info_Back,
	Options_Language_Castellano, Options_Language_Portugues, Options_Language_Italiano, Options_Language_Francais, Options_Language_English, Options_Language_Back,
	# Modo arcade: al final, para no cambiar los enteros que guardan las escenas (MenuItemPCBehaviour, EscapeGotoScene)
	ArcadeMode, ArcadeMode_Back,
	# Resolución en la escena Options (ResolutionSettings)
	Options_Resolution
}


static var current: GameManager

static var gamePlatform: GamePlatform = GamePlatform.PC
## En Unity la decide el define CIELITO_LITE; aquí la etiqueta de exportación "cielito_lite".
## Sin la etiqueta, versión completa.
static var gameLicense: GameLicense = GameLicense.Free if OS.has_feature("cielito_lite") else GameLicense.Pay

static var players: int = 1 # para llevar info del estado de partida a los textos

## Con esta variable controlamos el texto y por tanto visibilidad de los controles de pc
static var pcControlsInfo: PCControlsInfo = PCControlsInfo.None # Empezamos no mostrando nada por defecto

## Nivel actual que se está jugando
static var currentLevel: int = 1
## true cuando currentLevel ya se ha leído del progreso guardado (lo hace la escena Title);
## solo es false si se ejecuta Main directamente: LevelManager lo usa para no guardar el nivel 1 como último
static var currentLevelLeidoDelProgreso: bool = false
## Nivel actual que se está editando
static var currentUserLevel: int = 1 # por defecto el primer nivel

static var nivelMin: int = 1 # nivel mas bajo del juego
static var nivelMax: int = 1 # nivel mas alto del juego (depende del fichero de niveles)

static var nivelMaxInFreeMode: int = 50 # nivel más alto del juego cuando la licencia de juego es la 'Free'

static var userLevelMax: int = 200

static var playerControlID: GameInputManager.PlayerControlID = GameInputManager.PlayerControlID.MainPlayer

static var currentGameState: GameState = GameState.InTitle

static var currentMenuItem: MenuItem = MenuItem.StartAtLevel

static var curtainIndex: int = 0 # índice de cortina a usar entre transiciones

static var loadSceneFromGame: bool = false

static var showPCControls: bool = false

## Modo depuración (contador de FPS, teclas Z/X para cambiar de nivel). _ready lo enciende en el editor y
## en las exportaciones de depuración; en la de publicación arranca apagado y se activa con la tecla D del título.
static var debugMode: bool = false

## Modo arcade: lo fija MenuItemRoll al entrar en Main desde el título
static var arcadeMode: bool = false
static var gameOver: bool = false # true cuando la partida arcade ha terminado en Game Over
## Contadores de la partida arcade: LevelManager los pone a 0 al empezar y UpdateCounters los muestra al final
static var arcadeModeLevelsCounter: int = 0 # niveles superados
static var arcadeModeDaemonsCounter: int = 0 # daemons eliminados
static var arcadeModeThundersAvailable: int = 0 # truenos (GodGoku) disponibles
static var numberOfLevelsToObtainThunder: int = 10 # cada cuántos niveles se gana un trueno

const RUTA_NIVELES: String = "res://assets/Resources/NivelesPC.csv"

# Canvas cacheados para no buscarlos por grupo en cada transición
static var inGameCanvas: Node


## Awake
func _ready() -> void:
	if current != null and current != self:
		queue_free()
		return
	current = self
	get_tree().process_frame.connect(_sumaTiempo)
	# Solo la primera instancia, así no se pisa lo que se haya cambiado con la tecla D
	debugMode = OS.is_debug_build()
	nivelMax = calculateNivelMax()
	# ResolutionSettings.AplicarAlArrancar es RuntimeInitializeOnLoadMethod(BeforeSceneLoad) en Unity: se aplica
	# aquí, en el primer autoload, antes de que se cargue la primera escena
	ResolutionSettings.AplicarAlArrancar()


## Time.time de Unity: segundos de juego al empezar el fotograma actual (suma de los delta, escalados por
## Engine.time_scale). Se suma en process_frame, que llega antes del _process de todos los nodos.
## Lo usan LevelManager.tiempo() y los bloqueos de pulsaciones repetidas
static var time: float = 0.0


func _sumaTiempo() -> void:
	time += get_process_delta_time()


## Update
func _process(_delta: float) -> void:
	if currentGameState != GameState.InGame:
		setPlayerControlIDToNoControl()


## Número máximo de niveles del fichero; con la licencia Free, nivelMaxInFreeMode.
static func calculateNivelMax() -> int:
	if gameLicense == GameLicense.Free:
		return nivelMaxInFreeMode

	if not FileAccess.file_exists(RUTA_NIVELES):
		# sin fichero de niveles solo se puede jugar el primer nivel
		push_error("GameManager.calculateNivelMax: no se encuentra %s" % RUTA_NIVELES)
		return nivelMin
	var dataLines := FileAccess.get_file_as_string(RUTA_NIVELES).split("\n")

	# Solo la columna 0 (número de nivel) de cada línea; las de notas o separadores no empiezan por un número.
	# int.TryParse de C# admite espacios alrededor y signo: strip_edges + is_valid_int hace lo mismo.
	var maximo := 0
	for linea in dataLines:
		var coma := linea.find(",")
		var campo := (linea if coma < 0 else linea.substr(0, coma)).strip_edges()
		if campo.is_valid_int():
			var numeroDeNivel := campo.to_int()
			if numeroDeNivel > maximo:
				maximo = numeroDeNivel
	return maximo


static func GetPlayerControlID() -> GameInputManager.PlayerControlID:
	return playerControlID


static func swapPlayerControlID() -> void:
	if playerControlID == GameInputManager.PlayerControlID.MainPlayer:
		playerControlID = GameInputManager.PlayerControlID.CoPlayer
	elif playerControlID == GameInputManager.PlayerControlID.CoPlayer:
		playerControlID = GameInputManager.PlayerControlID.MainPlayer


static func setPlayerControlIDToMainPlayer() -> void:
	playerControlID = GameInputManager.PlayerControlID.MainPlayer


static func setPlayerControlIDToNoControl() -> void:
	playerControlID = GameInputManager.PlayerControlID.NoControlForPlayer


## Controles táctiles: no se portan (solo PC). Se conserva la función para que el código portado que la
## llama no cambie; no hace nada.
static func MobileInputCanvasEnabled(_enabled: bool) -> void:
	pass


## Muestra u oculta la interfaz de partida (en Unity, el Canvas con tag InGameCanvas; aquí, el nodo del
## grupo InGameCanvas de la escena actual: un CanvasLayer o un CanvasItem).
static func InGameCanvasEnabled(enabled: bool) -> void:
	if not is_instance_valid(inGameCanvas):
		var arbol := Engine.get_main_loop() as SceneTree
		inGameCanvas = arbol.get_first_node_in_group("InGameCanvas") if arbol else null
		if inGameCanvas == null:
			push_warning("GameManager.InGameCanvasEnabled: no hay un nodo en el grupo InGameCanvas en la escena")
			return
	inGameCanvas.visible = enabled
