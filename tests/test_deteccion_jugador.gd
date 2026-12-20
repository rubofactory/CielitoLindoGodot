## Detección del entorno del personaje (movimiento-jugador 1.3, 2.1 y 2.2; design D2): PhysicsCheck con rayos de
## física y casillas de los tilemaps, en niveles de usuario hechos a medida y en los niveles 1 y 200 del CSV.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_deteccion_jugador.gd
extends SceneTree

const NOMBRE := "deteccion_jugador"
## Flags que rellena PhysicsCheck; en cada caso se espera false salvo los que se indican
const FLAGS := ["leftNearWall", "rightNearWall", "downNearWall", "upNearWall", "isOnLadder", "isOverLadder",
		"upNearRock", "downNearRock", "rightNearRock", "leftNearRock",
		"upNearPlayer", "downNearPlayer", "rightNearPlayer", "leftNearPlayer",
		"upNearTerrain", "downNearTerrain", "rightNearTerrain", "leftNearTerrain",
		"downNearDemon", "upNearDemon", "rightNearDemon", "leftNearDemon"]
const OBJETOS := ["rigthRockToHit", "leftRockToHit", "rigthDemonToHit", "leftDemonToHit", "rigthTerrainToHit",
		"leftTerrainToHit"]
## Celda central de los casos: el jugador en la columna 7, fila 5 (de arriba abajo)
const C := Vector2i(7, 5)
const DIRS := {"right": Vector2i(1, 0), "left": Vector2i(-1, 0), "up": Vector2i(0, -1), "down": Vector2i(0, 1)}

var fallos := 0
var main: Node2D
var pl: PlayerMovementCR
var cp: PlayerMovementCR
var carpeta: String


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func _initialize() -> void:
	main = await AyudaPruebas.abreMain(self, NOMBRE)
	carpeta = "user://tests/" + NOMBRE
	pl = main.get_node("Player")
	cp = main.get_node("CoPlayer")

	await _dobles()
	await _casosPorDireccion()
	await _nivelesDelCsv()
	await _auxiliarIgualQueElPersonaje()

	await AyudaPruebas.cierra(self, main)
	print("test_deteccion_jugador: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- 1.3: los dobles reciben las llamadas ---

func _dobles() -> void:
	await AyudaPruebas.cargaNivel(self, carpeta, 1, {C: "PL", C + Vector2i(0, 1): "P", Vector2i(2, 9): "R",
			Vector2i(3, 9): "T", Vector2i(4, 9): "D"},
			{"R": DoblesElementos.Roca, "T": DoblesElementos.Terreno, "D": DoblesElementos.Npc})
	var dto := LevelManager.levelDTO
	var roca: Node = dto.rocksInstancesList[0]
	var terreno: Node = dto.terrainInstancesList[0]
	var npc: Node = dto.demonsInstancesList[0]
	roca.call("MoveToRight", 1)
	roca.call("MoveToLeft", 1)
	terreno.call("Dissolve")
	npc.call("GoToHeavenOrHell", -1)
	comprueba(roca.llamadas == [["MoveToRight", 1], ["MoveToLeft", 1]], "doble de roca: %s" % [roca.llamadas])
	comprueba(terreno.llamadas == [["Dissolve"]], "doble de terreno: %s" % [terreno.llamadas])
	comprueba(npc.llamadas == [["GoToHeavenOrHell", -1]], "doble de NPC: %s" % [npc.llamadas])
	comprueba(npc.hit == false, "doble de NPC: empieza sin golpear")
	comprueba(roca.has_node("Area2D") and npc.has_node("AnimatableBody2D"), "los dobles conservan el prefab")


# --- 2.1: cada tipo de elemento en las cuatro direcciones ---

func _casosPorDireccion() -> void:
	# Nada alrededor: solo el suelo
	await _caso("solo suelo", {C + DIRS.down: "P"}, {}, {"downNearWall": true})
	# Plataformas en los cuatro lados
	var celdas := {}
	for d in DIRS:
		celdas[C + DIRS[d]] = "P"
	await _caso("plataformas", celdas, {}, {"leftNearWall": true, "rightNearWall": true, "upNearWall": true,
			"downNearWall": true})
	# Escaleras: en el cuerpo y justo debajo de los pies
	await _caso("en escalera", {C: "L", C + DIRS.down: "P"}, {}, {"isOnLadder": true, "downNearWall": true})
	await _caso("sobre escalera", {C + DIRS.down: "L"}, {}, {"isOverLadder": true})
	await _caso("en escalera de dos celdas", {C: "L", C + DIRS.down: "L"}, {}, {"isOnLadder": true})

	for d in DIRS:
		var otra: Vector2i = C + DIRS[d]
		var suelo := {} if d == "down" else {C + DIRS.down: "P"}
		# Roca: la de los lados además se puede golpear
		var celdasRoca := suelo.duplicate()
		celdasRoca[otra] = "R"
		var esperado := {d + "NearRock": true}
		if d != "down":
			esperado["downNearWall"] = true
		await _caso("roca " + d, celdasRoca, {}, esperado, _objetoLateral(d, "Rock", "R"))
		# Terreno
		var celdasTerreno := suelo.duplicate()
		celdasTerreno[otra] = "T"
		esperado = {d + "NearTerrain": true}
		if d != "down":
			esperado["downNearWall"] = true
		await _caso("terreno " + d, celdasTerreno, {}, esperado, _objetoLateral(d, "Terrain", "T"))
		# NPC sin script (sin la propiedad hit): solo cuenta debajo, aunque a los lados se detecta
		var celdasNpc := suelo.duplicate()
		celdasNpc[otra] = "D"
		esperado = {"downNearDemon": true} if d == "down" else {"downNearWall": true}
		await _caso("demonio sin script " + d, celdasNpc, {"D": DoblesElementos.SinComportamiento}, esperado, _objetoLateral(d, "Demon", "D"))
		# NPC vivo (doble con hit false): cuenta en las cuatro direcciones
		esperado = {d + "NearDemon": true}
		if d != "down":
			esperado["downNearWall"] = true
		await _caso("NPC vivo " + d, celdasNpc, {"D": DoblesElementos.Npc}, esperado, _objetoLateral(d, "Demon", "D"))
		# NPC golpeado (hit true): solo cuenta debajo
		esperado = {"downNearDemon": true} if d == "down" else {"downNearWall": true}
		await _caso("NPC golpeado " + d, celdasNpc, {"D": DoblesElementos.Npc}, esperado, _objetoLateral(d, "Demon", "D"),
				true)
		# El otro personaje: cuenta en las cuatro direcciones. Lo que lo sostiene: suelo, o el jugador si está encima
		var celdasCp := suelo.duplicate()
		celdasCp[otra] = "CP"
		if d != "up":
			celdasCp[otra + DIRS.down] = "P"
		esperado = {d + "NearPlayer": true}
		if d != "down":
			esperado["downNearWall"] = true
		await _caso("otro personaje " + d, celdasCp, {}, esperado)

	await _colliderPropio()
	await _rocaALaAlturaDeLaCabeza()


## Objeto *ToHit esperado: solo a los lados (derecha o izquierda)
func _objetoLateral(d: String, tipo: String, codigo: String) -> Dictionary:
	if d == "right":
		return {"rigth" + tipo + "ToHit": codigo}
	if d == "left":
		return {"left" + tipo + "ToHit": codigo}
	return {}


## Carga el nivel con el jugador en C y las celdas dadas, llama a PhysicsCheck y compara todos los flags (false
## salvo los de esperado) y los objetos *ToHit (null salvo los de objetos, código -> instancia de ese tipo).
func _caso(nombre: String, celdas: Dictionary, dobles: Dictionary, esperado: Dictionary, objetos: Dictionary = {},
		npcGolpeado := false) -> void:
	var todas := celdas.duplicate()
	if not todas.has(C):
		todas[C] = "PL"
	await AyudaPruebas.cargaNivel(self, carpeta, 1, todas, dobles)
	if todas[C] != "PL":
		# Escalera en la celda del jugador: el CSV no puede tener las dos cosas y el jugador se coloca a mano
		pl.global_position = AyudaPruebas.celda(C.x, C.y)
	if npcGolpeado:
		for npc in LevelManager.levelDTO.demonsInstancesList:
			npc.hit = true
	pl.PhysicsCheck()
	_comparaFlags(pl, nombre, esperado)
	for o in OBJETOS:
		var obj: Node = pl.get(o)
		if objetos.has(o):
			comprueba(obj != null and obj == _instancia(objetos[o]), "%s: %s es el elemento (%s)" % [nombre, o, obj])
		else:
			comprueba(obj == null, "%s: %s debería ser null (%s)" % [nombre, o, obj])


func _comparaFlags(j: PlayerMovementCR, nombre: String, esperado: Dictionary, ignorar: Array = []) -> void:
	for f in FLAGS:
		if f in ignorar:
			continue
		var e: bool = esperado.get(f, false)
		comprueba(j.get(f) == e, "%s (%s): %s es %s, se esperaba %s" % [nombre, j.name, f, j.get(f), e])


## Primera instancia del nivel con ese código del CSV
func _instancia(codigo: String) -> Node:
	var dto := LevelManager.levelDTO
	match codigo:
		"R": return dto.rocksInstancesList[0]
		"T": return dto.terrainInstancesList[0]
		"D": return dto.demonsInstancesList[0]
	return null


## El collider propio no cuenta: el cuerpo en la física va un paso por detrás de la posición (como en Unity sin
## autoSyncTransforms). Subido 0,2 unidades a mano, el rayo de debajo empieza dentro de su propio collider.
func _colliderPropio() -> void:
	await AyudaPruebas.cargaNivel(self, carpeta, 1, {C: "PL", C + DIRS.down: "P"})
	var origen := pl.global_position
	pl.global_position = origen + Vector2(0, -0.2 * 16)
	# El rayo de debajo sí toca el cuerpo propio en la física (sigue en la posición anterior)
	var consulta := PhysicsRayQueryParameters2D.create(pl.global_position + Vector2(0, 0.1 * 16),
			pl.global_position + Vector2(0, 0.3 * 16), pl.playerLayer)
	consulta.hit_from_inside = true
	var hit := pl.get_world_2d().direct_space_state.intersect_ray(consulta)
	comprueba(not hit.is_empty() and hit["collider"] == pl.propioCollider, "collider propio: el rayo de debajo lo toca")
	pl.PhysicsCheck()
	comprueba(not pl.downNearPlayer and not pl.upNearPlayer and not pl.rightNearPlayer and not pl.leftNearPlayer,
			"collider propio: no cuenta como el otro personaje")
	pl.global_position = origen


## Una roca desplazada hacia arriba 1,5 unidades (cayendo, en elementos-de-nivel) solo la toca el rayo de la
## cabeza: bloquea el paso pero no se puede golpear
func _rocaALaAlturaDeLaCabeza() -> void:
	for d in ["right", "left"]:
		await AyudaPruebas.cargaNivel(self, carpeta, 1, {C: "PL", C + DIRS.down: "P", C + DIRS[d]: "R"})
		var roca: Node2D = LevelManager.levelDTO.rocksInstancesList[0]
		roca.global_position += Vector2(0, -1.5 * 16)
		await physics_frame
		pl.PhysicsCheck()
		comprueba(pl.get(d + "NearRock"), "roca a la altura de la cabeza (%s): bloquea" % d)
		comprueba(pl.get(("rigth" if d == "right" else "left") + "RockToHit") == null,
				"roca a la altura de la cabeza (%s): no se golpea" % d)


# --- 2.2: niveles 1 y 200 del CSV ---

func _nivelesDelCsv() -> void:
	for n in [1, 200]:
		LevelManager.nivel = n
		LevelManager.cargaYDibujaNivel()
		await physics_frame
		await physics_frame
		var csv := _celdasDelCsv(n)
		var jugadores := [pl]
		if LevelManager.levelHasCoPlayer():
			jugadores.append(cp)
		for j in jugadores:
			var inicio: Vector2i = csv["PL" if j == pl else "CP"]
			_comparaConCsv(j, csv, inicio, "nivel %d, %s en su celda %s" % [n, j.name, inicio])
			# A mano a cada celda vecina libre (sin plataforma, roca, terreno, NPC ni el otro personaje)
			var origen: Vector2 = j.global_position
			for d in DIRS:
				var vecina: Vector2i = inicio + DIRS[d]
				if not _libre(csv, vecina, j):
					continue
				j.global_position = AyudaPruebas.celda(vecina.x, vecina.y)
				_comparaConCsv(j, csv, vecina, "nivel %d, %s movido a %s" % [n, j.name, vecina])
				j.global_position = origen


## Compara lo que detecta PhysicsCheck en la celda con lo que dice el CSV de sus vecinas. Las celdas fuera de la
## zona de juego (columnas 1-13, filas 0-9) no se comparan: el CSV no dice nada de ellas.
func _comparaConCsv(j: PlayerMovementCR, csv: Dictionary, celda: Vector2i, nombre: String) -> void:
	j.PhysicsCheck()
	var esperado := {}
	var ignorar := []
	for d in DIRS:
		var v: Vector2i = celda + DIRS[d]
		if not _enZona(v):
			for f in FLAGS:
				if f.begins_with(d):
					ignorar.append(f)
			if d == "down":
				ignorar.append("isOverLadder")
			continue
		var codigo := _codigo(csv, v, j)
		esperado[d + "NearWall"] = codigo == "P"
		esperado[d + "NearRock"] = codigo == "R"
		esperado[d + "NearTerrain"] = codigo == "T"
		esperado[d + "NearPlayer"] = codigo == "PL" or codigo == "CP"
		# Un NPC vivo (con la propiedad hit a false) cuenta en las cuatro direcciones; sin script, solo debajo
		esperado[d + "NearDemon"] = codigo in ["D", "S", "G"] and (d == "down" or _npcVivo(codigo, v))
		if d == "right" or d == "left":
			var prefijo := "rigth" if d == "right" else "left"
			for par in [["Rock", ["R"]], ["Terrain", ["T"]], ["Demon", ["D", "S", "G"]]]:
				var obj: Node = j.get(prefijo + par[0] + "ToHit")
				var hay: bool = codigo in par[1]
				comprueba((obj != null) == hay and (obj == null or _celdaDe(obj) == v),
						"%s: %s%sToHit %s (celda %s: %s)" % [nombre, prefijo, par[0], obj, v, codigo])
	esperado["isOnLadder"] = _codigo(csv, celda, j) == "L"
	esperado["isOverLadder"] = not esperado["isOnLadder"] and _codigo(csv, celda + DIRS.down, j) == "L"
	_comparaFlags(j, nombre, esperado, ignorar)


## Código del CSV en la celda, visto por el personaje j: el propio personaje no ocupa su celda del CSV (lo hemos
## podido mover) y las decoraciones no son obstáculos
func _codigo(csv: Dictionary, celda: Vector2i, j: PlayerMovementCR) -> String:
	var c: String = csv["celdas"].get(celda, "")
	if (c == "PL" and j == pl) or (c == "CP" and j == cp):
		return ""
	return c if c in ["P", "L", "R", "T", "D", "S", "G", "PL", "CP"] else ""


## El elemento de la celda tiene script de NPC y no está golpeado
func _npcVivo(codigo: String, celda: Vector2i) -> bool:
	var n := AyudaPruebas.instanciaEn(codigo, celda.x, celda.y)
	return n != null and "hit" in n and not n.get("hit")


func _libre(csv: Dictionary, celda: Vector2i, j: PlayerMovementCR) -> bool:
	return _enZona(celda) and _codigo(csv, celda, j) in ["", "L"]


func _enZona(celda: Vector2i) -> bool:
	return celda.x >= 1 and celda.x <= 13 and celda.y >= 0 and celda.y <= 9


## Celda del CSV de un elemento instanciado (las instancias llevan 1 unidad de desplazamiento en Y)
func _celdaDe(n: Node2D) -> Vector2i:
	for col in range(1, 14):
		for fila in 10:
			if n.global_position.distance_to(LevelManager.celdaAMundo(col, fila, 1)) < 0.5:
				return Vector2i(col, fila)
	return Vector2i(-99, -99)


## Celdas del nivel n de NivelesPC.csv, leídas aparte de LevelManager: Vector2i(columna, fila) -> código, y las
## celdas de PL y CP
func _celdasDelCsv(n: int) -> Dictionary:
	var celdas := {}
	var r := {"celdas": celdas}
	var fila := 0
	for linea in FileAccess.get_file_as_string("res://assets/Resources/NivelesPC.csv").split("\n"):
		var datos := linea.split(",")
		if datos[0].strip_edges() != str(n):
			continue
		for col in range(1, mini(datos.size(), 14)):
			var c := datos[col].strip_edges()
			if c != "":
				celdas[Vector2i(col, fila)] = c
			if c == "PL" or c == "CP":
				r[c] = Vector2i(col, fila)
		fila += 1
	return r


# --- elementos-de-nivel 1.1: DeteccionRejilla da lo mismo que el personaje ---

## En el nivel 1, desde la celda inicial del jugador y sus vecinas libres, los rayos del personaje (Raycast,
## RaycastTodos + ImpactoMasCercano) y los del auxiliar dan los mismos colliders y distancias; HasTile y
## Mathf.Round también coinciden
func _auxiliarIgualQueElPersonaje() -> void:
	LevelManager.nivel = 1
	LevelManager.cargaYDibujaNivel()
	await physics_frame
	await physics_frame
	var det := DeteccionRejilla.new(pl, pl.propioCollider)
	var csv := _celdasDelCsv(1)
	var inicio: Vector2i = csv["PL"]
	var origen: Vector2 = pl.global_position
	var mascaras := [pl.rocksLayer, pl.terrainLayer, pl.demonsLayer, pl.playerLayer]
	var todas: int = pl.rocksLayer | pl.terrainLayer | pl.demonsLayer | pl.playerLayer
	var rayos := 0
	for d in [Vector2i.ZERO] + DIRS.values():
		var c: Vector2i = inicio + d
		if d != Vector2i.ZERO and not _libre(csv, c, pl):
			continue
		pl.global_position = AyudaPruebas.celda(c.x, c.y)
		await physics_frame
		await physics_frame
		pl.PhysicsCheck() # fija la posición que usan Raycast y RaycastTodos
		var pos: Vector2 = pl.posicionPhysicsCheck
		for off in [Vector2(0, 1.1), Vector2(1.1, 1), Vector2(-1.1, 1), Vector2(0, -0.1), Vector2(0.8, -0.1)]:
			for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var a1: Array = pl.RaycastTodos(off, dir, 2.2, todas)
				var a2: Array = det.raycastTodos(pos + off, dir, 2.2, todas)
				for m in mascaras:
					var i1: Dictionary = pl.ImpactoMasCercano(a1, m)
					var i2: Dictionary = det.impactoMasCercano(a2, m)
					comprueba(i1.get("collider") == i2.get("collider") and is_equal_approx(i1.get("distance", 0.0), i2.get("distance", 0.0)),
							"auxiliar: RaycastTodos desde %s %s %s capa %d" % [c, off, dir, m])
				var r1: Dictionary = pl.Raycast(off, dir, 2.2, todas)
				var r2: Dictionary = det.raycast(pos + off, dir, 2.2, todas)
				comprueba(r1.get("collider") == r2.get("collider") and is_equal_approx(r1.get("distance", 0.0), r2.get("distance", 0.0)),
						"auxiliar: Raycast desde %s %s %s" % [c, off, dir])
				rayos += 1
		for t in [pl.laddersTilemap, pl.platformTilemap]:
			for dt in [Vector2(0, 1), Vector2(2, 1), Vector2(-2, 1), Vector2(0, -1), Vector2(0, 3), Vector2(1, 0), Vector2(0, 0)]:
				comprueba(PlayerMovementCR.HasTile(t, pos + dt) == DeteccionRejilla.hasTile(t, pos + dt),
						"auxiliar: HasTile en %s" % [pos + dt])
	pl.global_position = origen
	comprueba(rayos > 40, "auxiliar: se han comparado rayos (%d)" % rayos)
	# Un rayo largo que cruza dos rocas y un terreno: todos los impactos y el más cercano de cada capa
	await AyudaPruebas.cargaNivel(self, carpeta, 9, {Vector2i(2, 8): "PL", Vector2i(4, 8): "R", Vector2i(5, 8): "R",
			Vector2i(6, 8): "T"})
	pl.PhysicsCheck()
	var desde: Vector2 = pl.posicionPhysicsCheck + Vector2(0, 1)
	var b1: Array = pl.RaycastTodos(Vector2(0, 1), Vector2.RIGHT, 12.0, todas)
	var b2: Array = det.raycastTodos(desde, Vector2.RIGHT, 12.0, todas)
	comprueba(b2.size() == 3 and b1.size() == 3, "auxiliar: el rayo largo toca dos rocas y un terreno (%d, %d)" % [b1.size(), b2.size()])
	for m in [pl.rocksLayer, pl.terrainLayer]:
		var i1: Dictionary = pl.ImpactoMasCercano(b1, m)
		var i2: Dictionary = det.impactoMasCercano(b2, m)
		comprueba(not i2.is_empty() and i1.get("collider") == i2.get("collider") and is_equal_approx(i1["distance"], i2["distance"]),
				"auxiliar: el más cercano de la capa %d en el rayo largo" % m)
	var roca: Dictionary = det.impactoMasCercano(b2, pl.rocksLayer)
	comprueba(not roca.is_empty() and is_equal_approx(roca["distance"], 3.0), "auxiliar: la roca más cercana está a 3 unidades")
	for v in [0.5, 1.5, 2.5, -0.5, -1.5, 3.49, 7.0, 7.51, -2.5]:
		comprueba(PlayerMovementCR._redondeaPar(v) == DeteccionRejilla.redondeaPar(v), "auxiliar: redondeo de %s" % v)
