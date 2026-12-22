## Cursor del ratón (spec display): oculto salvo en el editor de niveles, cambio en <= 60 fotogramas.
## Clic con el cursor capturado en Options (design D4 de menus, comprobado en el original): cuenta como un clic en
## el centro de la pantalla y cae sobre "Resolución".
## Uso: godot --path . --script res://tests/test_cursor.gd   (con ventana: en headless no hay ratón)
extends SceneTree

var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame
	_igual(Input.mouse_mode, Input.MOUSE_MODE_CAPTURED, "al arrancar")
	GameManager.currentGameState = GameManager.GameState.InLevelEditor
	for i in 61:
		await process_frame
	_igual(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "en el editor de niveles tras 61 fotogramas")
	GameManager.currentGameState = GameManager.GameState.InTitle
	for i in 61:
		await process_frame
	_igual(Input.mouse_mode, Input.MOUSE_MODE_CAPTURED, "de vuelta en el título tras 61 fotogramas")
	await _clicEnOpciones()
	print("test_cursor: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


## Un clic en una esquina con el cursor capturado se toma en el centro (Resolución pasa a la siguiente escala);
## con el cursor visible, el mismo clic en la esquina no toca ninguna opción
func _clicEnOpciones() -> void:
	AyudaPruebas.carpetaDeDatos("cursor")
	AyudaPruebas.espiaFuentes(["UISource"])
	PlayerPrefs.Recargar("user://tests/cursor/PlayerPrefs.cfg")
	ResolutionSettings.IndiceActual = 0
	SceneManager.soloRegistrar = true
	GameManager.currentGameState = GameManager.GameState.InTitle
	GameManager.currentMenuItem = GameManager.MenuItem.Options_Language
	var opciones: Node = load("res://scenes/Options.tscn").instantiate()
	root.add_child(opciones)
	current_scene = opciones
	for i in 20:
		await process_frame
	_igual(Input.mouse_mode, Input.MOUSE_MODE_CAPTURED, "en Options")
	AyudaPruebas.olvidaSonidos()
	await _clic(Vector2(4, 4))
	_igual(ResolutionSettings.IndiceActual, 1, "índice tras el clic capturado")
	_igual(PlayerPrefs.GetInt("ResolutionScaleIndex", -1), 1, "preferencia tras el clic capturado")
	_igual(GameManager.currentMenuItem, GameManager.MenuItem.Options_Resolution, "opción tras el clic capturado")
	_igual(AyudaPruebas.sonidos().size(), 1, "sonidos tras el clic capturado")
	ResolutionSettings.Cambiar(-1)
	GameManager.currentMenuItem = GameManager.MenuItem.Options_Language
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _clic(Vector2(4, 4))
	_igual(ResolutionSettings.IndiceActual, 0, "índice tras el clic visible en la esquina")
	_igual(GameManager.currentMenuItem, GameManager.MenuItem.Options_Language, "opción tras el clic visible en la esquina")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	opciones.free()
	SceneManager.soloRegistrar = false


func _clic(posicion: Vector2) -> void:
	for pulsado in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pulsado
		e.position = posicion
		e.global_position = posicion
		Input.parse_input_event(e)
		await process_frame
	await process_frame


func _igual(valor: Variant, esperado: Variant, texto: String) -> void:
	if valor != esperado:
		_fallos += 1
		printerr("FALLO %s: %s (esperado %s)" % [texto, valor, esperado])
