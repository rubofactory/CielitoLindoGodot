## Port de EscapeGotoScene.cs.
## Gestiona la tecla de retorno (Escape): carga destinationScene con el elemento de menú y el estado de juego
## indicados, en el mismo fotograma y sin telón.
class_name EscapeGotoScene
extends Node

## Nombre de la escena que se carga al pulsar Escape
@export var destinationScene: String
## Elemento de menú que quedará seleccionado en la escena destino
@export var selectedMenuItem: GameManager.MenuItem
## Estado de juego que se fija al volver
@export var gameState: GameManager.GameState


## Update
func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("Escape"):
		SceneManager.LoadScene(destinationScene)
		GameManager.currentMenuItem = selectedMenuItem
		GameManager.currentGameState = gameState
