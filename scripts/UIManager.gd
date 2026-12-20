## Port de UIManager.cs: ayuda de teclado de Main (KeyControlCanvas).
## Espacio alterna GameManager.showPCControls; el panel muestra las teclas de la pantalla actual.
## La parte de móvil (TouchButton, setActiveExtraButtons, setActiveEditorControls, setActiveGamePad) no se porta.
## GameObject.SetActive y Text.enabled -> visible.
class_name UIManager
extends Node

static var instance: UIManager

@export var showControlsText: Label # Referencia al texto de mostrar controles
@export var arrowsKeys: Control # Referencia a las flechas del teclado
@export var arrowsText: Label # Referencia al texto de las flechas
@export var reloadKey: Control
@export var reloadText: Label
@export var changePlayerKey: Control
@export var changePlayerText: Label
@export var enterKey: Control
@export var enterText: Label
@export var escapeKey: Control
@export var escapeText: Label
@export var godGokuKey: Control # Tecla G de la ayuda: en juego, en modo arcade con truenos o en depuración
@export var godGokuText: Label

# Último estado con el que se aplicó la visibilidad de la ayuda de teclado; solo se vuelve a aplicar si cambia
var ayudaTecladoAplicada: bool = false # false hasta la primera vez, para aplicar siempre el estado inicial
var ultimoShowPCControls: bool
var ultimoEstado: GameManager.GameState
var ultimoGodGokuDisponible: bool


## Awake
func _ready() -> void:
	if instance != null and is_instance_valid(instance) and instance != self:
		queue_free()
		return
	instance = self


## Update
func _process(_delta: float) -> void:
	if GameManager.gamePlatform != GameManager.GamePlatform.PC:
		return
	if Input.is_action_just_pressed("Space"):
		GameManager.showPCControls = not GameManager.showPCControls # conmutamos el estado de mostrar controles con la tecla espacio
	# La visibilidad solo depende de showPCControls, del estado de juego y de si hay GodGoku disponible:
	# si no han cambiado, no se toca nada
	var godGokuDisponible := (GameManager.arcadeMode and GameManager.arcadeModeThundersAvailable > 0) or GameManager.debugMode
	if ayudaTecladoAplicada and GameManager.showPCControls == ultimoShowPCControls \
			and GameManager.currentGameState == ultimoEstado and godGokuDisponible == ultimoGodGokuDisponible:
		return
	ayudaTecladoAplicada = true
	ultimoShowPCControls = GameManager.showPCControls
	ultimoEstado = GameManager.currentGameState
	ultimoGodGokuDisponible = godGokuDisponible
	# La G solo se ve con la ayuda abierta, en juego y con GodGoku disponible
	var verGodGoku := GameManager.showPCControls and GameManager.currentGameState == GameManager.GameState.InGame and godGokuDisponible
	if godGokuKey != null:
		godGokuKey.visible = verGodGoku
	if godGokuText != null:
		godGokuText.visible = verGodGoku
	if GameManager.showPCControls:
		showControlsText.visible = false
		if GameManager.currentGameState == GameManager.GameState.InLevelSelector:
			_muestra(true, false, false, true, true)
		elif GameManager.currentGameState == GameManager.GameState.InGame:
			_muestra(true, true, true, false, true)
		elif GameManager.currentGameState == GameManager.GameState.InLevelEditor:
			_muestra(false, false, false, false, true)
	else:
		showControlsText.visible = true
		_muestra(false, false, false, false, false)


## Tecla y texto de cada fila del panel
func _muestra(flechas: bool, recargar: bool, cambiarJugador: bool, acceder: bool, salir: bool) -> void:
	arrowsKeys.visible = flechas
	arrowsText.visible = flechas
	reloadKey.visible = recargar
	reloadText.visible = recargar
	changePlayerKey.visible = cambiarJugador
	changePlayerText.visible = cambiarJugador
	enterKey.visible = acceder
	enterText.visible = acceder
	escapeKey.visible = salir
	escapeText.visible = salir
