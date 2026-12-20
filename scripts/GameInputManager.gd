## Port de GameInputManager.cs (design main-escena-y-niveles D7): lee las teclas para el resto de scripts.
## Junta las entradas de Update y las mantiene hasta después de un FixedUpdate, para que el código de física las vea.
## Los controles táctiles (ProcessTouchInputs y los TouchButton) no se portan: solo PC.
## [DefaultExecutionOrder(-100)] -> process_priority = -100 (se procesa antes que los demás nodos).
class_name GameInputManager
extends Node

## Mismos valores y orden que en C#
enum PlayerControlID {
	MainPlayer, CoPlayer, NoControlForPlayer
}

## Instancia unica del GameInputManager
static var instance: GameInputManager

var readyToClear: bool = false # Bool used to keep input in sync

var keyRight: bool = false
var keyLeft: bool = false
var keyUp: bool = false
var keyDown: bool = false
var keyNext: bool = false
var keyPrev: bool = false
var keyReload: bool = false
var keyEnter: bool = false
var keyExit: bool = false
var keychangePlayer: bool = false
var keyComboGodGoku: bool = false


func _init() -> void:
	process_priority = -100


## Awake
func _ready() -> void:
	if instance != null and is_instance_valid(instance) and instance != self:
		#...si existe destruimos la instancia y salimos
		queue_free()
		return
	#establecemos la referencia státic a este objeto
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


## Update
func _process(_delta: float) -> void:
	#Clear out existing input values
	ClearInput()

	if GameManager.currentGameState == GameManager.GameState.InGame \
			or GameManager.currentGameState == GameManager.GameState.InLevelSelector \
			or GameManager.currentGameState == GameManager.GameState.InLevelEditor:
		#Process keyboard, mouse, gamepad (etc) inputs
		ProcessInputs()


## FixedUpdate: las entradas se podrán limpiar en el siguiente Update. Así todo el código ve las entradas actuales
func _physics_process(_delta: float) -> void:
	readyToClear = true


func ClearInput() -> void:
	#If we're not ready to clear input, exit
	if not readyToClear:
		return

	#Reset all inputs
	keyRight = false
	keyLeft = false
	keyUp = false
	keyDown = false
	keyNext = false
	keyPrev = false
	keyReload = false
	keyEnter = false
	keyExit = false
	keychangePlayer = false
	keyComboGodGoku = false

	readyToClear = false


## Input.GetKey -> is_action_pressed, Input.GetKeyDown -> is_action_just_pressed (acciones con el nombre del KeyCode)
func ProcessInputs() -> void:
	if GameManager.currentGameState == GameManager.GameState.InGame:
		keyRight = keyRight or Input.is_action_pressed("RightArrow")
		keyLeft = keyLeft or Input.is_action_pressed("LeftArrow")
		keyUp = keyUp or Input.is_action_pressed("UpArrow")
		keyDown = keyDown or Input.is_action_pressed("DownArrow")
		#activamos nivel siguiente y anterior solo en debugmode
		if GameManager.debugMode == true:
			keyNext = keyNext or Input.is_action_just_pressed("X")
			keyPrev = keyPrev or Input.is_action_just_pressed("Z")
		keyReload = keyReload or Input.is_action_just_pressed("R")
		keyExit = keyExit or Input.is_action_just_pressed("Q")
		keychangePlayer = keychangePlayer or Input.is_action_just_pressed("C")
		# GodGoku: G en modo arcade (gasta un trueno) o en depuración. Fuera del arcade sigue el combo
		# abajo + arriba + C; en arcade no, para que la C no lance también la guadaña
		if GameManager.arcadeMode or GameManager.debugMode:
			keyComboGodGoku = keyComboGodGoku or Input.is_action_just_pressed("G")
		if not GameManager.arcadeMode:
			keyComboGodGoku = keyComboGodGoku or (keyDown and keyUp and keychangePlayer)
	elif GameManager.currentGameState == GameManager.GameState.InLevelSelector:
		keyRight = keyRight or Input.is_action_pressed("RightArrow")
		keyLeft = keyLeft or Input.is_action_pressed("LeftArrow")
		keyUp = keyUp or Input.is_action_pressed("UpArrow")
		keyDown = keyDown or Input.is_action_pressed("DownArrow")
		keyEnter = keyEnter or Input.is_action_just_pressed("KeypadEnter") or Input.is_action_just_pressed("Return")
		keyExit = keyExit or Input.is_action_just_pressed("Q")
	elif GameManager.currentGameState == GameManager.GameState.InLevelEditor:
		keyExit = keyExit or Input.is_action_just_pressed("Q")
