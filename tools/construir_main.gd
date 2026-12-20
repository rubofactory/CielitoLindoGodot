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
## - No se portan: Global Light 2D (blanca e intensidad 1: neutra, D5), referencia_fondo (imagen de referencia
##   inactiva), EventSystem, Mobile Input Canvas (solo PC) y GodGoku (llega con elementos-de-nivel).
## Etiquetas (tags) -> grupos. GameObject inactivo -> visible = false y process_mode desactivado.
extends SceneTree

const SALIDA := "res://scenes/Main.tscn"
const VOLCADO := "res://.port/tmp/Main.json"
const PREFABS := "res://scenes/prefabs/"
const LUCES := "res://assets/Generated/Lights/"
const FUENTES := {"asset:Fonts/ELRIOTT2.TTF": "res://assets/Fonts/ELRIOTT2.TTF"}
const SORTING := ["Background", "Platforms", "Shadows", "Doors", "Terrain", "Rocks", "Ladders", "Demons", "Player", "Default"]
const PX := 16.0 # píxeles por unidad de Unity
const LUZ_PX_POR_UNIDAD := 8 # resolución de las texturas de luz generadas (construir_prefabs_main.gd)

var _volcado: Array
var _errores := 0
var _raiz: Node2D


func _init() -> void:
	_volcado = JSON.parse_string(FileAccess.get_file_as_string(VOLCADO))
	if _volcado == null:
		_error("no se puede leer " + VOLCADO)
		quit(1)
		return
	_raiz = Node2D.new()
	_raiz.name = "Main"

	_camara()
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

	_ponOwner(_raiz, _raiz)
	var ps := PackedScene.new()
	var err := ps.pack(_raiz)
	if err == OK:
		err = ResourceSaver.save(ps, SALIDA)
	if err != OK:
		_error("no se guarda %s (%d)" % [SALIDA, err])
	_raiz.free()
	print("construir_main: %s" % ("OK" if _errores == 0 else "%d ERRORES" % _errores))
	quit(1 if _errores else 0)


# --- Nodos de la escena ---

func _camara() -> void:
	var go := _go("Main Camera")
	var cam := Camera2D.new()
	cam.set_script(load("res://scripts/CameraBackground.gd"))
	cam.name = "Main Camera"
	cam.add_to_group("MainCamera", true)
	cam.position = _pos(_comp(go, "Transform"))
	var c: Dictionary = _comp(go, "Camera")
	var alto := float(ProjectSettings.get_setting("display/window/size/viewport_height"))
	var zoom := alto / (2.0 * float(c["orthographic size"]) * PX)
	cam.zoom = Vector2(zoom, zoom)
	var fondo: Array = c["m_BackGroundColor"]
	cam.set("backgroundColor", Color(fondo[0], fondo[1], fondo[2], 1))
	_raiz.add_child(cam)


func _grid() -> void:
	var grid: Node2D = load("res://assets/Tilemaps/Main_tilemaps.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	grid.name = "Grid"
	grid.add_to_group("Grid", true)
	_raiz.add_child(grid)


## LevelManager con las referencias del volcado: cámara, prefabs y tiles (por nombre de asset).
## godGoku y globalLight no se portan aquí (GodGoku llega con elementos-de-nivel; la luz global es neutra, D5)
func _levelManager() -> void:
	var c: Dictionary = _comp(_go("LevelManager"), "LevelManager")
	var lm := _nodoScript("LevelManager", "res://scripts/LevelManager.gd")
	for campo in c:
		var v = c[campo]
		if campo == "type" or campo in ["godGoku", "godGokuKillDistance", "globalLight"]:
			continue
		if campo == "MainCamera":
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


func _nodoScript(nombre: String, script: String) -> Node:
	var n := Node.new()
	n.name = nombre
	n.set_script(load(script))
	_raiz.add_child(n)
	return n


## Canvas uGUI: CanvasLayer con el nombre del GameObject y un Control "CanvasScaler" con los hijos
func _canvas(go: Dictionary) -> CanvasLayer:
	var capa := CanvasLayer.new()
	capa.name = go["name"]
	capa.layer = 1 # por encima del mundo; entre canvas del mismo orden, el último de la jerarquía encima
	_grupoDeTag(capa, go)
	var cs: Dictionary = _comp(go, "CanvasScaler")
	var escalador := Control.new()
	escalador.name = "CanvasScaler"
	escalador.set_script(load("res://scripts/CanvasScaler.gd"))
	escalador.set("uiScaleMode", 1 if int(cs["m_UiScaleMode"]) == 1 else 0)
	var ref: Array = cs["m_ReferenceResolution"]
	escalador.set("referenceResolution", Vector2(ref[0], ref[1]))
	escalador.set("scaleFactor", float(cs["m_ScaleFactor"]))
	if int(cs["m_UiScaleMode"]) == 1 and float(cs["m_MatchWidthOrHeight"]) != 0.0:
		_error("%s: CanvasScaler con match distinto de anchura no previsto" % go["name"])
	escalador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(escalador)
	for h in go.get("children", []):
		escalador.add_child(_ui(h))
	var fps: Dictionary = _comp(go, "FPS", false)
	if not fps.is_empty():
		var n := Node.new()
		n.name = "FPS"
		n.set_script(load("res://scripts/FPS.gd"))
		n.set("refreshInterval", float(fps["refreshInterval"]))
		capa.add_child(n)
		n.set("fpsText", escalador.get_node(String(fps["fpsText"]).trim_prefix("->").split("/")[1].split(" ")[0]))
	_raiz.add_child(capa)
	return capa


## Elemento uGUI: Label (Text), TextureRect (Image) o Control vacío
func _ui(go: Dictionary) -> Control:
	var texto: Dictionary = _comp(go, "Text", false)
	var imagen: Dictionary = _comp(go, "Image", false)
	var c: Control
	if not texto.is_empty():
		var l := Label.new()
		var fd: Dictionary = texto["m_FontData"]
		l.text = texto["m_Text"]
		var fuente := String(fd["m_Font"])
		if FUENTES.has(fuente):
			l.add_theme_font_override("font", load(FUENTES[fuente]))
		elif fuente != "asset:builtin_extra#10102": # Arial integrada de Unity -> fuente por defecto de Godot
			_error("%s: fuente %s no prevista" % [go["name"], fuente])
		l.add_theme_font_size_override("font_size", int(fd["m_FontSize"]))
		l.add_theme_color_override("font_color", _color(texto["m_Color"]))
		if int(fd["m_FontStyle"]) != 0 or int(fd["m_BestFit"]) != 0 or float(fd["m_LineSpacing"]) != 1.0:
			_error("%s: estilo, best fit o interlineado no previstos" % go["name"])
		var al := int(fd["m_Alignment"]) # TextAnchor: Upper/Middle/Lower x Left/Center/Right
		l.horizontal_alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][al % 3]
		l.vertical_alignment = [VERTICAL_ALIGNMENT_TOP, VERTICAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_BOTTOM][al / 3]
		# Overflow: el texto se sale del rectángulo según la alineación (crece hacia ambos lados si está centrado)
		if int(fd["m_HorizontalOverflow"]) == 0:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.grow_horizontal = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][al % 3]
		l.grow_vertical = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][al / 3]
		if int(fd["m_VerticalOverflow"]) == 0:
			l.clip_text = true
		l.visible = not texto.get("DESACTIVADO", false)
		c = l
	elif not imagen.is_empty():
		var tr := TextureRect.new()
		var sprite := String(imagen["m_Sprite"]).trim_prefix("asset:")
		tr.texture = load("res://assets/" + sprite)
		if tr.texture == null:
			_error("%s: no existe el sprite %s" % [go["name"], sprite])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if int(imagen["m_PreserveAspect"]) else TextureRect.STRETCH_SCALE
		if int(imagen["m_Type"]) != 0:
			_error("%s: Image.type distinto de Simple no previsto" % go["name"])
		tr.self_modulate = _color(imagen["m_Color"])
		tr.visible = not imagen.get("DESACTIVADO", false)
		c = tr
	else:
		c = Control.new()
	c.name = go["name"]
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grupoDeTag(c, go)
	_rectTransform(c, _comp(go, "RectTransform"))
	if go.get("INACTIVO", false):
		_desactiva(c)
	var i18n: Dictionary = _comp(go, "UITextI18n", false)
	if not i18n.is_empty():
		var n := Node.new()
		n.name = "UITextI18n"
		n.set_script(load("res://scripts/UITextI18n.gd"))
		n.set("I18nKey", i18n["I18nKey"])
		c.add_child(n)
	var anim: Dictionary = _comp(go, "Animator", false)
	if not anim.is_empty():
		_animDeControlador(c, anim)
	for h in go.get("children", []):
		c.add_child(_ui(h))
	return c


## RectTransform (y hacia arriba, anclas desde abajo) -> anclas y offsets de Control (y hacia abajo)
func _rectTransform(c: Control, rt: Dictionary) -> void:
	var amin: Array = rt["AnchorMin"]
	var amax: Array = rt["AnchorMax"]
	var ap: Array = rt["AnchoredPosition"]
	var sd: Array = rt["SizeDelta"]
	var pv: Array = rt["Pivot"]
	c.anchor_left = amin[0]
	c.anchor_right = amax[0]
	c.anchor_top = 1.0 - float(amax[1])
	c.anchor_bottom = 1.0 - float(amin[1])
	# offsetMin/offsetMax de Unity respecto a las anclas
	var omin := Vector2(float(ap[0]) - float(sd[0]) * float(pv[0]), float(ap[1]) - float(sd[1]) * float(pv[1]))
	var omax := omin + Vector2(sd[0], sd[1])
	c.offset_left = omin.x
	c.offset_right = omax.x
	c.offset_top = -omax.y
	c.offset_bottom = -omin.y
	if amin != amax:
		_error("%s: anclas estiradas: el pivote de escala es aproximado" % c.name)
	c.pivot_offset = Vector2(float(pv[0]) * float(sd[0]), (1.0 - float(pv[1])) * float(sd[1]))
	var esc: Array = rt.get("scale", [1, 1, 1])
	c.scale = Vector2(esc[0], esc[1])


func _levelCompletedText() -> void:
	var go := _go("LevelCompletedText")
	_raiz.add_child(_textMeshDe(go))


## TextMesh del mundo: Node2D con la escala de Unity, Node2D "TextMesh" (16 * characterSize / 10) y Label
func _textMeshDe(go: Dictionary) -> Node2D:
	var tm: Dictionary = _comp(go, "TextMesh")
	var mr: Dictionary = _comp(go, "MeshRenderer")
	var tr: Dictionary = _comp(go, "Transform")
	var raiz := Node2D.new()
	raiz.name = go["name"]
	_grupoDeTag(raiz, go)
	raiz.position = _pos(tr)
	var esc: Array = tr.get("scale", [1, 1, 1])
	raiz.scale = Vector2(esc[0], esc[1])
	raiz.z_index = SORTING.find(mr["sortingLayer"]) * 100 + int(mr["m_SortingOrder"])
	var escala := Node2D.new()
	escala.name = "TextMesh"
	escala.scale = Vector2.ONE * PX * float(tm["m_CharacterSize"]) / 10.0
	raiz.add_child(escala)
	var l := Label.new()
	l.name = "Label"
	l.text = tm["m_Text"]
	l.light_mask = 0 # el material de la fuente no recibe luces 2D
	var ls := LabelSettings.new()
	ls.font = load(FUENTES[tm["m_Font"]])
	ls.font_size = int(tm["m_FontSize"])
	var rgba := int(tm["m_Color"]["rgba"]) # ABGR en un entero de 32 bits
	ls.font_color = Color8(rgba & 0xFF, (rgba >> 8) & 0xFF, (rgba >> 16) & 0xFF, (rgba >> 24) & 0xFF)
	l.label_settings = ls
	if int(tm["m_Anchor"]) != 4 or int(tm["m_Alignment"]) != 1:
		_error("%s: anclaje o alineación de TextMesh no previstos" % go["name"])
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(ls.font_size * 12, ls.font_size * 2)
	l.position = -l.size / 2.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = not mr.get("DESACTIVADO", false) # MeshRenderer desactivado: lo activa el código
	escala.add_child(l)
	var anim: Dictionary = _comp(go, "Animator", false)
	if not anim.is_empty():
		_animDeControlador(raiz, anim)
	return raiz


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


func _curtainsManager() -> void:
	var go := _go("CurtainsManager")
	var cm := Node2D.new()
	cm.name = "CurtainsManager"
	cm.set_script(load("res://scripts/CurtainsManager.gd"))
	cm.position = _pos(_comp(go, "Transform"))
	var c: Dictionary = _comp(go, "CurtainsManager")
	for campo in ["curtainAPrefab", "curtainBPrefab"]:
		var lista: Array[PackedScene] = []
		for ref in c[campo]:
			lista.append(_prefab(ref))
		cm.set(campo, lista)
	_raiz.add_child(cm)


func _levelEditor() -> void:
	_raiz.add_child(_marcador(_go("LevelEditor")))


## Nodo vacío con el nombre, la posición, la etiqueta y la actividad del GameObject (y de sus hijos)
func _marcador(go: Dictionary) -> Node2D:
	var n := Node2D.new()
	n.name = go["name"]
	_grupoDeTag(n, go)
	var tr: Dictionary = _comp(go, "Transform", false)
	if not tr.is_empty():
		n.position = _pos(tr)
	if go.get("INACTIVO", false):
		_desactiva(n)
	for h in go.get("children", []):
		n.add_child(_marcador(h))
	return n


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

func _animDeControlador(padre: Node, anim: Dictionary) -> void:
	if anim.get("DESACTIVADO", false):
		return
	var ctrl := String(anim["m_Controller"]).trim_prefix("asset:").get_file().get_basename()
	var lib_ruta := "res://assets/Animations/%s_lib.tres" % ctrl
	var lib: AnimationLibrary = load(lib_ruta)
	if lib == null:
		_error("%s: no existe %s" % [padre.name, lib_ruta])
		return
	var inicial := _estadoInicial(ctrl)
	if not lib.has_animation(inicial):
		_error("%s sin la animación %s" % [lib_ruta, inicial])
		return
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	ap.add_animation_library("", lib)
	ap.root_node = NodePath("..")
	ap.autoplay = inicial
	padre.add_child(ap)


## Estado inicial del controlador según .port/animaciones.md (salida de convert_anims)
func _estadoInicial(controlador: String) -> String:
	var texto := FileAccess.get_file_as_string("res://.port/animaciones.md")
	var i := texto.find("/%s.controller" % controlador)
	if i < 0:
		_error("controlador %s no está en animaciones.md" % controlador)
		return ""
	var j := texto.find("estado inicial: **", i)
	var fin := texto.find("**", j + 18)
	return texto.substr(j + 18, fin - j - 18)


# --- Utilidades ---

func _go(nombre: String) -> Dictionary:
	for n in _volcado:
		if n.get("name") == nombre:
			return n
	_error("no está %s en el volcado" % nombre)
	return {}


func _comp(go: Dictionary, tipo: String, obligatorio := true) -> Dictionary:
	for c in go.get("components", []):
		if c.get("type") == tipo:
			return c
	if obligatorio:
		_error("%s sin componente %s" % [go.get("name"), tipo])
	return {}


func _overrides(go: Dictionary) -> Dictionary:
	var d := {}
	for o in go.get("overrides", []):
		var partes := String(o).split(" = ", true, 1)
		if partes.size() == 2:
			d[partes[0]] = partes[1].trim_prefix("\"").trim_suffix("\"")
	return d


func _pos(tr: Dictionary) -> Vector2:
	var p: Array = tr.get("pos", [0, 0])
	return Vector2(float(p[0]) * PX, -float(p[1]) * PX)


func _color(c: Array) -> Color:
	return Color(c[0], c[1], c[2], c[3])


func _prefab(ref: String) -> PackedScene:
	# "asset:Prefabs/Transitions/x.prefab#123" -> res://scenes/prefabs/Transitions/x.tscn
	var rel := ref.trim_prefix("asset:Prefabs/").split("#")[0].trim_suffix(".prefab")
	var ps: PackedScene = load(PREFABS + rel + ".tscn")
	if ps == null:
		_error("no existe el prefab " + rel)
	return ps


func _grupoDeTag(n: Node, go: Dictionary) -> void:
	var tag := String(go.get("tag", ""))
	if tag != "" and tag != "Untagged":
		n.add_to_group(tag, true)


func _desactiva(n: CanvasItem) -> void:
	n.visible = false
	n.process_mode = Node.PROCESS_MODE_DISABLED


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


func _ponOwner(nodo: Node, owner_: Node) -> void:
	for h in nodo.get_children():
		h.owner = owner_
		if h.scene_file_path == "":
			_ponOwner(h, owner_)


func _error(msg: String) -> void:
	_errores += 1
	printerr("construir_main: " + msg)
