## Utilidades compartidas por los generadores de escenas (construir_main.gd, construir_menus.gd; design D1 de menus).
## Traducen el volcado JSON de dump_asset.py a nodos de Godot:
## - Main Camera -> Camera2D (CameraBackground.gd), zoom 720 / (2 * orthographicSize * 16), grupo MainCamera.
## - Canvas uGUI (Screen Space Overlay) -> CanvasLayer + Control "CanvasScaler" (CanvasScaler.gd); RectTransform ->
##   anclas y offsets del Control; Text -> Label; Image -> TextureRect; UITextI18n -> nodo hijo del Label.
## - TextMesh -> Node2D con la escala de Unity + Node2D "TextMesh" + Label (como LevelNumberSelect).
## - Animator -> AnimationPlayer con la librería convertida del controller y su estado inicial.
## Etiquetas (tags) -> grupos. GameObject inactivo -> visible = false y process_mode desactivado.
## Los generadores heredan de este script: extends "res://tools/construccion_comun.gd".
extends SceneTree

const PREFABS := "res://scenes/prefabs/"
const FUENTES := {"asset:Fonts/ELRIOTT2.TTF": "res://assets/Fonts/ELRIOTT2.TTF"}
const SORTING := ["Background", "Platforms", "Shadows", "Doors", "Terrain", "Rocks", "Ladders", "Demons", "Player", "Default"]
const PX := 16.0 # píxeles por unidad de Unity
## Alto de línea de Unity por unidad de tamaño de fuente (font.lineHeight / font.fontSize, leído del original)
const ALTO_LINEA_UNITY := {"res://assets/Fonts/ELRIOTT2.TTF": 1.0}

var _nombre := "construccion" # prefijo de los mensajes de error
var _volcado: Array
var _errores := 0
var _raiz: Node2D


## Lee un volcado JSON de dump_asset.py; false (con error) si no se puede
func _leeVolcado(ruta: String) -> bool:
	var datos = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	if not datos is Array:
		_error("no se puede leer " + ruta)
		return false
	_volcado = datos
	return true


## Guarda _raiz como escena en salida (con owners puestos) y libera el árbol
func _guarda(salida: String) -> void:
	_ponOwner(_raiz, _raiz)
	var ps := PackedScene.new()
	var err := ps.pack(_raiz)
	if err == OK:
		err = ResourceSaver.save(ps, salida)
	if err != OK:
		_error("no se guarda %s (%d)" % [salida, err])
	_raiz.free()
	_raiz = null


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
		if FUENTES.has(fuente):
			l.add_theme_constant_override("line_spacing",
					roundi(_interlineado(FUENTES[fuente], int(fd["m_FontSize"]), float(fd["m_LineSpacing"]))))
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
	if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		_anchoDeAjusteUnity(c as Label)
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


## Unity parte una línea cuando las palabras no caben; Godot cuenta también el espacio que las sigue. Se ensancha el
## rectángulo un espacio (por el lado hacia el que crece el texto) para que corte en el mismo sitio.
func _anchoDeAjusteUnity(l: Label) -> void:
	var fuente: Font = l.get_theme_font("font") if l.has_theme_font_override("font") else ThemeDB.fallback_font
	var espacio := fuente.get_char_size(" ".unicode_at(0), l.get_theme_font_size("font_size")).x
	match l.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_LEFT:
			l.offset_right += espacio
		HORIZONTAL_ALIGNMENT_RIGHT:
			l.offset_left -= espacio
			l.pivot_offset.x += espacio # el pivote se mide desde el borde izquierdo, que se ha movido
		_:
			l.offset_left -= espacio / 2.0
			l.offset_right += espacio / 2.0
			l.pivot_offset.x += espacio / 2.0


## line_spacing de Godot para que cada línea avance como en Unity: tamaño * lineHeight / fontSize * lineSpacing.
## Godot avanza ascenso + descenso + line_spacing (3 px por defecto), algo más que Unity.
func _interlineado(ruta: String, tam: int, lineSpacing: float) -> float:
	var f: Font = load(ruta)
	return tam * float(ALTO_LINEA_UNITY[ruta]) * lineSpacing - f.get_height(tam)


## TextMesh del mundo: Node2D con la escala de Unity, Node2D "TextMesh" (16 * characterSize / 10) y Label.
## Con crecer, el Label crece hacia los cuatro lados si el texto no cabe (textos de varias líneas o traducidos
## más largos), para seguir centrado como el anclaje MiddleCenter de Unity.
func _textMeshDe(go: Dictionary, crecer := false) -> Node2D:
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
	ls.line_spacing = _interlineado(FUENTES[tm["m_Font"]], ls.font_size, float(tm["m_LineSpacing"]))
	var rgba := int(tm["m_Color"]["rgba"]) # ABGR en un entero de 32 bits
	ls.font_color = Color8(rgba & 0xFF, (rgba >> 8) & 0xFF, (rgba >> 16) & 0xFF, (rgba >> 24) & 0xFF)
	l.label_settings = ls
	if int(tm["m_Anchor"]) != 4 or int(tm["m_Alignment"]) != 1:
		_error("%s: anclaje o alineación de TextMesh no previstos" % go["name"])
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(ls.font_size * 12, ls.font_size * 2)
	l.position = -l.size / 2.0
	if crecer:
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		l.grow_vertical = Control.GROW_DIRECTION_BOTH
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = not mr.get("DESACTIVADO", false) # MeshRenderer desactivado: lo activa el código
	escala.add_child(l)
	var anim: Dictionary = _comp(go, "Animator", false)
	if not anim.is_empty():
		_animDeControlador(raiz, anim)
	return raiz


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


func _ponOwner(nodo: Node, owner_: Node) -> void:
	for h in nodo.get_children():
		h.owner = owner_
		if h.scene_file_path == "":
			_ponOwner(h, owner_)


func _error(msg: String) -> void:
	_errores += 1
	printerr(_nombre + ": " + msg)
