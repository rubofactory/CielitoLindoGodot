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

	_compruebaLevelEditor(main)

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


## LevelEditor (editor-de-niveles 3.2, D6): referencias, avisos, rótulos, botones, selector, brochas y la rejilla,
## con los valores del volcado de Main; y que cada clic en un botón o una brocha le llega a él (profundidades)
func _compruebaLevelEditor(main: Node2D) -> void:
	var go := _go("LevelEditor")
	var le: LevelEditorManager = main.get_node("LevelEditor")
	comprueba(le is LevelEditorManager, "LevelEditor: LevelEditorManager")
	cerca(le.position, Vector2(22.528, -44.3393) * PX, "posición de LevelEditor")
	var nombres := []
	for h in le.get_children():
		nombres.append(String(h.name))
	var esperados := []
	for h in go["children"]:
		if h["name"] != "LevelEditorCanvas": # táctil, desactivado en PC (D7)
			esperados.append(h["name"])
	comprueba(nombres == esperados, "LevelEditor: hijos %s" % [nombres])
	comprueba(main.get_tree().get_nodes_in_group("MobileInput").is_empty(), "sin LevelEditorCanvas")
	comprueba(le.editorTilemap == main.get_node("Grid/Editor"), "editorTilemap")
	comprueba(le.ladderTile == "Ladders2" and le.platformTile == "PlatformsRuleTileGrey", "tiles del editor")
	for par in [["rock", "RockBrush"], ["terrain", "TerrainBrush"], ["demon", "DemonBrush"], ["gargoyle", "GargoyleBrush"],
			["saint", "SaintBrush"], ["player", "PlayerBrush"], ["coPlayer", "CoPlayerBrush"], ["door", "DoorBrush"]]:
		var ps: PackedScene = le.get(par[0] + "BrushPrefab")
		comprueba(ps != null and ps.resource_path == "res://scenes/prefabs/LevelEditor/%s.tscn" % par[1], par[0] + "BrushPrefab")

	# Avisos y rótulos: [nodo, grupo, texto, Label visible, con AnimationPlayer, activo]
	for c in [["LevelSavedText", "LevelSavedText", "¡Nivel guardado!", false, true, true],
			["PlayLevelText", "PlayLevelText", "¡Jugar nivel!", false, true, true],
			["CantAddElementText", "CantAddElementText", "No se pueden añadir mas elementos", false, false, true],
			# Awake de LevelEditorManager (al cargar Main) pone el nivel de usuario en vez del "Nivel: U001" del volcado
			["UserLevelText", "UserLevelText", I18n.Fields["Main.LevelEditor.UserLevelText.text.userLevel"]
					+ str(GameManager.currentUserLevel), true, false, true],
			["PlayText", "", "- Jugar -", true, false, false],
			["SaveText", "", "- Guardar -", true, false, false],
			["DeleteText", "", "- Borrar -", true, false, false]]:
		var t: Node2D = le.get_node(c[0])
		comprueba(t.get_groups() == ([StringName(c[1])] if c[1] != "" else []), c[0] + ": grupo")
		var l: Label = t.get_node("TextMesh/Label")
		comprueba(l.text == c[2], "%s: texto %s" % [c[0], l.text])
		comprueba(l.visible == c[3], c[0] + ": renderer")
		var ap: AnimationPlayer = t.get_node_or_null("AnimationPlayer")
		comprueba((ap != null) == c[4], c[0] + ": AnimationPlayer")
		if ap != null:
			comprueba(ap.autoplay == &"LevelCompleted", c[0] + ": animación de LevelCompletedText")
		comprueba(t.visible == c[5] and t.can_process() == c[5], c[0] + ": activo")
	cerca(le.get_node("LevelSavedText").position, Vector2(-7.528, 1.47) * PX, "posición de LevelSavedText")
	cerca(le.get_node("UserLevelText").position, Vector2(4.1, -5.08) * PX, "posición de UserLevelText")

	# Botones: [nodo, type, posición, tamaño y offset del collider, activo]
	var T := EditorButton.EditorButtonType
	for c in [["editorPlayButton", T.Play, Vector2(3.5, -9.5), Vector2(2.9409, 1.3643), Vector2(0.0381, -0.0381), true],
			["editorSaveButton", T.Save, Vector2(7.19, -9.5), Vector2(2.9918, 1.4151), Vector2(0.0381, -0.0127), true],
			["editorDeleteButton", T.Delete, Vector2(8.5, -9.5), Vector2(2, 2), Vector2.ZERO, false],
			["editorPREVUserLevel", T.PrevUserLevel, Vector2(3.52, -7.53), Vector2(3.1019, 1.3265), Vector2(0.0204, 0), true],
			["editorNEXTUserLevel", T.NextUserLevel, Vector2(7.14, -7.53), Vector2(2.9802, 1.3069), Vector2(0.0306, -0.0306), true],
			["editorExitButton", T.Exit, Vector2(8, 4.82), Vector2(0.96, 0.96), Vector2.ZERO, false]]:
		var b: Sprite2D = le.get_node(c[0])
		comprueba(b.get_node("EditorButton").type == c[1], c[0] + ": type")
		cerca(b.position, Vector2(c[2].x, -c[2].y) * PX, "posición de " + c[0])
		var area: BoxCollider2DRaton = b.get_node("BoxCollider2D")
		var forma: CollisionShape2D = area.get_node("Forma")
		cerca((forma.shape as RectangleShape2D).size, c[3] * PX, c[0] + ": tamaño del collider")
		cerca(forma.position, Vector2(c[4].x, -c[4].y) * PX, c[0] + ": offset del collider")
		comprueba(area.profundidad == 0.0, c[0] + ": profundidad")
		comprueba(b.visible == c[5] and b.can_process() == c[5], c[0] + ": activo")
		comprueba(b.z_index == 900 and b.light_mask == 1 << 10, c[0] + ": Default orden 0, Lit")
	comprueba(le.get_node("editorPlayButton").self_modulate.is_equal_approx(Color(1, 1, 1, 0.8)), "editorPlayButton: color")
	cerca(le.get_node("editorPlayButton").scale, Vector2(0.8, 0.8), "editorPlayButton: escala")
	comprueba(is_equal_approx(le.get_node("editorExitButton").rotation_degrees, 90.0), "editorExitButton: giro -90 de Unity")

	# Selector y paleta (posiciones de mundo de los overrides; los padres se compensan)
	var sel: Sprite2D = le.get_node("SelectorEditor")
	comprueba(sel.scene_file_path == "res://scenes/prefabs/LevelEditor/SelectorEditor.tscn", "SelectorEditor: prefab")
	cerca(sel.position, Vector2(2.972, -2.14) * PX, "posición de SelectorEditor")
	var B := LevelEditorManager.Brush
	var vistas := 0
	for c in [["EraserBrush", B.Eraser, Vector2(30.5, 39), "Sprites/LevelEditor/editorEraserButton.png"],
			["SaintBrush", B.Saint, Vector2(28, 44), ""], ["DemonBrush", B.Demon, Vector2(25.5, 44), ""],
			["LadderBrush", B.Ladder, Vector2(28, 46.5), "Sprites/Ladders/escalera0007.png"],
			["PlatformBrush", B.Platform, Vector2(25.5, 46.5), ""], ["TerrainBrush", B.Terrain, Vector2(30.5, 46.5), ""],
			["RockBrush", B.Rock, Vector2(30.5, 41.5), ""], ["PlayerBrush", B.Player, Vector2(25.5, 41.5), ""],
			["CoPlayerBrush", B.CoPlayer, Vector2(28, 41.5), ""], ["GargoyleBrush", B.Gargoyle, Vector2(30.5, 44), ""],
			["DoorBrush", B.Door, Vector2(28, 39), ""]]:
		var b: Sprite2D = le.get_node("LevelEditorBrushes/" + c[0])
		vistas += 1
		comprueba(b.scene_file_path == "res://scenes/prefabs/LevelEditor/%s.tscn" % c[0], c[0] + ": prefab")
		cerca(b.global_position, Vector2(c[2].x, -c[2].y) * PX, "posición de " + c[0])
		var lb: LevelEditorBrush = b.get_node("LevelEditorBrush")
		comprueba(lb.brush == c[1], c[0] + ": brocha")
		comprueba(lb.selector == sel, c[0] + ": selector")
		comprueba(is_equal_approx(b.get_node("BoxCollider2D").profundidad, 697.644), c[0] + ": profundidad")
		if c[3] != "":
			comprueba(b.texture.resource_path == "res://assets/" + c[3], c[0] + ": sprite del override")
	comprueba(vistas == le.get_node("LevelEditorBrushes").get_child_count(), "once brochas")
	for c in [["PlayerBrush", Vector2(2, 2.092), 0.0213], ["CoPlayerBrush", Vector2(2, 2.0871), 0.0188]]:
		var forma: CollisionShape2D = le.get_node("LevelEditorBrushes/%s/BoxCollider2D/Forma" % c[0])
		cerca((forma.shape as RectangleShape2D).size, c[1] * PX, c[0] + ": tamaño del collider (override)")
		cerca(forma.position, Vector2(0, -c[2]) * PX, c[0] + ": offset del collider (override)")
	var prefabPlayer: Sprite2D = load("res://scenes/prefabs/LevelEditor/PlayerBrush.tscn").instantiate()
	comprueba((prefabPlayer.get_node("BoxCollider2D/Forma").shape as RectangleShape2D).size.y > 2.15 * PX,
			"el override del collider no cambia el prefab")
	prefabPlayer.free()

	# Rejilla: EditorTileMap y su collider en la capa Editor del Grid
	var editor: TileMapLayer = main.get_node("Grid/Editor")
	comprueba(editor.get_groups() == [&"EditorTileMap"], "Grid/Editor: grupo EditorTileMap")
	var etm: EditorTileMap = editor.get_node("EditorTileMap")
	comprueba(etm.grid == main.get_node("Grid"), "EditorTileMap.grid")
	var ra: BoxCollider2DRaton = editor.get_node("BoxCollider2D")
	cerca((ra.get_node("Forma").shape as RectangleShape2D).size, Vector2(21.7978, 15.6679) * PX, "rejilla: tamaño del collider")
	cerca(ra.get_node("Forma").position, Vector2(11.024, -41.9928) * PX, "rejilla: offset del collider")
	comprueba(ra.profundidad == 0.0, "rejilla: profundidad")

	# Cada clic en el centro del collider de un botón activo, una brocha o la rejilla le llega a él
	var ct := main.get_viewport().get_canvas_transform()
	var clics := 0
	for area in main.find_children("BoxCollider2D", "BoxCollider2DRaton", true, false):
		if not (area as BoxCollider2DRaton).activo():
			continue
		var punto: Vector2 = ct * (area.get_node("Forma") as Node2D).global_position
		var destino := BoxCollider2DRaton.colliderBajoElPunto(main.get_tree(), punto)
		clics += 1
		comprueba(destino == area, "el clic en %s le llega a él (%s)" % [area.get_parent().name, destino.get_parent().name if destino else null])
	comprueba(clics == 4 + 11 + 1, "clics en 4 botones activos, 11 brochas y la rejilla (%d)" % clics)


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
