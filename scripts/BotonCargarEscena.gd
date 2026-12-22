## Port de BotonCargarEscena.cs.
## Opción de menú con TextMesh y collider que, al pulsarla con el ratón, carga otra escena o entra en Main en el
## estado de juego configurado. Se usa en los menús (título, opciones, créditos, selección de idioma, borrar
## progreso). Recibe OnMouseDown de BoxCollider2DRaton, que solo existe si el collider del original está activo.
class_name BotonCargarEscena
extends Node

## Nombre de la escena que se carga al pulsar la opción. Si se entra al nivel 1 del modo historia, se sustituye en
## tiempo de ejecución por Intro10.
@export var nombreEscenaParaCargar: String = "Main"
## Estado al que se quiere llevar el juego. Decide la rama de OnMouseDown: InGame, InLevelSelector e InLevelEditor
## cierran cortinas y entran en Main; InOptions, InTitle, InCredits e InLanguageSelection cargan la escena sin más.
@export var gameState: GameManager.GameState

const delayCargaConCortinas: float = 1.0 # Segundos entre cerrar las cortinas y cargar Main
const delayCargaSinCortinas: float = 0.5 # Segundos de espera antes de cargar una escena sin cortinas, para que se oiga el clip de menú
var initialtime: float = 0 # Time.time de la última pulsación aceptada, en segundos
var waitingSecondsInPulsations: float = 1.5 # Segundos mínimos entre pulsaciones, para que un doble clic no dispare la carga dos veces
var textMesh: Node # GameObject con el TextMesh (el padre)


## Awake: guarda la referencia al TextMesh de la opción
func _ready() -> void:
	textMesh = get_parent()


## Se ejecuta al pulsar con el ratón sobre el collider. Ignora las pulsaciones repetidas durante
## waitingSecondsInPulsations, da respuesta visual y sonora y programa la carga de la escena según gameState.
## Si gameState no es un destino válido, avisa en consola y no hace nada.
func OnMouseDown() -> void:
	if GameManager.time <= initialtime + waitingSecondsInPulsations: # Aún no ha pasado el tiempo suficiente desde la última pulsación
		return
	var entraEnMain := gameState == GameManager.GameState.InGame or gameState == GameManager.GameState.InLevelSelector \
			or gameState == GameManager.GameState.InLevelEditor
	var cargaEscenaSinMas := gameState == GameManager.GameState.InOptions or gameState == GameManager.GameState.InTitle \
			or gameState == GameManager.GameState.InCredits or gameState == GameManager.GameState.InLanguageSelection
	if not entraEnMain and not cargaEscenaSinMas:
		push_warning("BotonCargarEscena: estado destino no soportado: %s" % gameState)
		return
	initialtime = GameManager.time
	# Encoge un poco el texto y lo pone en blanco para indicar que se ha pulsado
	var go := textMesh as Node2D
	go.scale += Vector2(-0.02, -0.02)
	TextMeshUnity.ponColor(go, Color.WHITE)
	AudioManager.PlayMenuClip()
	if gameState == GameManager.GameState.InGame and GameManager.currentLevel <= 1:
		# Empezar el modo historia desde el nivel 1 pasa antes por la intro
		GameManager.currentGameState = GameManager.GameState.InIntro
		nombreEscenaParaCargar = "Intro10"
		Invocacion.invoca(self, CargarEscenaMarcada, delayCargaSinCortinas)
	elif entraEnMain:
		# Modo historia desde el nivel 2, selector de niveles o editor: cerramos cortinas y entramos en Main
		if CurtainsManager.instance != null:
			CurtainsManager.instance.closeCurtains(CurtainsManager.defaultCurtainsSpeed)
		Invocacion.invoca(self, CargarNivelJuego, delayCargaConCortinas)
	else:
		# Opciones, título, créditos o idiomas: cargamos la escena sin más
		Invocacion.invoca(self, CargarEscenaMarcada, delayCargaSinCortinas)


## Fija GameManager.currentGameState al estado destino y carga la escena. Se llama con Invoke desde OnMouseDown
## cuando se entra en Main.
func CargarNivelJuego() -> void:
	GameManager.currentGameState = gameState
	SceneManager.LoadScene(nombreEscenaParaCargar)


## Carga la escena sin cambiar el estado de juego. Se llama con Invoke desde OnMouseDown.
func CargarEscenaMarcada() -> void:
	SceneManager.LoadScene(nombreEscenaParaCargar)
