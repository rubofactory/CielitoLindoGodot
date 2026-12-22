## Prueba de la escena Main (main-escena-y-niveles 4.2): nombres, grupos, posiciones y visibilidad de cada nodo
## contra el volcado de dump_asset.py (.port/tmp/Main.json).
## godot --headless --path . --script res://tests/test_main_escena.gd
extends SceneTree

const PX := 16.0
var fallos := 0
var volcado: Array


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func cerca(a: Vector2, b: Vector2, msg: String) -> void:
	comprueba(a.distance_to(b) < 0.01, "%s: %s, se esperaba %s" % [msg, a, b])


func _initialize() -> void:
	volcado = JSON.parse_string(FileAccess.get_file_as_string("res://.port/tmp/Main.json"))
	AyudaPruebas.carpetaDeDatos("main_escena") # LevelManager.Start lee y guarda el progreso
	AyudaPruebas.preferenciasDePrueba("main_escena")
	var main: Node2D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	# Hasta el primer fotograma no corre LevelManager.Start (dibuja el nivel y mueve cámara y jugadores):
	# lo que depende del estado guardado de la escena se comprueba antes

	# Raíz: los GameObjects portados, en el orden de la jerarquía de Unity
	var nombres := []
	for h in main.get_children():
		nombres.append(String(h.name))
	comprueba(nombres == ["Main Camera", "Global Light 2D", "Grid", "LevelManager", "InGameCanvas", "LevelCompletedText",
			"Lightning", "KeyControlCanvas", "CurtainsManager", "LevelEditor", "UIManager", "GameInputManager", "EscapeGotoTitle",
			"CoPlayer", "Player", "CapaSinLuzGlobal"],
			"hijos de Main: %s" % [nombres])
	# Luz global (CanvasModulate blanco) y GodGoku en su capa sin luz global (modo-arcade-y-finales D3 y D4)
	var luz := main.get_node("Global Light 2D") as CanvasModulate
	comprueba(luz != null and luz.color == Color.WHITE, "Global Light 2D: CanvasModulate blanco")
	var capaGG := main.get_node("CapaSinLuzGlobal") as CanvasLayer
	comprueba(capaGG != null and capaGG.follow_viewport_enabled and capaGG.layer == 0, "capa de GodGoku: sigue a la cámara, capa 0")
	var gg := main.get_node("CapaSinLuzGlobal/GodGoku") as Sprite2D
	var lmN := main.get_node("LevelManager") as LevelManager
	comprueba(gg != null and lmN.godGoku == gg and lmN.globalLight == luz and is_equal_approx(lmN.godGokuKillDistance, 4.0),
			"LevelManager: godGoku, globalLight y godGokuKillDistance 4")
	cerca(gg.position, Vector2(44.8, -12.8) * 16, "GodGoku en (44,8, 12,8)")
	comprueba(gg.texture.resource_path.ends_with("goku_god_en_nube0001.png") and gg.z_index == 901 and gg.light_mask == 0,
			"GodGoku: sprite, orden Default 1, sin luces")
	var trail := gg.get_node("Trail") as Node2D
	cerca(trail.position, Vector2(0, 16), "Trail en (0, -1)")
	var estela := trail.get_node("TrailRenderer") as Line2D
	comprueba(estela is EstelaUnity and is_equal_approx(estela.width, 0.4128 * 16) and is_equal_approx(estela.get("time"), 1.0)
			and is_equal_approx(estela.get("minVertexDistance"), 1.6), "estela: ancho 0,4128, 1 s, distancia mínima 0,1")
	comprueba(estela.gradient.colors[0].is_equal_approx(Color(0.9961, 0.9961, 0.3412)) and estela.gradient.colors[1] == Color.WHITE
			and estela.z_index == 900 and estela.end_cap_mode == Line2D.LINE_CAP_ROUND, "estela: degradado amarillo a blanco, detrás de GodGoku")
	# Posiciones guardadas en la escena (Start las cambia en el primer fotograma)
	var cam: Camera2D = main.get_node("Main Camera")
	cerca(cam.position, Vector2(15, -42) * PX, "posición de la cámara")
	cerca(main.get_node("Player").position, Vector2(9, -14) * PX, "posición de Player")
	cerca(main.get_node("CoPlayer").position, Vector2(-5.5, -25) * PX, "posición de CoPlayer")
	# Visibilidad guardada de los hijos de los lienzos (Start oculta la UI del arcade fuera de ese modo)
	var visibles := {}
	for canvas in ["InGameCanvas", "KeyControlCanvas"]:
		for n in main.get_node(canvas + "/CanvasScaler").get_children():
			visibles[canvas + "/" + String(n.name)] = n.visible
	await process_frame

	# CurtainsManager es DontDestroyOnLoad: se ha movido a la raíz del árbol
	var cm: Node2D = root.get_node_or_null("CurtainsManager")
	comprueba(cm != null and cm == CurtainsManager.instance, "CurtainsManager persistente en la raíz")

	# Cámara
	cerca(cam.zoom, Vector2(2.5, 2.5), "zoom de la cámara")
	comprueba(cam.is_in_group("MainCamera"), "cámara en el grupo MainCamera")
	comprueba(cam == cam.get_viewport().get_camera_2d(), "cámara activa")
	comprueba(RenderingServer.get_default_clear_color().is_equal_approx(Color(0.0189, 0.0189, 0.0189, 1)), "color de fondo")

	# Grid
	var grid := main.get_node("Grid")
	comprueba(grid.is_in_group("Grid"), "Grid en el grupo Grid")
	for capa in ["Background", "Platforms", "Ladders", "Terrain", "Demons", "Ref", "Editor"]:
		comprueba(grid.get_node_or_null(capa) is TileMapLayer, "capa " + capa)

	# Canvas uGUI: cada hijo con su nombre, etiqueta y visibilidad
	for canvas in ["InGameCanvas", "KeyControlCanvas"]:
		var go := _go(canvas)
		var capa: CanvasLayer = main.get_node(canvas)
		comprueba(capa.is_in_group(go["tag"]) if go.has("tag") else capa.get_groups().is_empty(), canvas + ": grupo")
		for h in go["children"]:
			var n: Control = capa.get_node_or_null("CanvasScaler/" + h["name"])
			comprueba(n != null, "%s/%s existe" % [canvas, h["name"]])
			if n == null:
				continue
			_compruebaTag(n, h)
			var activo: bool = not h.get("INACTIVO", false) and not _comp(h, "Text").get("DESACTIVADO", false)
			comprueba(visibles[canvas + "/" + h["name"]] == activo, "%s/%s visible = %s" % [canvas, h["name"], activo])
			var i18n := _comp(h, "UITextI18n")
			if not i18n.is_empty():
				comprueba(n.get_node("UITextI18n").I18nKey == i18n["I18nKey"], h["name"] + ": clave I18n")
	# InGameCanvas: referencia 800 de ancho escalada a la ventana
	var esc: Control = main.get_node("InGameCanvas/CanvasScaler")
	var ancho := float(ProjectSettings.get_setting("display/window/size/viewport_width"))
	cerca(esc.scale, Vector2.ONE * ancho / 800.0, "escala de InGameCanvas")
	# LevelText: ancla arriba a la izquierda, centro a (80, 50,05) unidades de UI
	var lt: Control = main.get_node("InGameCanvas/CanvasScaler/LevelText")
	cerca(lt.get_global_rect().get_center(), Vector2(80, 50.05) * ancho / 800.0, "centro de LevelText")
	var fps: Control = main.get_node("InGameCanvas/CanvasScaler/FPSText")
	var fpsRect := fps.get_global_rect()
	var alto := esc.size.y * esc.scale.y
	cerca(Vector2(fpsRect.get_center().x, fpsRect.end.y), Vector2(ancho / 2.0, alto - 25 * ancho / 800.0), "FPSText abajo en el centro")
	comprueba(main.get_node("InGameCanvas/FPS").fpsText == fps, "FPS.fpsText")
	# KeyControlCanvas: tamaño de píxel constante (headless: sin escalado de ventana)
	var esc2: Control = main.get_node("KeyControlCanvas/CanvasScaler")
	var real := root.get_final_transform().get_scale().x
	cerca(esc2.scale, Vector2.ONE / real, "escala de KeyControlCanvas")
	var ek: Control = main.get_node("KeyControlCanvas/CanvasScaler/EnterKey")
	cerca(ek.scale, Vector2(2, 2), "escala de EnterKey")
	# Ancla y pivote arriba a la derecha: al escalar x2 crece hacia la izquierda y hacia abajo
	var ekr := ek.get_global_rect()
	cerca(Vector2(ekr.end.x, ekr.position.y), Vector2(esc2.size.x - 80, 215) * esc2.scale, "esquina de EnterKey")
	cerca(ekr.size, Vector2(67.5719, 67.012) * 2 * esc2.scale, "tamaño de EnterKey")

	# UIManager: todas sus referencias
	var ui := main.get_node("UIManager")
	for campo in ["showControlsText", "arrowsKeys", "arrowsText", "reloadKey", "reloadText", "changePlayerKey",
			"changePlayerText", "enterKey", "enterText", "escapeKey", "escapeText", "godGokuKey", "godGokuText"]:
		var objetivo: Node = ui.get(campo)
		comprueba(objetivo != null and objetivo.name.to_lower() == campo.to_lower(), "UIManager.%s" % campo)

	# LevelCompletedText: TextMesh oculto en el mundo
	var lct: Node2D = main.get_node("LevelCompletedText")
	cerca(lct.position, Vector2(15, -14.42) * PX, "posición de LevelCompletedText")
	comprueba(lct.is_in_group("LevelCompletedText"), "LevelCompletedText: grupo")
	comprueba(not lct.get_node("TextMesh/Label").visible, "LevelCompletedText oculto")
	comprueba(lct.get_node("AnimationPlayer").autoplay == "LevelCompleted", "LevelCompletedText: animación")

	# Luces
	var lightning: Node2D = main.get_node("Lightning")
	cerca(lightning.position, Vector2(11.7053, -11.0356) * PX, "posición de Lightning")
	var inf: PointLight2D = lightning.get_node("LuzInfernal")
	var cel: PointLight2D = lightning.get_node("LuzCelestial")
	cerca(inf.position, Vector2(-2.7624, -1.2451) * PX, "posición de LuzInfernal")
	comprueba(inf.enabled and inf.visible, "LuzInfernal encendida")
	comprueba(not cel.enabled and not cel.visible, "LuzCelestial apagada")
	comprueba(inf.range_item_cull_mask == 1 << 1, "LuzInfernal solo en Background (%d)" % inf.range_item_cull_mask)
	var todasMenos := 0
	for i in [0, 4, 5, 6, 7, 8, 9]: # m_ApplyToSortingLayers: todas salvo Platforms, Shadows y Doors
		todasMenos |= 1 << (i + 1)
	comprueba(cel.range_item_cull_mask == todasMenos, "LuzCelestial: capas (%d)" % cel.range_item_cull_mask)
	comprueba(inf.color.is_equal_approx(Color(0.7453, 0.1301, 0.1301, 1)) and is_equal_approx(inf.energy, 1.0), "LuzInfernal: color y energía")
	comprueba(cel.color.is_equal_approx(Color(0.4588, 0.6461, 0.9059, 1)) and is_equal_approx(cel.energy, 0.5), "LuzCelestial: color y energía")
	comprueba(inf.texture != null and cel.texture != null and is_equal_approx(inf.texture_scale, 2.0), "texturas de luz")

	# CurtainsManager
	cerca(cm.global_position, Vector2(402, -92.46) * PX, "posición de CurtainsManager")
	comprueba(cm.curtainAPrefab.size() == 5 and cm.curtainBPrefab.size() == 5, "5 pares de cortinas")
	for i in 5:
		comprueba(cm.curtainAPrefab[i].resource_path.ends_with("cortina_catrina%d_liteA_Unlit.tscn" % (i + 1)), "cortina A %d" % i)
		comprueba(cm.curtainBPrefab[i].resource_path.ends_with("cortina_catrina%d_liteB_Unlit.tscn" % (i + 1)), "cortina B %d" % i)

	# LevelEditor: marcadores con la posición, la etiqueta y la actividad del volcado
	_compruebaMarcador(main.get_node("LevelEditor"), _go("LevelEditor"))

	# Jugadores
	var p: Sprite2D = main.get_node("Player")
	var cp: Sprite2D = main.get_node("CoPlayer")
	comprueba(p.get_groups() == [&"Player"], "Player solo en el grupo Player: %s" % [p.get_groups()])
	comprueba(cp.get_groups() == [&"CoPlayer"], "CoPlayer solo en el grupo CoPlayer: %s" % [cp.get_groups()])
	for j in [p, cp]:
		var forma: RectangleShape2D = j.get_node("AnimatableBody2D/BoxCollider2D").shape
		cerca(forma.size, Vector2(1.8, 2) * PX, j.name + ": tamaño del collider")
	comprueba(p.get_node("AnimatableBody2D/BoxCollider2D").shape != cp.get_node("AnimatableBody2D/BoxCollider2D").shape,
			"cada jugador con su forma")
	comprueba(not p.get_node("ColorController").enabled and cp.get_node("ColorController").enabled, "ColorController solo en CoPlayer")
	comprueba(cp.self_modulate.is_equal_approx(Color(1, 0.92156863, 0.015686275, 1)), "CoPlayer teñido de amarillo")
	comprueba(p.self_modulate == Color.WHITE, "Player sin tinte")
	# PlayerMovementCR con los overrides del volcado (movimiento-jugador 1.2): cada uno apunta al otro
	var gridJugadores := main.get_node("Grid")
	for par in [[p, cp, GameInputManager.PlayerControlID.MainPlayer], [cp, p, GameInputManager.PlayerControlID.CoPlayer]]:
		var j: PlayerMovementCR = par[0]
		comprueba(j is PlayerMovementCR, j.name + ": PlayerMovementCR")
		comprueba(j.target == par[1], "%s: target %s" % [j.name, j.target])
		comprueba(j.playerControlID == par[2], "%s: playerControlID %s" % [j.name, j.playerControlID])
		comprueba(j.laddersTilemap == gridJugadores.get_node("Ladders"), j.name + ": laddersTilemap")
		comprueba(j.platformTilemap == gridJugadores.get_node("Platforms"), j.name + ": platformTilemap")
		comprueba(j.scythePrefab != null and j.scythePrefab.resource_path.ends_with("scythe.tscn"), j.name + ": scythePrefab")
		comprueba(j.rocksLayer == 2048 and j.terrainLayer == 4096 and j.demonsLayer == 1024 and j.playerLayer == 8192,
				j.name + ": máscaras de capa")

	# Scripts de los managers
	comprueba(main.get_node("GameInputManager") == GameInputManager.instance, "GameInputManager.instance")
	comprueba(main.get_node("GameInputManager").process_priority == -100, "GameInputManager antes que el resto")
	comprueba(main.get_node("UIManager") == UIManager.instance, "UIManager.instance")
	comprueba(main.get_node("EscapeGotoTitle") is EscapeGotoTitle, "EscapeGotoTitle")
	comprueba(main.get_node("LevelManager") is LevelManager, "LevelManager")

	await AyudaPruebas.cierra(self, main)
	if fallos == 0:
		print("test_main_escena: OK")
	quit(1 if fallos > 0 else 0)


func _compruebaMarcador(n: Node2D, go: Dictionary) -> void:
	var tr := _comp(go, "Transform")
	if not tr.is_empty():
		var pos: Array = tr.get("pos", [0, 0])
		cerca(n.position, Vector2(pos[0], -float(pos[1])) * PX, "posición de " + n.name)
	_compruebaTag(n, go)
	comprueba(n.visible == not go.get("INACTIVO", false), n.name + ": visible")
	comprueba(n.get_child_count() == go.get("children", []).size(), n.name + ": número de hijos")
	for h in go.get("children", []):
		var hijo: Node2D = n.get_node_or_null(NodePath(String(h["name"])))
		comprueba(hijo != null, "%s/%s existe" % [n.name, h["name"]])
		if hijo != null:
			_compruebaMarcador(hijo, h)


func _compruebaTag(n: Node, go: Dictionary) -> void:
	var tag := String(go.get("tag", ""))
	if tag == "" or tag == "Untagged":
		comprueba(n.get_groups().is_empty(), n.name + ": sin grupo")
	else:
		comprueba(n.get_groups() == [StringName(tag)], "%s: grupo %s (%s)" % [n.name, tag, n.get_groups()])


func _go(nombre: String) -> Dictionary:
	for n in volcado:
		if n.get("name") == nombre:
			return n
	return {}


func _comp(go: Dictionary, tipo: String) -> Dictionary:
	for c in go.get("components", []):
		if c.get("type") == tipo:
			return c
	return {}
