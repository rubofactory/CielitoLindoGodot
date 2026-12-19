## Comprueba los ajustes del proyecto (spec display, design D6 y D10).
## Uso: godot --headless --path . --script res://tests/test_ajustes.gd
extends SceneTree

var _fallos := 0


func _init() -> void:
	var dir := OS.get_user_data_dir().replace("\\", "/")
	_comprobar(dir.ends_with("RuboFactory/CielitoLindo"), "user dir = %s" % dir)
	_ajuste("application/config/name", "CielitoLindo")
	_ajuste("display/window/size/viewport_width", 1332)
	_ajuste("display/window/size/viewport_height", 720)
	_ajuste("display/window/stretch/mode", "canvas_items")
	_ajuste("display/window/stretch/aspect", "keep")
	var modo_esperado := 3 # el modo ventana del editor lo pone VentanaDesarrollo en ejecución
	_ajuste("display/window/size/mode", modo_esperado)
	_ajuste("rendering/textures/canvas_textures/default_texture_filter", 0)
	_ajuste("physics/common/physics_ticks_per_second", 50)
	_ajuste("physics/common/max_physics_steps_per_frame", 5)
	_ajuste("physics/2d/default_gravity", 156.96)
	var capas := {1: "Default", 9: "Platforms", 10: "Ladders", 11: "Demons", 12: "Rocks", 13: "Terrain", 14: "Player"}
	for n: int in capas:
		_ajuste("layer_names/2d_physics/layer_%d" % n, capas[n])
	print("test_ajustes: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func _ajuste(clave: String, esperado: Variant) -> void:
	var valor: Variant = ProjectSettings.get_setting(clave)
	var ok: bool = is_equal_approx(valor, esperado) if esperado is float else valor == esperado
	_comprobar(ok, "%s = %s (esperado %s)" % [clave, valor, esperado])


func _comprobar(ok: bool, texto: String) -> void:
	if not ok:
		_fallos += 1
		printerr("FALLO ", texto)
