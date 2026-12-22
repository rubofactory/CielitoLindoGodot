## Construye scenes/Main.tscn (tarea 4.2 de main-escena-y-niveles) a partir del volcado de dump_asset.py
## (.port/tmp/Main.json), los tilemaps de 2.1 y los prefabs de 3.x.
## Uso: godot --headless --path . --script res://tools/construir_main.gd
##
## Qué se porta y cómo (design D1, D2, D5, D8):
## - Main Camera -> Camera2D (CameraBackground.gd), zoom 720 / (2 * orthographicSize * 16), grupo MainCamera.
##   FPSLimitter, CursorVisibility, AudioManager, PersistenceManager y GameManager son autoloads (base-proyecto).
## - Grid -> instancia de assets/Tilemaps/Main_tilemaps.tscn, grupo Grid.
## - Canvas uGUI (Screen Space Overlay) -> CanvasLayer + Control "CanvasScaler" (CanvasScaler.gd); RectTransform ->
##   anclas y offsets del Control; Text -> Label; Image -> TextureRect; UITextI18n -> nodo hijo del Label.
## - TextMesh -> Node2D con la escala de Unity + Node2D "TextMesh" + Label (como LevelNumberSelect).
## - Lightning -> Node2D con PointLight2D (texturas generadas por construir_prefabs_main.gd -- luces).
## - LevelManager -> Node con LevelManager.gd y las referencias de su componente (prefabs, tiles, cámara).
## - Player y CoPlayer -> instancias de scenes/prefabs/Player.tscn con sus overrides, incluidos los de
##   PlayerMovementCR (playerControlID, target, laddersTilemap y platformTilemap; movimiento-jugador).
## - LevelEditor -> solo marcadores Node2D vacíos (el editor se porta en otro cambio).
## - Global Light 2D -> CanvasModulate blanco (neutro, como la luz blanca de intensidad 1; D5). Solo cambia mientras
##   cruza GodGoku, que la hace parpadear (modo-arcade-y-finales D3).
## - GodGoku (prefab) -> CanvasLayer "CapaSinLuzGlobal" que sigue a la cámara (no le afecta el CanvasModulate, como
##   el material Unlit) con el Sprite2D GodGoku y su estela: TrailRenderer -> Line2D con EstelaUnity.gd (D4).
## - No se portan: referencia_fondo (imagen de referencia inactiva), EventSystem y Mobile Input Canvas (solo PC).
## Etiquetas (tags) -> grupos. GameObject inactivo -> visible = false y process_mode desactivado.
extends "res://tools/construccion_comun.gd"

const SALIDA := "res://scenes/Main.tscn"
const VOLCADO := "res://.port/tmp/Main.json"
const LUCES := "res://assets/Generated/Lights/"
const LUZ_PX_POR_UNIDAD := 8 # resolución de las texturas de luz generadas (construir_prefabs_main.gd)


func _init() -> void:
	_nombre = "construir_main"
	if not _leeVolcado(VOLCADO):
		quit(1)
		return
	_raiz = Node2D.new()
	_raiz.name = "Main"

	_camara()
	_globalLight()
	_grid()
	_levelManager()
	_canvas(_go("InGameCanvas"))
	_levelCompletedText()
	_lightning()
	var kcc := _canvas(_go("KeyControlCanvas"))
	_curtainsManager()
	_levelEditor()
	_uiManager(kcc)
	_nodoScript("GameInputManager", "res://scripts/GameInputManager.gd")
	_nodoScript("EscapeGotoTitle", "res://scripts/EscapeGotoTitle.gd")
	_jugador("CoPlayer")
	_jugador("Player")
	_referenciasJugador("CoPlayer")
	_referenciasJugador("Player")
	_godGoku()

	_guarda(SALIDA)
	print("construir_main: %s" % ("OK" if _errores == 0 else "%d ERRORES" % _errores))
	quit(1 if _errores else 0)


# --- Nodos de la escena ---

func _grid() -> void:
	var grid: Node2D = load("res://assets/Tilemaps/Main_tilemaps.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	grid.name = "Grid"
	grid.add_to_group("Grid", true)
	_raiz.add_child(grid)


## LevelManager con las referencias del volcado: cámara, prefabs y tiles (por nombre de asset).
## godGoku y globalLight se asignan al crear sus nodos (_godGoku y _globalLight); godGokuKillDistance, aquí
func _levelManager() -> void:
	var c: Dictionary = _comp(_go("LevelManager"), "LevelManager")
	var lm := _nodoScript("LevelManager", "res://scripts/LevelManager.gd")
	for campo in c:
		var v = c[campo]
		if campo == "type" or campo in ["godGoku", "globalLight"]:
			continue
		if campo == "godGokuKillDistance":
			lm.set(campo, float(v))
		elif campo == "MainCamera":
			lm.set(campo, _raiz.get_node("Main Camera"))
		elif String(v).begins_with("asset:Prefabs/"):
			lm.set(campo, _prefab(v))
		elif String(v).begins_with("asset:Tilemaps/"):
			lm.set(campo, String(v).get_file().get_basename()) # nombre del tile en el metadato unity_tiles
		else:
			_error("LevelManager.%s no previsto" % campo)
			continue
		if lm.get(campo) == null:
			_error("LevelManager.%s sin valor" % campo)


## Global Light 2D -> CanvasModulate blanco (D3 de modo-arcade-y-finales)
func _globalLight() -> void:
	var l2d: Dictionary = _comp(_go("Global Light 2D"), "Light2D")
	if int(l2d.get("m_LightType", 4)) != 4:
		_error("Global Light 2D no es global")
	var cm := CanvasModulate.new()
	cm.name = "Global Light 2D"
	cm.color = Color.WHITE
	_raiz.add_child(cm)


## GodGoku (prefab Prefabs/GodGoku.prefab con la posición de Main): CanvasLayer que sigue a la cámara, Sprite2D y
## estela (D3 y D4 de modo-arcade-y-finales). Se asigna a LevelManager.godGoku y LevelManager.globalLight.
func _godGoku() -> void:
	var prefab: Array = JSON.parse_string(FileAccess.get_file_as_string("res://.port/tmp/GodGoku.json"))
	var go: Dictionary = prefab[0]
	var ov := _overrides(_go("GodGoku"))
	var capa := CanvasLayer.new()
	capa.name = "CapaSinLuzGlobal"
	capa.layer = 0 # entre el mundo (lienzo por defecto) y los lienzos de la interfaz (capa 1)
	capa.follow_viewport_enabled = true
	_raiz.add_child(capa)

	var sr: Dictionary = _comp(go, "SpriteRenderer")
	var sp := Sprite2D.new()
	sp.name = "GodGoku"
	var res := "res://assets/" + String(sr["m_Sprite"]).trim_prefix("asset:")
	sp.texture = load(res)
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://.port/sprites.json")).get(res, {})
	if sp.texture == null or info.is_empty():
		_error("GodGoku: falta el sprite " + res)
	sp.centered = info["godot"]["centered"]
	sp.offset = Vector2(info["godot"]["offset"][0], info["godot"]["offset"][1])
	sp.self_modulate = _color(sr["m_Color"])
	sp.z_index = SORTING.find(sr["sortingLayer"]) * 100 + int(sr["m_SortingOrder"])
	sp.light_mask = 0 # Sprite-Unlit-Default
	sp.position = Vector2(float(ov["GodGoku (Transform) :: m_LocalPosition.x"]) * PX,
			-float(ov["GodGoku (Transform) :: m_LocalPosition.y"]) * PX)
	capa.add_child(sp)

	var hijo: Dictionary = go["children"][0]
	var tr: Dictionary = _comp(hijo, "Transform")
	var trail := Node2D.new()
	trail.name = hijo["name"]
	trail.position = _pos(tr)
	var esc: Array = tr.get("scale", [1, 1, 1])
	trail.scale = Vector2(esc[0], esc[1])
	sp.add_child(trail)

	var trc: Dictionary = _comp(hijo, "TrailRenderer")
	var par: Dictionary = trc["m_Parameters"]
	var estela := Line2D.new()
	estela.name = "TrailRenderer"
	estela.set_script(load("res://scripts/EstelaUnity.gd"))
	estela.set("time", float(trc["m_Time"]))
	estela.set("minVertexDistance", float(trc["m_MinVertexDistance"]) * PX)
	var curva: Array = par["widthCurve"]["m_Curve"]
	if curva.size() != 1:
		_error("GodGoku: widthCurve con más de una clave")
	estela.width = float(curva[0]["value"]) * float(par["widthMultiplier"]) * PX
	var cg: Dictionary = par["colorGradient"]
	var grad := Gradient.new()
	var offsets := PackedFloat32Array()
	var colores := PackedColorArray()
	for i in int(cg["m_NumColorKeys"]):
		var k: Array = cg["key%d" % i]
		offsets.append(float(cg["ctime%d" % i]) / 65535.0)
		colores.append(Color(k[0], k[1], k[2], 1.0))
	grad.offsets = offsets
	grad.colors = colores
	for i in int(cg["m_NumAlphaKeys"]):
		if float(cg["key%d" % i][3]) != 1.0:
			_error("GodGoku: degradado con alfa no previsto")
	estela.gradient = grad
	estela.joint_mode = Line2D.LINE_JOINT_SHARP if int(par["numCornerVertices"]) == 0 else Line2D.LINE_JOINT_ROUND
	var cap := Line2D.LINE_CAP_ROUND if int(par["numCapVertices"]) > 0 else Line2D.LINE_CAP_NONE
	estela.begin_cap_mode = cap
	estela.end_cap_mode = cap
	estela.z_index = SORTING.find(trc["sortingLayer"]) * 100 + int(trc["m_SortingOrder"])
	estela.z_as_relative = false
	estela.light_mask = 0
	trail.add_child(estela)

	var lm: Node = _raiz.get_node("LevelManager")
	lm.set("godGoku", sp)
	lm.set("globalLight", _raiz.get_node("Global Light 2D"))


func _levelCompletedText() -> void:
	var go := _go("LevelCompletedText")
	_raiz.add_child(_textMeshDe(go))


func _lightning() -> void:
	var go := _go("Lightning")
	var n := Node2D.new()
	n.name = "Lightning"
	n.position = _pos(_comp(go, "Transform"))
	_raiz.add_child(n)
	# Texturas y offsets: salida de construir_prefabs_main.gd -- luces (polígono freeform + falloff)
	var datos := {"LuzCelestial": ["luz_celestial.png", Vector2(104.873, -88.718)],
			"LuzInfernal": ["luz_infernal.png", Vector2(115.264, 130.286)]}
	for h in go["children"]:
		var l2d: Dictionary = _comp(h, "Light2D")
		if int(l2d["m_LightType"]) != 1:
			_error("%s: tipo de luz no previsto" % h["name"])
		var luz := PointLight2D.new()
		luz.name = h["name"]
		luz.position = _pos(_comp(h, "Transform"))
		luz.texture = load(LUCES + datos[h["name"]][0])
		luz.offset = datos[h["name"]][1]
		luz.texture_scale = PX / LUZ_PX_POR_UNIDAD
		luz.color = _color(l2d["m_Color"])
		luz.energy = float(l2d["m_Intensity"])
		luz.blend_mode = Light2D.BLEND_MODE_ADD
		luz.range_item_cull_mask = _mascaraDeSortingLayers(l2d["m_ApplyToSortingLayers"])
		if h.get("INACTIVO", false):
			luz.enabled = false
			_desactiva(luz)
		# El Animator de LuzInfernal está desactivado en Main: no se porta
		n.add_child(luz)


func _levelEditor() -> void:
	_raiz.add_child(_marcador(_go("LevelEditor")))


func _uiManager(kcc: CanvasLayer) -> void:
	var go := _go("UIManager")
	var n := _nodoScript("UIManager", "res://scripts/UIManager.gd")
	var c: Dictionary = _comp(go, "UIManager")
	for campo in ["showControlsText", "arrowsKeys", "arrowsText", "reloadKey", "reloadText", "changePlayerKey",
			"changePlayerText", "enterKey", "enterText", "escapeKey", "escapeText", "godGokuKey", "godGokuText"]:
		# "->KeyControlCanvas/ArrowsText (MonoBehaviour)" -> KeyControlCanvas/CanvasScaler/ArrowsText
		var ruta := String(c[campo]).trim_prefix("->").split(" ")[0].split("/")
		if ruta[0] != kcc.name:
			_error("UIManager.%s apunta fuera de %s" % [campo, kcc.name])
			continue
		n.set(campo, kcc.get_node("CanvasScaler/" + ruta[1]))


func _jugador(nombre: String) -> void:
	var go := _go(nombre)
	var p: Sprite2D = load(PREFABS + "Player.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	p.name = nombre
	var ov := _overrides(go)
	p.position = Vector2(float(ov.get("Player (Transform) :: m_LocalPosition.x", 0)),
			float(ov.get("Player (Transform) :: m_LocalPosition.y", 0))) * Vector2(PX, -PX)
	# Etiqueta del prefab (Player) o la del override; el prefab de Godot no lleva grupo (ver construir_prefabs_main)
	p.add_to_group(String(ov.get("Player :: m_TagString", "Player")), true)
	var cuerpo: CollisionObject2D = p.get_node("AnimatableBody2D")
	var forma: CollisionShape2D = cuerpo.get_node("BoxCollider2D")
	var rect: RectangleShape2D = forma.shape.duplicate()
	if ov.has("Player (BoxCollider2D) :: m_Size.x"):
		rect.size.x = float(ov["Player (BoxCollider2D) :: m_Size.x"]) * PX
	forma.shape = rect
	# CoPlayer activa su ColorController (el MonoBehaviour con m_Enabled = 1 en sus overrides)
	if ov.has("Player (MonoBehaviour) :: m_Enabled"):
		p.get_node("ColorController").set("enabled", int(ov["Player (MonoBehaviour) :: m_Enabled"]) == 1)
	_raiz.add_child(p)
	_raiz.set_editable_instance(p, true) # para guardar los overrides de los hijos (forma y ColorController)


## Overrides de PlayerMovementCR: "->Player » Player" es el nodo Player; "->Grid/Ladders (Tilemap)", Grid/Ladders.
## Se ponen con las dos instancias ya en la escena, porque cada una apunta a la otra.
func _referenciasJugador(nombre: String) -> void:
	var ov := _overrides(_go(nombre))
	var p := _raiz.get_node(nombre)
	p.set("playerControlID", int(ov.get("Player (MonoBehaviour) :: playerControlID", 0)))
	for campo in ["target", "laddersTilemap", "platformTilemap"]:
		var clave: String = "Player (MonoBehaviour) :: " + campo
		if not ov.has(clave):
			_error("%s sin override de %s" % [nombre, campo])
			continue
		var ruta := String(ov[clave]).trim_prefix("->").split(" » ")[0].split(" (")[0]
		var destino := _raiz.get_node_or_null(ruta)
		if destino == null:
			_error("%s.%s apunta a %s, que no está en la escena" % [nombre, campo, ruta])
			continue
		p.set(campo, destino)


# --- Animación ---


# --- Utilidades ---


## m_ApplyToSortingLayers: ids de sorting layer (8 dígitos hex, little-endian) -> bits de light_mask
func _mascaraDeSortingLayers(hex: String) -> int:
	var ids := _idsSortingLayers()
	var mascara := 0
	var s := hex.trim_suffix("i")
	for k in range(0, s.length() - 7, 8):
		var trozo := s.substr(k, 8)
		var v := 0
		for b in 4:
			v |= trozo.substr(b * 2, 2).hex_to_int() << (8 * b)
		if ids.has(v):
			mascara |= 1 << (SORTING.find(ids[v]) + 1)
		else:
			_error("sorting layer %d desconocida" % v)
	return mascara


## uniqueID -> nombre de las sorting layers (ProjectSettings/TagManager.asset del proyecto Unity)
func _idsSortingLayers() -> Dictionary:
	return {3386409533: "Background", 1874127597: "Platforms", 2028399383: "Shadows", 2338877919: "Doors",
			4281166087: "Terrain", 3437717673: "Rocks", 3282554929: "Ladders", 3006115169: "Demons",
			2179397535: "Player", 0: "Default"}
