## Prefabs de las escenas de menú (tarea 1.3 de menus, design D1).
## Uso: godot --headless --path . --script res://tests/test_prefabs_menus.gd
## Los valores esperados están copiados del volcado de Prefabs/FondoCalaveras.prefab, no del generador:
## sprite FondoCalaveras.png (PPU 100, pivote centrado, filtro bilineal), escala 24,1795, color (1, 1, 1, 0,4745),
## sorting layer Default con orden 0.
extends SceneTree

var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var f: Sprite2D = load("res://scenes/prefabs/FondoCalaveras.tscn").instantiate()
	comprueba(f.texture != null and f.texture.resource_path == "res://assets/Sprites/FondoCalaveras.png", "sprite")
	comprueba(f.scale.is_equal_approx(Vector2.ONE * 24.1795 * 16.0 / 100.0), "escala del Transform por 16/PPU (%s)" % f.scale)
	comprueba(f.self_modulate.is_equal_approx(Color(1, 1, 1, 0.4745)), "color con alfa 0,4745")
	comprueba(f.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "filtro bilineal")
	comprueba(f.z_index == 900, "sorting layer Default, orden 0 (z_index 900)")
	comprueba(not f.centered and f.offset.is_equal_approx(Vector2(-278.5, -146)), "pivote centrado")
	comprueba(f.position == Vector2.ZERO and f.rotation == 0.0, "en el origen")
	comprueba(f.get_child_count() == 0, "sin hijos")
	f.free()
	print("test_prefabs_menus: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		printerr("FALLA: " + msg)
