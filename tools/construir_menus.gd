## Construye las escenas de menú (cambio menus, design D1) a partir de los volcados JSON de dump_asset.py:
##   dump_asset.py <escena o prefab> --index .port/inventario/guid_index.json --json --full -o .port/tmp/<Nombre>.json
## Uso: godot --headless --path . --script res://tools/construir_menus.gd [-- FondoCalaveras Logo Title ...]
## Sin argumentos construye el prefab FondoCalaveras y todas las escenas de ESCENAS.
##
## Traducción (además de la común de construccion_comun.gd):
## - SpriteRenderer -> Sprite2D con la textura, el pivote (offset de .port/sprites.json), el color en self_modulate y
##   escala = escala del Transform * 16 / PPU. Filtro lineal si la textura es bilineal en Unity (.port/notas.md).
##   Si el GameObject tiene hijos, Node2D con el Transform y el Sprite2D como hijo "SpriteRenderer".
## - Cada MonoBehaviour del juego -> nodo hijo con el nombre del componente, su script de scripts/ y sus campos.
##   Un campo que apunta a otro GameObject ("->Nombre (Componente)") se resuelve al nodo de ese GameObject.
##   Un MonoBehaviour desactivado no se porta: en estas escenas no hace nada (sus colliders también lo están).
## - BoxCollider2D activo -> Area2D "BoxCollider2D" (BoxCollider2DRaton.gd) que reparte OnMouseDown (design D4), con la
##   z de mundo del original en profundidad.
## - Prefab FondoCalaveras -> instancia con la posición, la escala y el color del SpriteRenderer de sus overrides.
## - Orden de dibujo: todo está en la sorting layer Default con orden 0, así que Unity ordena por la Z (lo más lejano
##   primero). Los hijos de la raíz se reordenan por Z decreciente; z_index queda como en Main.
## - No se portan: GameManager, PersistenceManager, AudioManager, CursorVisibility, FPSLimitter y AspectUtility
##   (autoloads o ajustes del proyecto), EventSystem, AudioListener, los controles táctiles y Branding/VersionText
##   inactivos se portan como inactivos.
extends "res://tools/construccion_comun.gd"

const ESCENAS := ["Logo", "Title", "Options", "Language", "DeleteProgress", "InfoScrolled", "Intro10", "Intro20", "Intro30",
		"Ending10", "Ending10Free", "GameOver", "EndingArcadeMode"]
const VOLCADOS := "res://.port/tmp/"
const SALIDA := "res://scenes/"
const SCRIPTS := "res://scripts/"

## GameObjects que no se portan (autoloads del proyecto o sin equivalente)
const GO_IGNORADOS := ["GameManager", "PersistenceManager", "AudioManager", "CursorVisibility", "EventSystem"]
## Componentes que no son scripts del juego o que ya traduce otra parte del generador
const COMP_NO_SCRIPT := ["Transform", "RectTransform", "Camera", "AudioListener", "UniversalAdditionalCameraData",
		"AspectUtility", "FPSLimitter", "MeshRenderer", "TextMesh", "SpriteRenderer", "Animator", "BoxCollider2D",
		"Canvas", "CanvasScaler", "GraphicRaycaster", "CanvasRenderer", "Text", "Image", "TouchButton"]
## Campos de componentes que no se portan: referencias a los controles táctiles
const CAMPOS_IGNORADOS := ["ButtonNEXT_SCENE"]

var _sprites: Dictionary
## Campos de componentes que apuntan a otro GameObject ("->Nombre (Componente)"): [nodo del script, campo, nombre].
## Se resuelven al terminar la escena, cuando ya están todos sus nodos
var _referencias: Array = []


func _init() -> void:
	_nombre = "construir_menus"
	_sprites = JSON.parse_string(FileAccess.get_file_as_string("res://.port/sprites.json"))
	var pedidas := Array(OS.get_cmdline_user_args())
	if pedidas.is_empty():
		pedidas = ["FondoCalaveras"] + ESCENAS
	for nombre in pedidas:
		if nombre == "FondoCalaveras":
			_fondoCalaveras()
		elif nombre in ESCENAS:
			_escena(nombre)
		else:
			_error("escena desconocida " + nombre)
	print("construir_menus: %s" % ("OK" if _errores == 0 else "%d ERRORES" % _errores))
	quit(1 if _errores else 0)


# --- Prefab ---

func _fondoCalaveras() -> void:
	if not _leeVolcado(VOLCADOS + "FondoCalaveras.json"):
		return
	_raiz = _spriteDe(_volcado[0]) as Node2D
	_raiz.name = "FondoCalaveras"
	_guarda(PREFABS + "FondoCalaveras.tscn")


# --- Escenas ---

func _escena(nombre: String) -> void:
	if not _leeVolcado(VOLCADOS + nombre + ".json"):
		return
	_raiz = Node2D.new()
	_raiz.name = nombre
	if ResourceLoader.exists(SCRIPTS + nombre + ".gd"):
		_raiz.set_script(load(SCRIPTS + nombre + ".gd")) # script propio de la escena (Logo: atajo --pantalla)
	_camara()
	_componentesScript(_raiz.get_node("Main Camera"), _go("Main Camera"))
	for go in _volcado:
		if go["name"] in GO_IGNORADOS or go["name"] == "Main Camera":
			continue
		var n := _nodoDe(go)
		if n != null:
			_raiz.add_child(n)
	_ordenaPorZ()
	for r in _referencias:
		var destino := _raiz.find_child(r[2], true, false)
		if destino == null:
			_error("%s.%s: no se encuentra %s" % [r[0].name, r[1], r[2]])
		else:
			r[0].set(r[1], destino)
	_referencias.clear()
	_guarda(SALIDA + nombre + ".tscn")


## Nodo de un GameObject y sus hijos
func _nodoDe(go: Dictionary) -> Node:
	if go.has("prefab"):
		return _instanciaDePrefab(go)
	if go["name"] == "CurtainsManager":
		_curtainsManager() # lo añade a _raiz: se saca para devolverlo
		var nodo := _raiz.get_node("CurtainsManager")
		_raiz.remove_child(nodo)
		return nodo
	var n: Node
	if not _comp(go, "Canvas", false).is_empty():
		n = _canvasDe(go)
	elif not _comp(go, "TextMesh", false).is_empty():
		n = _textMeshDe(go, true)
		_rotacion(n, go)
		var anim: Dictionary = _comp(go, "Animator", false)
		if not anim.is_empty():
			_animDeControlador(n, anim) # no añade nada si el Animator está desactivado (el de DeveloperInfo)
		for h in go.get("children", []):
			var hn := _nodoDe(h)
			if hn != null:
				n.add_child(hn)
	elif not _comp(go, "SpriteRenderer", false).is_empty():
		n = _spriteDe(go)
	else:
		n = _nodo2D(go)
	if go.get("INACTIVO", false):
		_desactiva(n)
	_componentesScript(n, go)
	_collider(n, go)
	n.set_meta("z_unity", _zUnity(go))
	return n


## Node2D con el Transform del GameObject, su etiqueta y sus hijos
func _nodo2D(go: Dictionary) -> Node2D:
	var n := Node2D.new()
	n.name = go["name"]
	_grupoDeTag(n, go)
	var tr: Dictionary = _comp(go, "Transform", false)
	if not tr.is_empty():
		n.position = _pos(tr)
		var esc: Array = tr.get("scale", [1, 1, 1])
		n.scale = Vector2(esc[0], esc[1])
		_rotacion(n, go)
	for h in go.get("children", []):
		var hn := _nodoDe(h)
		if hn != null:
			n.add_child(hn)
	return n


func _rotacion(n: Node2D, go: Dictionary) -> void:
	var tr: Dictionary = _comp(go, "Transform", false)
	if tr.has("rot_z"):
		n.rotation = deg_to_rad(-float(tr["rot_z"])) # Unity gira en sentido antihorario con Y hacia arriba


## SpriteRenderer: Sprite2D (o Node2D + Sprite2D "SpriteRenderer" si el GameObject tiene hijos)
func _spriteDe(go: Dictionary) -> Node2D:
	var sr: Dictionary = _comp(go, "SpriteRenderer")
	var tr: Dictionary = _comp(go, "Transform")
	var sp := Sprite2D.new()
	var info: Dictionary = {}
	if sr["m_Sprite"] == null:
		# Sin sprite propio: solo lo pone su Animator (el Logo de los créditos)
		if _comp(go, "Animator", false).is_empty():
			_error("%s: SpriteRenderer sin sprite ni Animator" % go["name"])
	else:
		var res := "res://assets/" + String(sr["m_Sprite"]).trim_prefix("asset:")
		sp.texture = load(res)
		if sp.texture == null:
			_error("%s: no existe %s" % [go["name"], res])
		info = _sprites.get(res, {})
		if info.is_empty():
			_error("%s: %s no está en .port/sprites.json" % [go["name"], res])
	var gd: Dictionary = info.get("godot", {"centered": true, "offset": [0, 0], "scale": 1.0})
	sp.centered = gd.get("centered", true)
	sp.offset = Vector2(gd["offset"][0], gd["offset"][1])
	if info.get("filter", "nearest") == "linear":
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sp.self_modulate = _color(sr["m_Color"])
	sp.flip_h = int(sr.get("m_FlipX", 0)) == 1
	sp.flip_v = int(sr.get("m_FlipY", 0)) == 1
	sp.z_index = SORTING.find(sr["sortingLayer"]) * 100 + int(sr["m_SortingOrder"])
	sp.light_mask = 0 # en los menús no hay luces 2D
	if int(sr.get("m_DrawMode", 0)) != 0:
		_error("%s: SpriteRenderer con drawMode no previsto" % go["name"])
	if sr.get("DESACTIVADO", false):
		sp.visible = false
	var ppu := float(gd.get("scale", 1.0))
	var esc: Array = tr.get("scale", [1, 1, 1])
	var raiz: Node2D
	if go.get("children", []).is_empty():
		sp.name = go["name"]
		sp.scale = Vector2(esc[0], esc[1]) * ppu
		raiz = sp
	else:
		raiz = Node2D.new()
		raiz.name = go["name"]
		raiz.scale = Vector2(esc[0], esc[1])
		sp.name = "SpriteRenderer"
		sp.scale = Vector2(ppu, ppu)
		raiz.add_child(sp)
		for h in go["children"]:
			var hn := _nodoDe(h)
			if hn != null:
				raiz.add_child(hn)
	raiz.position = _pos(tr)
	_rotacion(raiz, go)
	_grupoDeTag(raiz, go)
	var anim: Dictionary = _comp(go, "Animator", false)
	if not anim.is_empty():
		_animDeControlador(raiz, anim)
	return raiz


## Canvas uGUI de las intros: el de construccion_comun (que lo añade a _raiz) más los scripts de cada elemento.
## Los botones táctiles no se portan.
func _canvasDe(go: Dictionary) -> CanvasLayer:
	var capa := _canvas(go)
	_raiz.remove_child(capa)
	var escalador := capa.get_node("CanvasScaler")
	for h in go.get("children", []):
		var hn := escalador.get_node(String(h["name"]))
		if not _comp(h, "TouchButton", false).is_empty():
			escalador.remove_child(hn)
			hn.free()
			continue
		_componentesScript(hn, h)
	return capa


## Instancia de prefab con la posición y la escala de sus overrides
func _instanciaDePrefab(go: Dictionary) -> Node:
	var ps := _prefab("asset:" + String(go["prefab"]))
	if ps == null:
		return null
	var n: Node2D = ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	n.name = go["name"]
	var ov := _overrides(go)
	var raiz := String(go["prefab"]).get_file().get_basename()
	var t := raiz + " (Transform) :: "
	var ppu := n.scale.x / _escalaTransformDelPrefab(raiz)
	n.position = Vector2(float(ov.get(t + "m_LocalPosition.x", 0)), float(ov.get(t + "m_LocalPosition.y", 0))) * Vector2(PX, -PX)
	if ov.has(t + "m_LocalScale.x"):
		n.scale = Vector2(float(ov[t + "m_LocalScale.x"]), float(ov[t + "m_LocalScale.y"])) * ppu
	n.set_meta("z_unity", float(ov.get(t + "m_LocalPosition.z", 0)))
	# Overrides del SpriteRenderer raíz: el color (canal a canal, como los guarda Unity) va a self_modulate; el
	# sprite solo se admite si es el mismo del prefab (Ending10 lo repite junto a su alfa 1)
	var sr := raiz + " (SpriteRenderer) :: "
	for clave in ov:
		if not String(clave).begins_with(sr):
			continue
		var campo := String(clave).trim_prefix(sr)
		var sp := n as Sprite2D
		if campo.begins_with("m_Color.") and sp != null:
			var c := sp.self_modulate
			c[["r", "g", "b", "a"].find(campo.trim_prefix("m_Color."))] = float(ov[clave])
			sp.self_modulate = c
		elif campo == "m_Sprite" and sp != null and sp.texture != null \
				and String(ov[clave]).trim_prefix("asset:").get_file() == sp.texture.resource_path.get_file():
			pass
		else:
			_error("%s: override del SpriteRenderer no portado: %s = %s" % [go["name"], campo, ov[clave]])
	return n


## Escala del Transform raíz del prefab en su volcado (para separar la del PPU en la instancia)
func _escalaTransformDelPrefab(nombre: String) -> float:
	var datos = JSON.parse_string(FileAccess.get_file_as_string(VOLCADOS + nombre + ".json"))
	var esc: Array = _comp(datos[0], "Transform").get("scale", [1, 1, 1])
	return float(esc[0])


## MonoBehaviours del juego -> nodos hijos con su script y sus campos
func _componentesScript(n: Node, go: Dictionary) -> void:
	for c in go.get("components", []):
		var tipo := String(c["type"])
		if tipo in COMP_NO_SCRIPT or tipo in ["GameManager", "PersistenceManager", "AudioManager", "CursorVisibility",
				"EventSystem", "StandaloneInputModule"]:
			continue
		if c.get("DESACTIVADO", false):
			continue
		var ruta := SCRIPTS + tipo + ".gd"
		if not ResourceLoader.exists(ruta):
			_error("%s: falta el script %s" % [go["name"], ruta])
			continue
		var script: GDScript = load(ruta)
		if script == null or not script.can_instantiate():
			_error("%s: el script %s no se puede cargar" % [go["name"], ruta])
			continue
		var s := Node.new()
		s.name = tipo
		s.set_script(script)
		for campo in c:
			if campo == "type" or String(campo).begins_with("m_") or campo in CAMPOS_IGNORADOS:
				continue
			var actual = s.get(campo)
			if actual == null and not campo in s:
				_error("%s.%s: el script no tiene ese campo" % [tipo, campo])
				continue
			var v = c[campo]
			if v is String and String(v).begins_with("->"):
				# Referencia a otro GameObject de la escena: el nodo del GameObject (el del TextMesh, por ejemplo)
				_referencias.append([s, campo, String(v).trim_prefix("->").split(" (")[0]])
				continue
			match typeof(actual):
				TYPE_BOOL:
					v = int(v) != 0
				TYPE_INT:
					v = int(v)
				TYPE_FLOAT:
					v = float(v)
				TYPE_STRING:
					v = String(v)
			s.set(campo, v)
		n.add_child(s)


## BoxCollider2D activo -> Area2D con el rectángulo, que llama a OnMouseDown de los componentes hermanos
func _collider(n: Node, go: Dictionary) -> void:
	var bc: Dictionary = _comp(go, "BoxCollider2D", false)
	if bc.is_empty() or bc.get("DESACTIVADO", false):
		return
	var area := Area2D.new()
	area.name = "BoxCollider2D"
	area.set_script(load(SCRIPTS + "BoxCollider2DRaton.gd"))
	area.collision_layer = 1 # capa Default de Unity
	area.collision_mask = 0
	area.monitoring = false
	var forma := CollisionShape2D.new()
	forma.name = "Forma"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(bc["m_Size"][0], bc["m_Size"][1]) * PX
	forma.shape = rect
	forma.position = Vector2(bc["m_Offset"][0], bc["m_Offset"][1]) * Vector2(PX, -PX)
	area.add_child(forma)
	n.add_child(area)


func _zUnity(go: Dictionary) -> float:
	var tr: Dictionary = _comp(go, "Transform", false)
	var p: Array = tr.get("pos", [0, 0, 0])
	return float(p[2]) if p.size() > 2 else 0.0


## Unity dibuja lo más lejano (Z mayor) primero si coinciden sorting layer y orden: se reordena la raíz por Z
## decreciente (orden estable), con la cámara la primera
func _ordenaPorZ() -> void:
	var hijos := _raiz.get_children()
	var camara := _raiz.get_node("Main Camera")
	hijos.erase(camara)
	var orden := range(hijos.size())
	orden.sort_custom(func(a, b):
		var za: float = hijos[a].get_meta("z_unity", 0.0)
		var zb: float = hijos[b].get_meta("z_unity", 0.0)
		return za > zb or (za == zb and a < b))
	_raiz.move_child(camara, 0)
	for i in orden.size():
		_raiz.move_child(hijos[orden[i]], i + 1)
	_ponProfundidades(_raiz, 0.0)
	_quitaMetaZ(_raiz)


## profundidad de cada BoxCollider2DRaton = z de mundo de su GameObject en Unity: la suma de las z locales desde la
## raíz (los Transform de los menús no escalan en z). Con ella se reparte cada clic al collider más cercano (D1 de
## editor-de-niveles)
func _ponProfundidades(n: Node, zPadre: float) -> void:
	var z: float = zPadre + float(n.get_meta("z_unity", 0.0))
	for h in n.get_children():
		if h is BoxCollider2DRaton:
			(h as BoxCollider2DRaton).profundidad = z
		else:
			_ponProfundidades(h, z)


func _quitaMetaZ(n: Node) -> void:
	if n.has_meta("z_unity"):
		n.remove_meta("z_unity")
	for h in n.get_children():
		_quitaMetaZ(h)
