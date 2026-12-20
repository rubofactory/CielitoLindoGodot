## Prueba de GameInputManager (main-escena-y-niveles 4.3): teclas por pantalla y limpieza tras FixedUpdate.
## godot --headless --path . --script res://tests/test_entrada.gd
extends SceneTree

var fallos := 0
var gim: GameInputManager


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


## Un fotograma con FixedUpdate antes: las entradas del anterior se limpian y se leen las actuales
func fotograma() -> void:
	gim._physics_process(0.02)
	gim._process(0.016)


func pulsa(accion: String) -> void:
	Input.action_press(accion)


func suelta_todo() -> void:
	for a in ["LeftArrow", "RightArrow", "UpArrow", "DownArrow", "Return", "KeypadEnter", "Q", "R", "C", "G", "X", "Z"]:
		Input.action_release(a)


func siguiente_frame() -> void:
	await process_frame # GetKeyDown solo es cierto en el fotograma en que se pulsa


func _initialize() -> void:
	gim = GameInputManager.new()
	root.add_child(gim)
	await siguiente_frame() # _ready (Awake)
	gim.set_process(false) # los fotogramas los da la prueba (tras _ready, que activa el procesado)
	gim.set_physics_process(false)
	comprueba(GameInputManager.instance == gim, "instance")
	comprueba(gim.process_priority == -100, "process_priority -100 (DefaultExecutionOrder)")
	var otro := GameInputManager.new()
	root.add_child(otro)
	await siguiente_frame()
	await siguiente_frame()
	comprueba(not is_instance_valid(otro) and GameInputManager.instance == gim, "un segundo GameInputManager se destruye")

	# --- Selector: Return y KeypadEnter dan keyEnter; flechas mantenidas; Q sale ---
	GameManager.currentGameState = GameManager.GameState.InLevelSelector
	pulsa("Return")
	fotograma()
	comprueba(gim.keyEnter, "selector: Return -> keyEnter")
	suelta_todo()
	await siguiente_frame()
	fotograma()
	comprueba(not gim.keyEnter, "selector: keyEnter se limpia")
	pulsa("KeypadEnter")
	fotograma()
	comprueba(gim.keyEnter, "selector: KeypadEnter -> keyEnter")
	suelta_todo()
	await siguiente_frame()
	pulsa("RightArrow")
	pulsa("Q")
	fotograma()
	comprueba(gim.keyRight and gim.keyExit, "selector: flecha y Q")
	await siguiente_frame()
	fotograma()
	comprueba(gim.keyRight and not gim.keyExit, "selector: la flecha mantenida sigue; Q solo al pulsar")
	pulsa("R")
	pulsa("C")
	fotograma()
	comprueba(not gim.keyReload and not gim.keychangePlayer, "selector: R y C no cuentan")
	suelta_todo()
	await siguiente_frame()

	# --- Partida: X/Z solo en depuración; G solo en arcade o depuración; combo abajo + arriba + C ---
	GameManager.currentGameState = GameManager.GameState.InGame
	GameManager.debugMode = false
	GameManager.arcadeMode = false
	pulsa("X")
	pulsa("Z")
	pulsa("G")
	pulsa("Return")
	fotograma()
	comprueba(not gim.keyNext and not gim.keyPrev, "partida sin depuración: X y Z no cuentan")
	comprueba(not gim.keyComboGodGoku, "partida sin arcade ni depuración: G no cuenta")
	comprueba(not gim.keyEnter, "partida: Return no cuenta")
	suelta_todo()
	await siguiente_frame()
	GameManager.debugMode = true
	pulsa("X")
	pulsa("Z")
	pulsa("G")
	fotograma()
	comprueba(gim.keyNext and gim.keyPrev, "depuración: X -> keyNext, Z -> keyPrev")
	comprueba(gim.keyComboGodGoku, "depuración: G -> keyComboGodGoku")
	suelta_todo()
	await siguiente_frame()
	GameManager.debugMode = false
	GameManager.arcadeMode = true
	pulsa("G")
	fotograma()
	comprueba(gim.keyComboGodGoku, "arcade: G -> keyComboGodGoku")
	suelta_todo()
	await siguiente_frame()
	pulsa("DownArrow")
	pulsa("UpArrow")
	pulsa("C")
	fotograma()
	comprueba(gim.keychangePlayer and not gim.keyComboGodGoku, "arcade: el combo no lanza GodGoku")
	suelta_todo()
	await siguiente_frame()
	GameManager.arcadeMode = false
	pulsa("DownArrow")
	pulsa("UpArrow")
	pulsa("C")
	fotograma()
	comprueba(gim.keyComboGodGoku and gim.keyDown and gim.keyUp, "fuera del arcade: combo abajo + arriba + C")
	suelta_todo()
	await siguiente_frame()

	# --- Limpieza: sin FixedUpdate entre dos Update la entrada se mantiene ---
	pulsa("R")
	fotograma()
	comprueba(gim.keyReload, "R -> keyReload")
	suelta_todo()
	await siguiente_frame()
	gim._process(0.016) # Update sin FixedUpdate: no se limpia
	comprueba(gim.keyReload, "keyReload se mantiene hasta el siguiente FixedUpdate")
	gim._process(0.016)
	comprueba(gim.keyReload, "keyReload sigue en un segundo Update sin FixedUpdate")
	gim._physics_process(0.02)
	comprueba(gim.readyToClear, "FixedUpdate marca readyToClear")
	gim._process(0.016)
	comprueba(not gim.keyReload and not gim.readyToClear, "tras FixedUpdate el Update limpia")

	# --- Editor: solo Q ---
	GameManager.currentGameState = GameManager.GameState.InLevelEditor
	pulsa("Q")
	pulsa("RightArrow")
	fotograma()
	comprueba(gim.keyExit and not gim.keyRight, "editor: solo Q")
	suelta_todo()
	await siguiente_frame()

	# --- Otras pantallas: no se procesa nada (pero se limpia) ---
	GameManager.currentGameState = GameManager.GameState.InTitle
	pulsa("RightArrow")
	pulsa("Q")
	fotograma()
	comprueba(not gim.keyRight and not gim.keyExit, "título: sin entradas")
	suelta_todo()

	if fallos == 0:
		print("test_entrada: OK")
	quit(1 if fallos > 0 else 0)
