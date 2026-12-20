## Prueba de UIManager, EscapeGotoTitle, ColorController, FPS y UITextI18n (main-escena-y-niveles 4.5).
## godot --headless --path . --script res://tests/test_interfaz.gd
extends SceneTree

var fallos := 0


## LevelManager que solo cuenta las salidas al título (closeCurtainsAndExit cambiaría de escena)
class LevelManagerEspia extends LevelManager:
	var salidas := 0

	func closeCurtainsAndExit(_stepX: float) -> void:
		salidas += 1


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func _initialize() -> void:
	AyudaPruebas.carpetaDeDatos("interfaz") # LevelManager.Start lee y guarda el progreso
	var main: Node2D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	# La prueba da los fotogramas de los scripts que comprueba
	for n in ["UIManager", "EscapeGotoTitle", "InGameCanvas/FPS", "GameInputManager", "LevelManager"]:
		main.get_node(n).set_process(false)
	await _panel(main)
	await _escape(main)
	_colorController()
	await _fps(main)
	await _i18n(main)
	await AyudaPruebas.cierra(self, main)
	if fallos == 0:
		print("test_interfaz: OK")
	quit(1 if fallos > 0 else 0)


# --- UIManager: panel de teclas por pantalla, Espacio y G ---

func _panel(main: Node) -> void:
	var ui: UIManager = main.get_node("UIManager")
	var k := "KeyControlCanvas/CanvasScaler/"
	var filas := {"flechas": ["ArrowsKeys", "ArrowsText"], "recargar": ["ReloadKey", "ReloadText"],
			"cambiar": ["ChangePlayerKey", "ChangePlayerText"], "acceder": ["EnterKey", "EnterText"],
			"salir": ["EscapeKey", "EscapeText"], "g": ["GodGokuKey", "GodGokuText"]}
	var visibles := func() -> Array:
		var v := []
		for f in filas:
			var a: bool = main.get_node(k + filas[f][0]).visible
			var b: bool = main.get_node(k + filas[f][1]).visible
			comprueba(a == b, "tecla y texto de %s a la vez" % f)
			if a:
				v.append(f)
		return v
	GameManager.debugMode = false
	GameManager.arcadeMode = false
	GameManager.showPCControls = false
	GameManager.currentGameState = GameManager.GameState.InGame
	ui._process(0)
	comprueba(visibles.call() == [] and main.get_node(k + "ShowControlsText").visible, "ayuda cerrada: solo el aviso")
	# Espacio abre la ayuda
	Input.action_press("Space")
	ui._process(0)
	Input.action_release("Space")
	comprueba(GameManager.showPCControls, "Espacio abre la ayuda")
	comprueba(not main.get_node(k + "ShowControlsText").visible, "sin aviso con la ayuda abierta")
	comprueba(visibles.call() == ["flechas", "recargar", "cambiar", "salir"], "partida: %s" % [visibles.call()])
	await process_frame
	GameManager.currentGameState = GameManager.GameState.InLevelSelector
	ui._process(0)
	comprueba(visibles.call() == ["flechas", "acceder", "salir"], "selector: %s" % [visibles.call()])
	GameManager.currentGameState = GameManager.GameState.InLevelEditor
	ui._process(0)
	comprueba(visibles.call() == ["salir"], "editor: %s" % [visibles.call()])
	# G: en partida con la ayuda abierta y GodGoku disponible (arcade con truenos o depuración)
	GameManager.currentGameState = GameManager.GameState.InGame
	GameManager.arcadeMode = true
	GameManager.arcadeModeThundersAvailable = 0
	ui._process(0)
	comprueba(not "g" in visibles.call(), "arcade sin truenos: sin G")
	GameManager.arcadeModeThundersAvailable = 2
	ui._process(0)
	comprueba("g" in visibles.call(), "arcade con truenos: G")
	GameManager.arcadeMode = false
	GameManager.debugMode = true
	ui._process(0)
	comprueba("g" in visibles.call(), "depuración: G")
	GameManager.currentGameState = GameManager.GameState.InLevelSelector
	ui._process(0)
	comprueba(not "g" in visibles.call(), "selector: sin G")
	GameManager.debugMode = false
	# Espacio otra vez la cierra
	Input.action_press("Space")
	ui._process(0)
	Input.action_release("Space")
	comprueba(not GameManager.showPCControls and visibles.call() == [], "Espacio cierra la ayuda")
	await process_frame
	# Sin cambios no se toca nada: lo que se cambie a mano se queda
	main.get_node(k + "EscapeKey").visible = true
	ui._process(0)
	comprueba(main.get_node(k + "EscapeKey").visible, "sin cambios de estado no se vuelve a aplicar")
	main.get_node(k + "EscapeKey").visible = false


# --- EscapeGotoTitle: elemento de menú por pantalla y bloqueo de 1,5 s ---

func _escape(main: Node) -> void:
	var esc: EscapeGotoTitle = main.get_node("EscapeGotoTitle")
	var lm := LevelManagerEspia.new() # fuera del árbol: su _ready lo destruiría al haber ya un LevelManager
	var anterior := LevelManager.instance
	LevelManager.instance = lm
	# Time.time empieza en 0 y initialtime también: el primer Escape vale a partir de 1,5 s
	while LevelManager.tiempo() <= 1.5:
		await process_frame
	var pulsa := func() -> void:
		Input.action_press("Escape")
		esc._process(0)
		Input.action_release("Escape")
	GameManager.arcadeMode = false
	GameManager.currentGameState = GameManager.GameState.InGame
	pulsa.call()
	comprueba(lm.salidas == 1, "Escape en partida sale al título")
	comprueba(GameManager.currentMenuItem == GameManager.MenuItem.StartAtLevel, "partida -> StartAtLevel")
	comprueba(GameManager.currentGameState == GameManager.GameState.InTitle, "estado InTitle")
	# Bloqueo: otra pulsación antes de 1,5 s no hace nada (en InTitle también saldría: rama else del original)
	await process_frame
	pulsa.call()
	comprueba(lm.salidas == 1, "bloqueo de 1,5 s entre pulsaciones")
	await create_timer(1.6).timeout
	GameManager.currentGameState = GameManager.GameState.InLevelSelector
	pulsa.call()
	comprueba(lm.salidas == 2 and GameManager.currentMenuItem == GameManager.MenuItem.SelectLevel, "selector -> SelectLevel")
	await create_timer(1.6).timeout
	GameManager.currentGameState = GameManager.GameState.InLevelEditor
	pulsa.call()
	comprueba(lm.salidas == 3 and GameManager.currentMenuItem == GameManager.MenuItem.LevelEditor, "editor -> LevelEditor")
	await create_timer(1.6).timeout
	GameManager.arcadeMode = true
	GameManager.currentGameState = GameManager.GameState.InGame
	pulsa.call()
	comprueba(lm.salidas == 4 and GameManager.currentMenuItem == GameManager.MenuItem.ArcadeMode, "arcade -> ArcadeMode")
	GameManager.arcadeMode = false
	await process_frame
	# Sin pulsar no pasa nada
	GameManager.currentGameState = GameManager.GameState.InGame
	await create_timer(1.6).timeout
	esc._process(0)
	comprueba(lm.salidas == 4 and GameManager.currentGameState == GameManager.GameState.InGame, "sin Escape no sale")
	LevelManager.instance = anterior
	lm.free()


# --- ColorController: tinte amarillo en el SpriteRenderer del padre, solo si está activo ---

func _colorController() -> void:
	for activo in [true, false]:
		var sp := Sprite2D.new()
		var cc := ColorController.new()
		cc.enabled = activo
		sp.add_child(cc)
		root.add_child(sp)
		var amarillo := Color(1, 0.92156863, 0.015686275, 1)
		comprueba(sp.self_modulate.is_equal_approx(amarillo) == activo, "ColorController enabled=%s" % activo)
		comprueba(sp.modulate == Color.WHITE, "el tinte no afecta a los hijos (self_modulate)")
		sp.free()


# --- FPS: solo visible en depuración; formato de Unity ---

func _fps(main: Node) -> void:
	var fps: FPS = main.get_node("InGameCanvas/FPS")
	var texto: Label = main.get_node("InGameCanvas/CanvasScaler/FPSText")
	GameManager.debugMode = false
	fps._process(0.016)
	comprueba(not texto.visible, "FPS oculto fuera de depuración")
	GameManager.debugMode = true
	for i in 40:
		await process_frame
		fps._process(0.016)
	comprueba(texto.visible, "FPS visible en depuración")
	var re := RegEx.create_from_string("^FPS: \\d{2,} \\(\\d{2,}\\.\\d ms\\)$")
	comprueba(re.search(texto.text) != null, "formato de FPS: '%s'" % texto.text)
	comprueba(FPS.FormatoNet(59.6, 2, 0) == "60" and FPS.FormatoNet(5.2, 2, 0) == "05", "{0:00.}")
	comprueba(FPS.FormatoNet(16.666, 2, 1) == "16.7" and FPS.FormatoNet(1.04, 2, 1) == "01.0", "{1:00.0}")
	comprueba(FPS.FormatoNet(123.4, 2, 0) == "123", "más de dos cifras")
	GameManager.debugMode = false
	fps._process(0.016)
	comprueba(not texto.visible, "FPS se oculta al salir de depuración")


# --- UITextI18n: el texto de su clave, en cada fotograma ---

func _i18n(main: Node) -> void:
	var l: Label = main.get_node("KeyControlCanvas/CanvasScaler/ArrowsText")
	await process_frame
	comprueba(l.text == I18n.Fields["KeyControlCanvas.ArrowsText.text"], "ArrowsText con su texto de I18n: '%s'" % l.text)
	var original: String = I18n.Fields["KeyControlCanvas.ArrowsText.text"]
	I18n.Fields["KeyControlCanvas.ArrowsText.text"] = "otro"
	await process_frame
	comprueba(l.text == "otro", "UITextI18n actualiza el texto cada fotograma")
	I18n.Fields["KeyControlCanvas.ArrowsText.text"] = original
