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
		# NPC sin script (estado hasta elementos-de-nivel): solo cuenta debajo, aunque a los lados se detecta
		var celdasNpc := suelo.duplicate()
		celdasNpc[otra] = "D"
		esperado = {"downNearDemon": true} if d == "down" else {"downNearWall": true}
		await _caso("demonio sin script " + d, celdasNpc, {}, esperado, _objetoLateral(d, "Demon", "D"))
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
		# Sin script de NPC (hasta elementos-de-nivel) solo cuenta debajo
		esperado[d + "NearDemon"] = d == "down" and codigo in ["D", "S", "G"]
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
