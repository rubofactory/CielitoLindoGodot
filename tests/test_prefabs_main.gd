## Prefabs de Main (tareas 3.1-3.3 de main-escena-y-niveles, design D1, D2, D5).
## Uso: godot --headless --path . --script res://tests/test_prefabs_main.gd
## Los valores esperados están copiados de los volcados de dump_asset.py de los prefabs de Unity
## (sprite, sorting layer y orden, capa, collider, controlador), no del generador.
extends SceneTree

const D := "res://scenes/prefabs/"
# Índices de sorting layer del original: Background 0, Platforms 1, Doors 3, Terrain 4, Demons 7, Player 8, Default 9
# (la guadaña, scythe, es de movimiento-jugador)
var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	# [escena, sprite, z_index, light_mask, capa Unity del cuerpo (-1 sin cuerpo), tipo, tamaño (u), offset (u), animación inicial]
	var casos := [
		["Rock", "Sprites/Rocks/roca0003.png", 400, 1 << 5, 11, "Area2D", Vector2(2, 2), Vector2.ZERO, ""],
		["Terrain", "Sprites/Terrain/tierra0001.png", 400, 1 << 5, 12, "StaticBody2D", Vector2(2, 2), Vector2.ZERO, "Terrain"],
		["Door", "Sprites/Doors/door_001.png", 300, 1 << 4, 0, "Area2D", Vector2(1, 1), Vector2.ZERO, "DoorClosed"],
		["Daemon", "Sprites/Daemons/Demon/demon0003.png", 700, 1 << 8, 10, "AnimatableBody2D", Vector2(2, 2), Vector2.ZERO, "DemonStand"],
		["Saint", "Sprites/Daemons/Saint/saint0002.png", 900, 1 << 10, 10, "AnimatableBody2D", Vector2(2, 2), Vector2.ZERO, "SaintStand"],
		["Gargoyle", "Sprites/Daemons/Gargoyle/gargola003.png", 900, 1 << 10, 10, "AnimatableBody2D", Vector2(2, 2), Vector2.ZERO, "GargoyleStand"],
		["Player", "Sprites/Dead/dead0004.png", 800, 1 << 9, 13, "AnimatableBody2D", Vector2(2, 2), Vector2(0, 1), "Stand"],
		["Selector", "Sprites/selector.png", 900, 0, -1, "", Vector2.ZERO, Vector2.ZERO, ""],
		["scythe", "Sprites/Dead/Scythe/scythe.png", 900, 1 << 10, -1, "", Vector2.ZERO, Vector2.ZERO, ""],
	]
	for c in casos:
		_probarSprite(c)

	# Decoraciones: [escena, sprite, color, escala]; todas en Background con orden 1
	for c in [
		["HailMark(M1)", "Sprites/Decorators/Marks/hailMark.png", Color(1, 1, 1, 0.298), Vector2(1, 1)],
		["spiderwebLeft(SPWL)", "Sprites/Decorators/Spiders/spiderweb001.png", Color(1, 1, 1, 0.502), Vector2(1, 1)],
		["spiderwebRight(SPWR)", "Sprites/Decorators/Spiders/spiderweb001.png", Color(1, 1, 1, 0.502), Vector2(-1, 1)],
		["pileOfBonesBig(POBB)", "Sprites/Decorators/Bones/pileOfBonesB1.png", Color.WHITE, Vector2(1, 1)],
		["pileOfBonesSmall(POBS)", "Sprites/Decorators/Bones/pileOfBonesB2.png", Color.WHITE, Vector2(1, 1)],
		["pileOfBonesLeft(POBL)", "Sprites/Decorators/Bones/pileOfBonesB3.png", Color.WHITE, Vector2(-1, 1)],
		["pileOfBonesRight(POBR)", "Sprites/Decorators/Bones/pileOfBonesB3.png", Color.WHITE, Vector2(1, 1)],
	]:
		var n: Sprite2D = _instancia("Decorators/" + c[0])
		_igual(n.texture.resource_path, "res://assets/" + c[1], c[0] + ": sprite")
		_igual(n.z_index, 1, c[0] + ": Background orden 1")
		_igual(n.light_mask, 1 << 1, c[0] + ": recibe las luces del fondo")
		_comprobar(n.self_modulate.is_equal_approx(c[2]), c[0] + ": color")
		_igual(n.scale, c[3], c[0] + ": escala")
		n.free()

	# Vela: Animator en la raíz, sprite en Platforms y luz puntual que solo ilumina el fondo
	var v: Node2D = _instancia("Decorators/Candle(CD)")
	var vs: Sprite2D = v.get_node("CandleSprite")
	_igual(vs.texture.resource_path, "res://assets/Sprites/Decorators/Candles/candle1.png", "vela: sprite")
	_igual(vs.z_index, 100, "vela: Platforms")
	var luz: PointLight2D = v.get_node("PointLight2D")
	_igual(luz.position, Vector2(0, -8), "vela: luz 0,5 u por encima")
	_comprobar(luz.color.is_equal_approx(Color(0.8774, 0.7699, 0.0869, 1)), "vela: color de la luz")
	_comprobar(is_equal_approx(luz.energy, 1.2), "vela: intensidad 1,2")
	_igual(luz.range_item_cull_mask, 1 << 1, "vela: solo la sorting layer Background")
	_comprobar(is_equal_approx(luz.texture.get_width() * luz.texture_scale, 6 * 16), "vela: radio exterior 3 u")
	_igual(_animInicial(v), "CandleGroup", "vela: estado inicial")
	var img := luz.texture.get_image()
	var lado := img.get_width()
	_comprobar(img.get_pixel(lado / 2, lado / 2).a > 0.95, "vela: centro de la luz encendido")
	_comprobar(img.get_pixel(lado / 2, lado - 2).a < 0.01, "vela: debajo, fuera del ángulo exterior (350)")
	_comprobar(img.get_pixel(lado / 2, 0).a < 0.05, "vela: borde del radio apagado")
	_comprobar(img.get_pixel(lado / 2, lado / 4).a > 0.3, "vela: a medio radio por arriba")
	v.free()

	# Jugador: ColorController desactivado en el prefab
	var p: Node = _instancia("Player")
	_comprobar(p.get_groups().is_empty(), "jugador: sin grupo en el prefab (lo pone cada instancia de Main)")
	_comprobar(p.has_node("ColorController") and p.get_node("ColorController").enabled == false, "jugador: ColorController desactivado")
	root.add_child(p)
	_comprobar(p.self_modulate == Color.WHITE, "jugador: sin teñir")
	p.free()
	var dr: Node = _instancia("Door")
	_comprobar(dr.is_in_group("Door"), "puerta: tag Door")
	_comprobar(dr is DoorBehaviour, "puerta: DoorBehaviour")
	dr.free()

	# Jugador: PlayerMovementCR con los valores del volcado de Player.prefab (movimiento-jugador 1.2)
	var pm: Node = _instancia("Player")
	_comprobar(pm is PlayerMovementCR, "jugador: PlayerMovementCR")
	if pm is PlayerMovementCR:
		_igual(pm.rocksLayer, 2048, "jugador: rocksLayer")
		_igual(pm.terrainLayer, 4096, "jugador: terrainLayer")
		_igual(pm.demonsLayer, 1024, "jugador: demonsLayer")
		_igual(pm.playerLayer, 8192, "jugador: playerLayer")
		_igual(pm.playerControlID, GameInputManager.PlayerControlID.MainPlayer, "jugador: playerControlID")
		_igual(pm.scythePrefab.resource_path, D + "scythe.tscn", "jugador: scythePrefab")
	pm.free()

	# Guadaña (scythe.prefab): sin collider ni Animator, pivote del sprite y rot_z -152,88 (horario en Godot)
	var gu: Sprite2D = _instancia("scythe")
	_comprobar(is_equal_approx(gu.rotation_degrees, 152.8801), "guadaña: rotación del prefab (%s)" % gu.rotation_degrees)
	_igual(gu.offset, Vector2(-11, -24), "guadaña: pivote (0,5; 0,4) de un sprite de 22 x 40 px")
	_igual(gu.scale, Vector2.ONE, "guadaña: escala")
	gu.free()

	# Número del selector: TextMesh tamaño 40, escala 0,5449, centrado
	var num: Node2D = _instancia("LevelNumberSelect")
	_igual(num.scale, Vector2(0.5449, 0.5449), "número: escala del prefab")
	var lab: Label = num.get_node("TextMesh/Label")
	_igual(lab.label_settings.font_size, 40, "número: tamaño de fuente")
	_igual(lab.label_settings.font.resource_path, "res://assets/Fonts/ELRIOTT2.TTF", "número: fuente")
	_igual(lab.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "número: centrado")
	_igual(lab.position + lab.size / 2.0, Vector2.ZERO, "número: anclado en el centro")
	num.free()

	# Telones: 10, Default orden 2, sin luz, 20 x 20 unidades
	for i in range(1, 6):
		for lado_ in ["A", "B"]:
			var nombre := "cortina_catrina%d_lite%s_Unlit" % [i, lado_]
			var t: Sprite2D = _instancia("Transitions/" + nombre)
			_igual(t.texture.resource_path, "res://assets/Sprites/Transitions/cortina_catrina%d_lite%s.png" % [i, lado_], nombre + ": sprite")
			_igual(t.z_index, 902, nombre + ": Default orden 2")
			_igual(t.light_mask, 0, nombre + ": Unlit")
			_igual(t.texture.get_size(), Vector2(320, 320), nombre + ": 20 x 20 unidades")
			_comprobar(t.get_rect().get_center() == Vector2.ZERO, nombre + ": pivote en el centro")
			t.free()

	_probarLucesDeMain()

	print("test_prefabs_main: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func _probarSprite(c: Array) -> void:
	var n: Sprite2D = _instancia(c[0])
	_igual(n.texture.resource_path, "res://assets/" + c[1], c[0] + ": sprite")
	_igual(n.z_index, c[2], c[0] + ": z_index de su sorting layer")
	_igual(n.light_mask, c[3], c[0] + ": light_mask")
	_comprobar(n.get_rect().get_center().x == 0.0, c[0] + ": centrado en X")
	if int(c[4]) >= 0:
		var cuerpo: CollisionObject2D = n.get_node(c[5])
		_igual(cuerpo.collision_layer, 1 << int(c[4]), c[0] + ": capa")
		var forma: CollisionShape2D = cuerpo.get_node("BoxCollider2D")
		_igual((forma.shape as RectangleShape2D).size, c[6] * 16.0, c[0] + ": tamaño del collider")
		_igual(forma.position, Vector2(c[7].x, -c[7].y) * 16.0, c[0] + ": offset del collider")
		if cuerpo is AnimatableBody2D:
			_comprobar(not (cuerpo as AnimatableBody2D).sync_to_physics, c[0] + ": cinemático movido por transform")
	else:
		_comprobar(not n.get_children().any(func(h): return h is CollisionObject2D), c[0] + ": sin cuerpo")
	_igual(_animInicial(n), c[8], c[0] + ": estado inicial del Animator")
	n.free()


func _probarLucesDeMain() -> void:
	for nombre in ["luz_infernal", "luz_celestial"]:
		var tex: Texture2D = load("res://assets/Generated/Lights/%s.png" % nombre)
		_comprobar(tex != null, nombre + ": textura")
		if tex == null:
			continue
		var img := tex.get_image()
		# Centro del polígono encendido, esquinas (fuera del falloff de 4,96 u) apagadas
		_comprobar(img.get_pixel(img.get_width() / 2, img.get_height() / 2).a > 0.95, nombre + ": interior encendido")
		_comprobar(img.get_pixel(0, 0).a < 0.05, nombre + ": esquina apagada")


func _animInicial(n: Node) -> String:
	var ap: AnimationPlayer = n.get_node_or_null("AnimationPlayer")
	if ap == null:
		return ""
	_comprobar(ap.root_node == NodePath(".."), n.name + ": AnimationPlayer sobre su padre")
	return ap.autoplay


func _instancia(ruta: String) -> Node:
	var ps: PackedScene = load(D + ruta + ".tscn")
	if ps == null:
		_fallos += 1
		printerr("FALLO no se carga " + ruta)
		return Node2D.new()
	return ps.instantiate()


func _igual(a, b, que: String) -> void:
	if a != b:
		_fallos += 1
		printerr("FALLO %s: %s, se esperaba %s" % [que, a, b])


func _comprobar(cond: bool, que: String) -> void:
	if not cond:
		_fallos += 1
		printerr("FALLO " + que)
