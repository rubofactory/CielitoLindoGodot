## Cursor del ratón (spec display): oculto salvo en el editor de niveles, cambio en <= 60 fotogramas.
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
	print("test_cursor: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func _igual(valor: Variant, esperado: Variant, texto: String) -> void:
	if valor != esperado:
		_fallos += 1
		printerr("FALLO %s: %s (esperado %s)" % [texto, valor, esperado])
