## Port de CursorVisibility.cs. En Unity es un singleton DontDestroyOnLoad presente en Logo, Title y Main;
## aquí es el autoload "CursorVisibility".
## Cursor bloqueado e invisible en todo el juego salvo en el editor de niveles; se comprueba una vez
## cada 60 fotogramas, como el original.
extends Node

static var instance: Node

var counter: int = 0


func _ready() -> void:
	if instance != null and instance != self:
		queue_free()
		return
	instance = self
	Start()


func Start() -> void:
	# CursorLockMode.Locked + Cursor.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	if counter > 60000:
		counter = 0
	counter += 1
	if counter % 60 == 0: # comprobamos una vez al segundo
		if GameManager.currentGameState == GameManager.GameState.InLevelEditor:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE # CursorLockMode.None + visible
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # CursorLockMode.Locked + invisible
