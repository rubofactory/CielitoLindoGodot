## Prueba visual de la proporción 1.85:1 con bandas negras (spec display).
## Necesita ventana real (NO usar --headless):
##   godot --path . --script res://tests/test_pantalla.gd
## Pinta el contenido de rojo, redimensiona la ventana a 16:9 y 21:9, captura la pantalla y comprueba
## que las bandas son negras y el contenido rojo. Guarda las capturas en user://test_pantalla_*.png.
extends SceneTree

var _fallos := 0


func _init() -> void:
	var rect := ColorRect.new()
	rect.color = Color.RED
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(rect)
	_probar.call_deferred()


func _probar() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	# 16:9 -> bandas arriba y abajo; 21:9 -> bandas laterales
	await _caso("16x9", Vector2i(1280, 720), [Vector2i(640, 4)], [Vector2i(640, 360), Vector2i(4, 360)])
	await _caso("21x9", Vector2i(1680, 720), [Vector2i(80, 360)], [Vector2i(840, 360), Vector2i(840, 4)])
	print("test_pantalla: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func _caso(nombre: String, tam: Vector2i, negros: Array, rojos: Array) -> void:
	DisplayServer.window_set_size(tam)
	DisplayServer.window_set_position(DisplayServer.screen_get_usable_rect().position + Vector2i(40, 40))
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var pos := DisplayServer.window_get_position()
	var img := DisplayServer.screen_get_image()
	if img == null:
		_fallos += 1
		printerr("FALLO %s: no se pudo capturar la pantalla" % nombre)
		return
	var ventana := img.get_region(Rect2i(pos - DisplayServer.screen_get_position(), tam))
	ventana.save_png("user://test_pantalla_%s.png" % nombre)
	for p: Vector2i in negros:
		var c := ventana.get_pixelv(p)
		if c.r > 0.05 or c.g > 0.05 or c.b > 0.05:
			_fallos += 1
			printerr("FALLO %s: %s debería ser banda negra y es %s" % [nombre, p, c])
	for p: Vector2i in rojos:
		var c := ventana.get_pixelv(p)
		if not (c.r > 0.9 and c.g < 0.1 and c.b < 0.1):
			_fallos += 1
			printerr("FALLO %s: %s debería ser contenido rojo y es %s" % [nombre, p, c])
