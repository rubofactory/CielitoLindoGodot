## Construye las escenas de los prefabs que instancia Main (tarea 3 de main-escena-y-niveles) y las texturas de
## sus luces 2D. Los datos salen de los volcados de dump_asset.py (.port/tmp/prefabs/*.txt) leídos a mano.
## Uso (dos pasos: las texturas de luz se importan antes de usarlas en las escenas):
##   godot --headless --path . --script res://tools/construir_prefabs_main.gd -- luces
##   godot --headless --path . --import
##   godot --headless --path . --script res://tools/construir_prefabs_main.gd
##
## Convenciones (design D1, D2, D5):
## - La raíz es el nodo del GameObject raíz: Sprite2D si tiene SpriteRenderer, Node2D si no.
## - z_index = índice de sorting layer * 100 + sortingOrder; light_mask = bit (índice + 1), 0 si el material es Unlit.
## - El color del SpriteRenderer va a self_modulate (en Unity no afecta a los hijos).
## - Animator -> AnimationPlayer hijo (root_node "..") con la librería de convert_anims y el estado inicial en autoplay.
## - Rigidbody2D Kinematic o sin Rigidbody2D -> cuerpo hijo con el collider: Area2D si es trigger,
##   AnimatableBody2D si es Kinematic, StaticBody2D si no hay Rigidbody2D. Ninguno es Dynamic.
## - Capa Unity n -> collision_layer bit n; la matriz de colisiones del original es todas con todas.
## - Scripts de comportamiento: PlayerMovementCR en Player y DoorBehaviour en Door (movimiento-jugador);
##   RockMovement en Rock (elementos-de-nivel), con las máscaras de capa de su volcado; TerrainBehaviour en Terrain,
##   con su explosionPrefab; DemonBehaviour en Daemon, con los valores, máscaras y salpicones de su volcado y los
##   datos de su Rigidbody2D; GargoyleBehaviour en Gargoyle y SaintBehaviour en Saint, igual.
## - LuzAscensoCono (FX/): PointLight2D con la textura de cono del modo luces y la animación de convert_anims.py.
## - Brochas del editor de niveles (LevelEditor/, editor-de-niveles D3): Sprite2D, BoxCollider2DRaton y
##   LevelEditorBrush, y SelectorEditor, con los volcados JSON completos de Prefabs/LevelEditor/*.prefab.
## - Efectos de partículas (FX/): ParticulasUnity con los valores del volcado JSON completo del prefab, que hay que
##   generar antes: dump_asset.py <prefab> --full --json -o .port/tmp/prefabs/FX/<nombre>.json
extends SceneTree

const SALIDA := "res://scenes/prefabs/"
const LUCES := "res://assets/Generated/Lights/"
const SORTING := ["Background", "Platforms", "Shadows", "Doors", "Terrain", "Rocks", "Ladders", "Demons", "Player", "Default"]
const TODAS_LAS_CAPAS := 0xFFFFFFFF
const LUZ_PX_POR_UNIDAD := 8 # resolución de las texturas de luz generadas

var _sprites: Dictionary
var _errores := 0


func _init() -> void:
	_sprites = JSON.parse_string(FileAccess.get_file_as_string("res://.port/sprites.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SALIDA + "Decorators"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SALIDA + "Transitions"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SALIDA + "FX"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LUCES))
	if "luces" in OS.get_cmdline_user_args():
		_construirLuces()
		print("construir_prefabs_main luces: %s" % ("OK" if _errores == 0 else "%d ERRORES" % _errores))
		quit(1 if _errores else 0)
		return

	# --- Efectos de partículas (elementos-de-nivel D6): antes que los prefabs que los instancian ---
	for nombre in ["TerrainExplosion2", "SalpiconLava", "SalpiconLava2"]:
		_guardar(_efectoDelVolcado(nombre), "FX/" + nombre)

	# Luz celestial del santo (elementos-de-nivel D6): PointLight2D con la textura de cono generada en el modo luces,
	# la animación de intensidad convertida con convert_anims.py y el evento Destroy de DestroyGameObject
	_guardar(_luzAscensoCono(), "FX/LuzAscensoCono")

	# --- Elementos del nivel ---
	var r := _sprite("Rock", "Sprites/Rocks/roca0003.png", "Terrain", 0)
	r.set_script(load("res://scripts/RockMovement.gd"))
	_mascarasDelVolcado(r, "Rock", "RockMovement") # rocksLayer, terrainLayer, playerLayer y demonsLayer
	_cuerpo(r, "area", 11, Vector2(2, 2))
	_guardar(r, "Rock")

	var t := _sprite("Terrain", "Sprites/Terrain/tierra0001.png", "Terrain", 0)
	t.set_script(load("res://scripts/TerrainBehaviour.gd"))
	t.set("explosionPrefab", load(SALIDA + "FX/TerrainExplosion2.tscn"))
	_cuerpo(t, "static", 12, Vector2(2, 2))
	_anim(t, "res://assets/Animations/Terrain_lib.tres", "Terrain")
	_guardar(t, "Terrain")

	var d := _sprite("Door", "Sprites/Doors/door_001.png", "Doors", 0)
	d.set_script(load("res://scripts/DoorBehaviour.gd"))
	d.add_to_group("Door", true)
	_cuerpo(d, "area", 0, Vector2(1, 1))
	_anim(d, "res://assets/Animations/Door_lib.tres", "DoorClosed")
	_guardar(d, "Door")

	# --- Decoraciones ---
	var vela := Node2D.new()
	vela.name = "Candle(CD)"
	var vs := _sprite("CandleSprite", "Sprites/Decorators/Candles/candle1.png", "Platforms", 0)
	_hijo(vela, vs)
	var luz := PointLight2D.new()
	luz.name = "PointLight2D"
	luz.position = Vector2(0, -0.5 * 16)
	luz.color = Color(0.8774, 0.7699, 0.0869, 1)
	luz.energy = 1.2
	luz.texture = load(LUCES + "candle_point.png")
	luz.texture_scale = 16.0 / LUZ_PX_POR_UNIDAD
	luz.range_item_cull_mask = _bitSorting("Background")
	_hijo(vela, luz)
	_anim(vela, "res://assets/Animations/Candle_lib.tres", "CandleGroup")
	_guardar(vela, "Decorators/Candle(CD)")

	for nombre in ["HailMark(M1)", "spiderwebLeft(SPWL)", "spiderwebRight(SPWR)", "pileOfBonesBig(POBB)",
			"pileOfBonesSmall(POBS)", "pileOfBonesLeft(POBL)", "pileOfBonesRight(POBR)"]:
		var datos := _decoracionDelVolcado(nombre)
		var dec := _sprite(nombre, datos["sprite"], "Background", datos["order"], datos["color"])
		dec.scale = datos["scale"] # spiderwebRight y pileOfBonesLeft tienen la raíz reflejada (escala -1 en X)
		_guardar(dec, "Decorators/" + nombre)

	# --- Enemigos y santos ---
	var dm := _sprite("Daemon", "Sprites/Daemons/Demon/demon0003.png", "Demons", 0)
	dm.set_script(load("res://scripts/DemonBehaviour.gd"))
	_npcDelVolcado(dm, "Daemon", "DemonBehaviour", &"DemonHit")
	_cuerpo(dm, "animatable", 10, Vector2(2, 2))
	_anim(dm, "res://assets/Animations/Daemon_lib.tres", "DemonStand")
	_guardar(dm, "Daemon")

	var s := _sprite("Saint", "Sprites/Daemons/Saint/saint0002.png", "Default", 0)
	s.set_script(load("res://scripts/SaintBehaviour.gd"))
	_npcDelVolcado(s, "Saint", "SaintBehaviour", &"SaintHitted")
	_cuerpo(s, "animatable", 10, Vector2(2, 2))
	_anim(s, "res://assets/Animations/Saint_lib.tres", "SaintStand")
	_guardar(s, "Saint")

	var g := _sprite("Gargoyle", "Sprites/Daemons/Gargoyle/gargola003.png", "Default", 0)
	g.set_script(load("res://scripts/GargoyleBehaviour.gd"))
	_npcDelVolcado(g, "Gargoyle", "GargoyleBehaviour", &"GargoyleHitted")
	_cuerpo(g, "animatable", 10, Vector2(2, 2))
	_anim(g, "res://assets/Animations/Gargoyle_lib.tres", "GargoyleStand")
	_guardar(g, "Gargoyle")

	# --- Guadaña que vuela hasta el otro personaje al cambiar el control (movimiento-jugador) ---
	var gu := _sprite("scythe", "Sprites/Dead/Scythe/scythe.png", "Default", 0)
	# rot_z -152,88 del prefab: en Godot el giro positivo es horario. throwScythe la instancia con rotación 0
	gu.rotation_degrees = 152.8801
	_guardar(gu, "scythe")

	# --- Jugador (el segundo jugador es una instancia de esta escena en Main) ---
	var p := _sprite("Player", "Sprites/Dead/dead0004.png", "Player", 0)
	p.set_script(load("res://scripts/PlayerMovementCR.gd"))
	# Valores del volcado de Player.prefab: máscaras de capa de los rayos y prefab de la guadaña
	p.set("rocksLayer", 1 << 11)
	p.set("terrainLayer", 1 << 12)
	p.set("demonsLayer", 1 << 10)
	p.set("playerLayer", 1 << 13)
	p.set("playerControlID", 0)
	p.set("scythePrefab", load(SALIDA + "scythe.tscn"))
	# Sin grupo: la etiqueta (Player o CoPlayer) la pone cada instancia en Main, porque en Godot una instancia
	# no puede quitar un grupo heredado de su escena y el CoPlayer acabaría también en el grupo Player
	_cuerpo(p, "animatable", 13, Vector2(2, 2), Vector2(0, 1))
	_anim(p, "res://assets/Animations/Player_lib.tres", "Stand")
	# ColorController: componente desactivado en el prefab; la instancia CoPlayer de Main lo activa
	var cc := Node.new()
	cc.name = "ColorController"
	cc.set_script(load("res://scripts/ColorController.gd"))
	cc.set("enabled", false)
	_hijo(p, cc)
	_guardar(p, "Player")

	# --- Selector de niveles ---
	var n := _textMesh("LevelNumberSelect", "123", 40, 1.0, Color.WHITE)
	n.scale = Vector2(0.5449, 0.5449)
	_guardar(n, "LevelNumberSelect")
	var sel := _sprite("Selector", "Sprites/selector.png", "Default", 0, Color.WHITE, false)
	_guardar(sel, "Selector")

	# --- Editor de niveles (editor-de-niveles D3): brochas de la paleta, que también son los gráficos de lo
	# colocado, y el selector que marca la brocha activa ---
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SALIDA + "LevelEditor"))
	for nombre in ["PlatformBrush", "LadderBrush", "RockBrush", "TerrainBrush", "DemonBrush", "SaintBrush",
			"GargoyleBrush", "PlayerBrush", "CoPlayerBrush", "EraserBrush", "DoorBrush"]:
		_guardar(_brochaDelVolcado(nombre), "LevelEditor/" + nombre)
	_guardar(_spriteDelVolcado("LevelEditor/SelectorEditor"), "LevelEditor/SelectorEditor")

	# --- Telones: mismo prefab cambiando la textura (volcados idénticos salvo el sprite) ---
	for i in range(1, 6):
		for lado in ["A", "B"]:
			var nombre := "cortina_catrina%d_lite%s_Unlit" % [i, lado]
			var datos := _cortinaDelVolcado(nombre)
			_guardar(_sprite(nombre, datos["sprite"], "Default", datos["order"], Color.WHITE, false), "Transitions/" + nombre)

	print("construir_prefabs_main: %s" % ("OK" if _errores == 0 else "%d ERRORES" % _errores))
	quit(1 if _errores else 0)


func _construirLuces() -> void:
	_texturaLuzPuntual("candle_point", 3.0, 0.0, 270.0, 350.0, 0.45)
	# Luces freeform de Main (Lightning)
	_texturaLuzPoligonal("luz_infernal", PackedVector2Array([
		Vector2(-13.194063, -13.964621), Vector2(27.60207, -14.083779), Vector2(21.184536, -2.2709074), Vector2(-8.851254, -2.2019424)]),
		4.96, 0.5)
	_texturaLuzPoligonal("luz_celestial", PackedVector2Array([
		Vector2(-13.526561, -0.2214365), Vector2(26.715408, -0.4514284), Vector2(29.607773, 11.028949), Vector2(-16.49867, 11.54124)]),
		4.96, 0.5)
	# Luz del santo al subir al cielo (FX/LuzAscensoCono.prefab, elementos-de-nivel D6): cono de 57,38° con el borde duro
	var l2d := _componenteJson("FX/LuzAscensoCono", "Light2D")
	_texturaLuzPuntual("luz_ascenso_cono", l2d["m_PointLightOuterRadius"], l2d["m_PointLightInnerRadius"],
			l2d["m_PointLightInnerAngle"], l2d["m_PointLightOuterAngle"], l2d["m_FalloffIntensity"])


# --- Construcción de nodos ---

func _sprite(nombre: String, ruta: String, sorting: String, orden: int, color := Color.WHITE, lit := true) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = nombre
	var res := "res://assets/" + ruta
	sp.texture = load(res)
	if sp.texture == null:
		_error("no existe " + res)
	var info: Dictionary = _sprites.get(res, {})
	var gd: Dictionary = info.get("godot", {"centered": true, "offset": [0, 0]})
	sp.centered = gd.get("centered", true)
	sp.offset = Vector2(gd["offset"][0], gd["offset"][1])
	sp.z_index = SORTING.find(sorting) * 100 + orden
	sp.light_mask = _bitSorting(sorting) if lit else 0
	sp.self_modulate = color
	return sp


## TextMesh + MeshRenderer: Node2D con la escala de Unity (la que animan los clips) y, dentro, un Label.
## Alto de la línea en Unity: fontSize * characterSize / 10 unidades. El Label usa font_size = fontSize, así que
## su nodo intermedio escala 16 * characterSize / 10 px por px de fuente. Anchor MiddleCenter y Alignment Center.
func _textMesh(nombre: String, texto: String, tamFuente: int, tamCaracter: float, color: Color) -> Node2D:
	var raiz := Node2D.new()
	raiz.name = nombre
	raiz.z_index = SORTING.find("Default") * 100
	var escala := Node2D.new()
	escala.name = "TextMesh"
	escala.scale = Vector2.ONE * 16.0 * tamCaracter / 10.0
	_hijo(raiz, escala)
	var l := Label.new()
	l.name = "Label"
	l.text = texto
	l.light_mask = 0 # el material de la fuente no recibe luces 2D
	var ls := LabelSettings.new()
	ls.font = load("res://assets/Fonts/ELRIOTT2.TTF")
	ls.font_size = tamFuente
	ls.font_color = color
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(tamFuente * 12, tamFuente * 2)
	l.position = -l.size / 2.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hijo(escala, l)
	return raiz


func _cuerpo(padre: Node2D, tipo: String, capaUnity: int, tam: Vector2, offset := Vector2.ZERO) -> void:
	var cuerpo: CollisionObject2D
	match tipo:
		"area":
			cuerpo = Area2D.new()
			cuerpo.name = "Area2D"
		"static":
			cuerpo = StaticBody2D.new()
			cuerpo.name = "StaticBody2D"
		"animatable":
			var a := AnimatableBody2D.new()
			a.sync_to_physics = false # lo mueve el script por su transform, como un Rigidbody2D Kinematic
			cuerpo = a
			cuerpo.name = "AnimatableBody2D"
	cuerpo.collision_layer = 1 << capaUnity
	cuerpo.collision_mask = TODAS_LAS_CAPAS
	_hijo(padre, cuerpo)
	var forma := CollisionShape2D.new()
	forma.name = "BoxCollider2D"
	var rect := RectangleShape2D.new()
	rect.size = tam * 16.0
	forma.shape = rect
	forma.position = Vector2(offset.x, -offset.y) * 16.0
	_hijo(cuerpo, forma)


func _anim(padre: Node, libreria: String, inicial: String) -> void:
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib: AnimationLibrary = load(libreria)
	if lib == null or not lib.has_animation(inicial):
		_error("%s sin la animación %s" % [libreria, inicial])
		return
	ap.add_animation_library("", lib)
	ap.root_node = NodePath("..")
	ap.autoplay = inicial
	_hijo(padre, ap)


func _hijo(padre: Node, hijo: Node) -> void:
	padre.add_child(hijo)


func _guardar(raiz: Node, ruta: String) -> void:
	_ponOwner(raiz, raiz)
	var ps := PackedScene.new()
	var err := ps.pack(raiz)
	if err == OK:
		err = ResourceSaver.save(ps, SALIDA + ruta + ".tscn")
	if err != OK:
		_error("no se guarda %s (%d)" % [ruta, err])
	raiz.free()


func _ponOwner(nodo: Node, owner_: Node) -> void:
	for h in nodo.get_children():
		h.owner = owner_
		_ponOwner(h, owner_)


func _bitSorting(sorting: String) -> int:
	return 1 << (SORTING.find(sorting) + 1)


# --- Datos de los volcados que solo cambian el sprite ---

func _decoracionDelVolcado(nombre: String) -> Dictionary:
	var texto := FileAccess.get_file_as_string("res://.port/tmp/prefabs/%s.txt" % nombre)
	var sr: Dictionary = _componente(texto, "SpriteRenderer")
	var tr: Dictionary = _componente(texto, "Transform", false)
	var c: Array = sr["m_Color"]
	if int(sr["m_FlipX"]) or int(sr["m_FlipY"]):
		_error(nombre + ": flipX/flipY no previstos")
	var esc: Array = tr.get("scale", [1, 1, 1])
	return {"sprite": String(sr["m_Sprite"]).trim_prefix("asset:"), "order": int(sr["m_SortingOrder"]),
			"color": Color(c[0], c[1], c[2], c[3]), "scale": Vector2(esc[0], esc[1])}


## Efecto de partículas desde su volcado JSON (.port/tmp/prefabs/FX/<nombre>.json, dump_asset.py --full --json):
## ParticulasUnity con los valores de los módulos que usa (D6). Avisa si el volcado usa algo que no imita.
func _efectoDelVolcado(nombre: String) -> Node2D:
	var datos: Array = JSON.parse_string(FileAccess.get_file_as_string("res://.port/tmp/prefabs/FX/%s.json" % nombre))
	var go: Dictionary = datos[0]
	var ps: Dictionary = {}
	var rend: Dictionary = {}
	for c in go["components"]:
		if c["type"] == "ParticleSystem":
			ps = c
		elif c["type"] == "ParticleSystemRenderer":
			rend = c
	var ini: Dictionary = ps["InitialModule"]
	var forma: Dictionary = ps["ShapeModule"]
	var emision: Dictionary = ps["EmissionModule"]
	if int(ps["looping"]) or int(ps["stopAction"]) != 2 or int(forma["type"]) != 4 or int(emision["m_BurstCount"]) != 0:
		_error(nombre + ": bucle, stopAction, forma o ráfagas no previstos")
	for m in ["ColorModule", "VelocityModule", "ForceModule", "RotationModule", "NoiseModule", "CollisionModule"]:
		if int(ps[m]["enabled"]):
			_error("%s: módulo %s no previsto" % [nombre, m])
	for campo in ["startLifetime", "startSpeed", "startSize", "gravityModifier"]:
		if int(ini[campo]["minMaxState"]) != 0:
			_error("%s: %s no constante" % [nombre, campo])
	var n := Node2D.new()
	n.name = nombre
	n.set_script(load("res://scripts/ParticulasUnity.gd"))
	n.set("duracion", float(ps["lengthInSec"]))
	n.set("ritmo", float(emision["rateOverTime"]["scalar"]))
	n.set("vida", float(ini["startLifetime"]["scalar"]))
	n.set("velocidad", float(ini["startSpeed"]["scalar"]))
	n.set("tamano", float(ini["startSize"]["scalar"]))
	var c: Array = ini["startColor"]["maxColor"]
	n.set("color", Color(c[0], c[1], c[2], c[3]))
	n.set("gravedad", float(ini["gravityModifier"]["scalar"]))
	n.set("maxParticulas", int(ini["maxNumParticles"]))
	n.set("anguloCono", float(forma["angle"]))
	n.set("radioCono", float(forma["radius"]["value"]))
	n.set("rotacionForma", Vector2(forma["m_Rotation"][0], forma["m_Rotation"][1]))
	var tam: Dictionary = ps["SizeModule"]
	if int(tam["enabled"]):
		var claves := []
		for k in tam["curve"]["maxCurve"]["m_Curve"]:
			claves.append([float(k["time"]), float(k["value"]), float(k["inSlope"]), float(k["outSlope"])])
		n.set("curvaTamano", claves)
		n.set("multiplicadorTamano", float(tam["curve"]["scalar"]))
	n.z_index = SORTING.find(rend["sortingLayer"]) * 100 + int(rend["m_SortingOrder"])
	# Material Sprites-Default (builtin_default#10754): sin luces 2D, como un sprite Unlit
	n.light_mask = 0
	return n


## NPC (elementos-de-nivel D2 y D3): valores de su componente en el volcado (números, booleanos, máscaras de capa y
## prefabs de efectos ya generados en FX/), datos del Rigidbody2D y del BoxCollider2D para el integrador de
## NPCBehaviour y el estado de golpe de su Animator. Los campos sin propiedad en el port (luzSalpiconLavaPrefab) se
## dejan, como los prefabs que no se portan
func _npcDelVolcado(nodo: Node, prefab: String, componente: String, estadoDeGolpe: StringName) -> void:
	var texto := FileAccess.get_file_as_string("res://.port/tmp/prefabs/%s.txt" % prefab)
	var datos := _componente(texto, componente)
	for campo in datos:
		var valor = datos[campo]
		if not campo in nodo:
			continue
		if valor is float:
			nodo.set(campo, bool(valor) if typeof(nodo.get(campo)) == TYPE_BOOL else valor)
		elif valor is String and valor.begins_with("asset:Prefabs/FX/"):
			var ruta: String = SALIDA + "FX/" + String(valor).get_file().get_slice(".", 0) + ".tscn"
			if not ResourceLoader.exists(ruta):
				_error("%s.%s: falta %s" % [prefab, campo, ruta])
			nodo.set(campo, load(ruta))
	_mascarasDelVolcado(nodo, prefab, componente)
	var rb := _componente(texto, "Rigidbody2D")
	nodo.set("masa", rb["m_Mass"])
	nodo.set("amortiguacionLineal", rb.get("m_LinearDamping", rb.get("m_LinearDrag")))
	nodo.set("amortiguacionAngular", rb.get("m_AngularDamping", rb.get("m_AngularDrag")))
	nodo.set("escalaGravedad", rb["m_GravityScale"])
	nodo.set("restricciones", int(rb["m_Constraints"]))
	var caja := _componente(texto, "BoxCollider2D")
	nodo.set("tamanoCaja", Vector2(caja["m_Size"][0], caja["m_Size"][1]))
	nodo.set("estadoDeGolpe", estadoDeGolpe)


## Componente de la raíz de un volcado JSON completo (.port/tmp/prefabs/<nombre>.json): el .txt recorta las líneas largas
## Sprite2D del SpriteRenderer de un volcado JSON (.port/tmp/prefabs/<nombre>.json): sprite, sorting layer y
## orden, color, y luces solo si el material es Lit
func _spriteDelVolcado(nombre: String) -> Sprite2D:
	var sr := _componenteJson(nombre, "SpriteRenderer")
	var c: Array = sr["m_Color"]
	var lit := not str(sr["m_Materials"][0]).ends_with("Unlit-Default.mat")
	return _sprite(nombre.get_file(), str(sr["m_Sprite"]).trim_prefix("asset:"), sr["sortingLayer"],
			int(sr["m_SortingOrder"]), Color(c[0], c[1], c[2], c[3]), lit)


## Prefab de brocha (LevelEditor/*Brush.prefab): Sprite2D, BoxCollider2DRaton con el collider del volcado (capa
## Default, solo para el ratón) y el nodo LevelEditorBrush con su brocha; el selector lo pone cada instancia de Main
func _brochaDelVolcado(nombre: String) -> Sprite2D:
	var sp := _spriteDelVolcado("LevelEditor/" + nombre)
	var bc := _componenteJson("LevelEditor/" + nombre, "BoxCollider2D")
	var area := Area2D.new()
	area.name = "BoxCollider2D"
	area.set_script(load("res://scripts/BoxCollider2DRaton.gd"))
	area.collision_layer = 1 # capa Default de Unity
	area.collision_mask = 0
	area.monitoring = false
	_hijo(sp, area)
	var forma := CollisionShape2D.new()
	forma.name = "Forma"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(bc["m_Size"][0], bc["m_Size"][1]) * 16.0
	forma.shape = rect
	forma.position = Vector2(bc["m_Offset"][0], -bc["m_Offset"][1]) * 16.0
	_hijo(area, forma)
	var b := Node.new()
	b.name = "LevelEditorBrush"
	b.set_script(load("res://scripts/LevelEditorBrush.gd"))
	b.set("brush", int(_componenteJson("LevelEditor/" + nombre, "LevelEditorBrush")["brush"]))
	_hijo(sp, b)
	return sp


func _componenteJson(nombre: String, tipo: String) -> Dictionary:
	var datos = JSON.parse_string(FileAccess.get_file_as_string("res://.port/tmp/prefabs/%s.json" % nombre))
	if datos is Array and not datos.is_empty():
		for c in datos[0]["components"]:
			if c["type"] == tipo:
				return c
	_error("%s: sin componente %s" % [nombre, tipo])
	return {}


## LuzAscensoCono.prefab: Light2D puntual (m_LightType 3) en cono, con DestroyGameObject y su Animator
func _luzAscensoCono() -> PointLight2D:
	var l2d := _componenteJson("FX/LuzAscensoCono", "Light2D")
	if int(l2d["m_LightType"]) != 3:
		_error("LuzAscensoCono: tipo de luz no previsto")
	var luz := PointLight2D.new()
	luz.name = "LuzAscensoCono"
	luz.texture = load(LUCES + "luz_ascenso_cono.png")
	if luz.texture == null:
		_error("falta la textura luz_ascenso_cono: ejecutar antes el modo luces")
	luz.texture_scale = 16.0 / LUZ_PX_POR_UNIDAD
	var c: Array = l2d["m_Color"]
	luz.color = Color(c[0], c[1], c[2], c[3])
	luz.energy = float(l2d["m_Intensity"])
	luz.blend_mode = Light2D.BLEND_MODE_ADD
	luz.range_item_cull_mask = _mascaraDeSortingLayers(l2d["m_ApplyToSortingLayers"])
	luz.set_script(load("res://scripts/DestroyGameObject.gd"))
	_anim(luz, "res://assets/Prefabs/FX/LuzAscensoCono_lib.tres", "AnimLuzAscensoCono")
	return luz


## m_ApplyToSortingLayers: ids de sorting layer (8 dígitos hex, little-endian) -> bits de light_mask (como en
## construir_main.gd)
func _mascaraDeSortingLayers(hex: String) -> int:
	# uniqueID -> nombre de las sorting layers (ProjectSettings/TagManager.asset del proyecto Unity)
	var ids := {3386409533: "Background", 1874127597: "Platforms", 2028399383: "Shadows", 2338877919: "Doors",
			4281166087: "Terrain", 3437717673: "Rocks", 3282554929: "Ladders", 3006115169: "Demons",
			2179397535: "Player", 0: "Default"}
	var mascara := 0
	var s := hex.trim_suffix("i")
	for k in range(0, s.length() - 7, 8):
		var trozo := s.substr(k, 8)
		var v := 0
		for b in 4:
			v |= trozo.substr(b * 2, 2).hex_to_int() << (8 * b)
		if ids.has(v):
			mascara |= _bitSorting(ids[v])
		else:
			_error("sorting layer %d desconocida" % v)
	return mascara


## Pone en el nodo las máscaras de capa (LayerMask) del componente del volcado: {"mask": ["Rocks", ...]} -> bits
func _mascarasDelVolcado(nodo: Node, prefab: String, componente: String) -> void:
	var datos := _componente(FileAccess.get_file_as_string("res://.port/tmp/prefabs/%s.txt" % prefab), componente)
	for campo in datos:
		if datos[campo] is Dictionary and datos[campo].has("mask"):
			var bits := 0
			for capa in datos[campo]["mask"]:
				var n := _capaUnity(capa)
				if n < 0:
					_error("%s.%s: capa %s desconocida" % [prefab, campo, capa])
				bits |= 1 << n
			nodo.set(campo, bits)


## Número de capa de Unity por su nombre (las de ProjectSettings: layer_N+1 de Godot es la capa N de Unity)
func _capaUnity(nombre: String) -> int:
	for i in range(1, 33):
		if ProjectSettings.get_setting("layer_names/2d_physics/layer_%d" % i, "") == nombre:
			return i - 1
	return -1


func _cortinaDelVolcado(nombre: String) -> Dictionary:
	var ruta := "res://.port/tmp/prefabs/%s.txt" % nombre
	var sr: Dictionary = _componente(FileAccess.get_file_as_string(ruta), "SpriteRenderer")
	return {"sprite": String(sr["m_Sprite"]).trim_prefix("asset:"), "order": int(sr["m_SortingOrder"])}


func _componente(texto: String, tipo: String, obligatorio := true) -> Dictionary:
	for linea in texto.split("\n"):
		var l := linea.strip_edges()
		if l.begins_with("· " + tipo + " "):
			return JSON.parse_string(l.substr(("· " + tipo + " ").length()))
	if obligatorio:
		_error("sin componente " + tipo)
	return {}


# --- Texturas de luz (design D5) ---
# Atenuación de URP: lineal con la distancia (radio interior 0) pasada por la curva de falloff. La curva exacta de
# Light2DLookupTexture no está en el proyecto: se aproxima con pow(a, 2 * falloffIntensity) (0,5 -> lineal).

func _texturaLuzPuntual(nombre: String, radio: float, radioInterior: float, anguloInterior: float, anguloExterior: float,
		falloff: float) -> void:
	var lado := int(ceil(radio * 2.0 * LUZ_PX_POR_UNIDAD))
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var centro := Vector2(lado, lado) / 2.0
	for y in lado:
		for x in lado:
			var v := (Vector2(x + 0.5, y + 0.5) - centro) / LUZ_PX_POR_UNIDAD
			var dist := v.length()
			var a := clampf((radio - dist) / maxf(radio - radioInterior, 0.0001), 0.0, 1.0)
			# Ángulo respecto al eje "arriba" de la luz (en la imagen, -y)
			var ang := rad_to_deg(Vector2(0, -1).angle_to(v)) if dist > 0.0 else 0.0
			var total := absf(ang) * 2.0
			var cono := 1.0
			if anguloExterior > anguloInterior:
				cono = clampf((anguloExterior - total) / (anguloExterior - anguloInterior), 0.0, 1.0)
			elif total > anguloExterior:
				cono = 0.0 # ángulos interior y exterior iguales: borde duro
			var valor := pow(a * cono, 2.0 * falloff)
			img.set_pixel(x, y, Color(1, 1, 1, valor))
	_guardarTextura(img, nombre)


func _texturaLuzPoligonal(nombre: String, poligono: PackedVector2Array, falloffTam: float, falloff: float) -> void:
	var minimo := poligono[0]
	var maximo := poligono[0]
	for p in poligono:
		minimo = minimo.min(p)
		maximo = maximo.max(p)
	minimo -= Vector2.ONE * falloffTam
	maximo += Vector2.ONE * falloffTam
	var tam := Vector2i(((maximo - minimo) * LUZ_PX_POR_UNIDAD).ceil())
	var img := Image.create(tam.x, tam.y, false, Image.FORMAT_RGBA8)
	for y in tam.y:
		for x in tam.x:
			# Píxel -> unidades de Unity (la imagen va de arriba abajo: y de Unity decrece)
			var u := Vector2(minimo.x + (x + 0.5) / LUZ_PX_POR_UNIDAD, maximo.y - (y + 0.5) / LUZ_PX_POR_UNIDAD)
			var a := 1.0
			if not Geometry2D.is_point_in_polygon(u, poligono):
				var d := INF
				for i in poligono.size():
					var c := Geometry2D.get_closest_point_to_segment(u, poligono[i], poligono[(i + 1) % poligono.size()])
					d = minf(d, u.distance_to(c))
				a = clampf(1.0 - d / falloffTam, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, pow(a, 2.0 * falloff)))
	_guardarTextura(img, nombre)
	# Centro de la textura respecto al origen de la luz, en px de Godot (offset del PointLight2D)
	var centro := (minimo + maximo) / 2.0
	print("  %s: %dx%d px, offset (%.3f, %.3f)" % [nombre, tam.x, tam.y, centro.x * 16.0, -centro.y * 16.0])


func _guardarTextura(img: Image, nombre: String) -> void:
	var ruta := LUCES + nombre + ".png"
	var err := img.save_png(ruta)
	if err != OK:
		_error("no se guarda " + ruta)


func _error(m: String) -> void:
	_errores += 1
	printerr("ERROR " + m)
