## Port de HistoryModeInput.cs, sin la parte táctil (el botón NEXT_SCENE de móvil no se porta): en las pantallas de
## introducción, Enter (Return o KeypadEnter) o Fire1 cargan la escena siguiente pasados delayCargaEscena segundos,
## una sola vez, con el estado de juego indicado.
## El original guardaba la tecla hasta el siguiente FixedUpdate para no perderla; aquí se lee en el mismo
## fotograma con is_action_just_pressed, que no se pierde.
class_name HistoryModeInput
extends Node

## Estado de juego que se fija al cargar la escena
@export var gameState: GameManager.GameState
## Nombre de la escena a cargar
@export var nameOfSceneToLoad: String
## Segundos hasta cargar la escena
@export var delayCargaEscena: float

var keyNextScene := false
var _nextSceneInvoked := false


## Update
func _process(_delta: float) -> void:
	if _nextSceneInvoked:
		return
	keyNextScene = Input.is_action_just_pressed("KeypadEnter") or Input.is_action_just_pressed("Return") \
		or Input.is_action_just_pressed("Fire1")
	if keyNextScene:
		_nextSceneInvoked = true
		Invocacion.invoca(self, LoadScene, delayCargaEscena)


func LoadScene() -> void:
	GameManager.currentGameState = gameState
	SceneManager.LoadScene(nameOfSceneToLoad)
