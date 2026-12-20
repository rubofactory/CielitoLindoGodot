## Port de EscapeGotoTitle.cs.
## Gestiona la tecla de retorno (Escape): vuelve a la escena Title dejando seleccionado en el menú el elemento
## desde el que se entró. Vive en Main.
class_name EscapeGotoTitle
extends Node

# variables para controlar la pulsación repetida del escape
var initialtime: float = 0 # Time.time de la última pulsación de Escape aceptada
var waitingSecondsInPulsations: float = 1.5 # segundos mínimos entre dos pulsaciones aceptadas


## Si se pulsa Escape y ha pasado waitingSecondsInPulsations desde la última pulsación aceptada, sale a Title con
## LevelManager.ExitToTitle y fija el elemento de menú según de dónde se sale (editor, selector o partida).
## Jugando, además reproduce el sonido de menú y para la música.
func _process(_delta: float) -> void:
	var time := LevelManager.tiempo()
	if not (Input.is_action_just_pressed("Escape") and time > initialtime + waitingSecondsInPulsations):
		return
	initialtime = time # si hacemos alguna acción reseteamos el contador de tiempo de acción
	if GameManager.currentGameState == GameManager.GameState.InLevelEditor:
		LevelManager.ExitToTitle()
		GameManager.currentMenuItem = GameManager.MenuItem.LevelEditor
		GameManager.currentGameState = GameManager.GameState.InTitle
	elif GameManager.currentGameState == GameManager.GameState.InLevelSelector:
		LevelManager.ExitToTitle()
		GameManager.currentMenuItem = GameManager.MenuItem.SelectLevel
		GameManager.currentGameState = GameManager.GameState.InTitle
	else:
		AudioManager.PlayMenuClip()
		AudioManager.StopMusicSource()
		LevelManager.ExitToTitle()
		GameManager.currentMenuItem = GameManager.MenuItem.ArcadeMode if GameManager.arcadeMode else GameManager.MenuItem.StartAtLevel
		GameManager.currentGameState = GameManager.GameState.InTitle
