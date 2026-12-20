## Movimiento del personaje (movimiento-jugador 3.1, 3.2 y 4.1; spec player-movement): pasos de una celda,
## obstáculos, giro con pausa, escaleras, gravedad, control, recolocación y golpes de guadaña, con entrada simulada.
## Necesita --fixed-fps 50 (0,02 s por fotograma):
## godot --headless --path . --fixed-fps 50 --script res://tests/test_movimiento_jugador.gd
extends SceneTree

const NOMBRE := "movimiento_jugador"
const DT := 0.02

var fallos := 0
var main: Node2D
var pl: PlayerMovementCR
var cp: PlayerMovementCR
var carpeta: String


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


## El tiempo t está en [minimo, maximo] (en segundos)
func entre(t: float, minimo: float, maximo: float, msg: String) -> void:
	comprueba(t >= minimo - 0.001 and t <= maximo + 0.001, "%s: %.3f s, se esperaba entre %.2f y %.2f" % [msg, t, minimo, maximo])


func _initialize() -> void:
	main = await AyudaPruebas.abreMain(self, NOMBRE)
	carpeta = "user://tests/" + NOMBRE
	pl = main.get_node("Player")
	cp = main.get_node("CoPlayer")

	await _paso()
	await _flechaMantenida()
	await _obstaculos()
	await _sinFlechasCayendo()
	await _giro()
	await _escaleras()
	await _caida()
	await _apoyoSobreElOtro()
	await _soloConControl()
	await _recolocarAMitadDePaso()
	await _recorridoNivel1()
	await _golpes()

	await AyudaPruebas.cierra(self, main)
	print("test_movimiento_jugador: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

## Suelo en la fila 9 de las columnas 1-13, más las celdas dadas
func nivel(celdas: Dictionary) -> Dictionary:
	var r := {}
	for col in range(1, 14):
		r[Vector2i(col, 9)] = "P"
	r.merge(celdas, true)
	return r


func carga(celdas: Dictionary, dobles: Dictionary = {}) -> void:
	_sueltaTodo()
	await AyudaPruebas.cargaNivel(self, carpeta, 1, nivel(celdas), dobles)
	GameManager.setPlayerControlIDToMainPlayer()
	await process_frame


func _sueltaTodo() -> void:
	for a in ["RightArrow", "LeftArrow", "UpArrow", "DownArrow"]:
		Input.action_release(a)


## True si el personaje está exactamente en la celda (columna, fila) del CSV
func en(j: PlayerMovementCR, col: int, fila: int) -> bool:
	return j.global_position.distance_to(AyudaPruebas.celda(col, fila)) < 0.001


func frames(n: int) -> void:
	for i in n:
		await process_frame


## Espera hasta que se cumpla la condición; devuelve el tiempo de juego que ha pasado
func hasta(cond: Callable, maxFrames: int = 200) -> float:
	var t0 := GameManager.time
	var n := 0
	while not cond.call() and n < maxFrames:
		await process_frame
		n += 1
	return GameManager.time - t0


## Pulsa la flecha (desde este fotograma) y la suelta al llegar el personaje a la celda; devuelve el tiempo
func pasoHasta(j: PlayerMovementCR, accion: String, col: int, fila: int) -> float:
	Input.action_press(accion)
	var t := await hasta(func(): return en(j, col, fila) and j.isStill)
	Input.action_release(accion)
	return t


# --- 3.1 ---

## Paso de una celda en 0,2 s, alineado con la rejilla, con una pulsación de un fotograma
func _paso() -> void:
	await carga({Vector2i(3, 8): "PL"})
	var inicio := pl.global_position
	Input.action_press("RightArrow")
	await process_frame
	Input.action_release("RightArrow")
	comprueba(pl.global_position.x > inicio.x and not pl.isStill, "paso: empieza en el fotograma de la pulsación")
	var t := await hasta(func(): return pl.isStill) + DT
	entre(t, 0.18, 0.22, "paso: dura 0,2 s")
	comprueba(en(pl, 4, 8), "paso: acaba alineado en la celda siguiente (%s)" % pl.global_position)
	await frames(10)
	comprueba(en(pl, 4, 8), "paso: una pulsación mueve una sola celda")


## Flecha mantenida con tres celdas libres: avanza sin detenerse entre ellas
func _flechaMantenida() -> void:
	await carga({Vector2i(3, 8): "PL"})
	Input.action_press("RightArrow")
	var quietoSeguido := 0
	var maxQuietoSeguido := 0
	var t0 := GameManager.time
	while not en(pl, 6, 8) and GameManager.time - t0 < 2.0:
		await process_frame
		quietoSeguido = quietoSeguido + 1 if pl.isStill else 0
		maxQuietoSeguido = maxi(maxQuietoSeguido, quietoSeguido)
	Input.action_release("RightArrow")
	entre(GameManager.time - t0, 0.54, 0.66, "flecha mantenida: tres celdas en 0,6 s")
	comprueba(maxQuietoSeguido <= 1, "flecha mantenida: no se queda quieto entre celdas (%d fotogramas)" % maxQuietoSeguido)


## Plataforma, roca, NPC sin golpear y el otro personaje impiden el paso; el terreno y un NPC golpeado no
func _obstaculos() -> void:
	for caso in [["plataforma", {Vector2i(4, 8): "P"}, {}], ["roca", {Vector2i(4, 8): "R"}, {"R": DoblesElementos.Roca}],
			["otro personaje", {Vector2i(4, 8): "CP"}, {}]]:
		await carga(caso[1].merged({Vector2i(3, 8): "PL"}), caso[2])
		Input.action_press("RightArrow")
		await frames(15)
		Input.action_release("RightArrow")
		comprueba(en(pl, 3, 8), "obstáculo %s: no avanza (%s)" % [caso[0], pl.global_position])
	# NPC sin golpear: no da el paso normal (no se mueve en el fotograma de la pulsación) sino el golpe
	await carga({Vector2i(3, 8): "PL", Vector2i(4, 8): "D"}, {"D": DoblesElementos.Npc})
	var npc: Node = LevelManager.levelDTO.demonsInstancesList[0]
	var x0 := pl.global_position.x
	Input.action_press("RightArrow")
	await process_frame
	Input.action_release("RightArrow")
	comprueba(pl.global_position.x == x0, "NPC sin golpear: bloquea el paso normal")
	comprueba(npc.llamadas.size() == 1, "NPC sin golpear: en su lugar recibe el golpe (%s)" % [npc.llamadas])
	# NPC golpeado: no bloquea ni se golpea
	await carga({Vector2i(3, 8): "PL", Vector2i(4, 8): "D"}, {"D": DoblesElementos.Npc})
	npc = LevelManager.levelDTO.demonsInstancesList[0]
	npc.hit = true
	var t := await pasoHasta(pl, "RightArrow", 4, 8)
	entre(t, 0.16, 0.22, "NPC golpeado: no bloquea")
	comprueba(npc.llamadas.is_empty(), "NPC golpeado: no se vuelve a golpear")
	# Terreno: no bloquea
	await carga({Vector2i(3, 8): "PL", Vector2i(4, 8): "T"}, {"T": DoblesElementos.Terreno})
	t = await pasoHasta(pl, "RightArrow", 4, 8)
	entre(t, 0.16, 0.22, "terreno: avanza a su celda")


## Mientras cae no atiende las flechas
func _sinFlechasCayendo() -> void:
	await carga({Vector2i(5, 8): "PL"})
	pl.global_position = AyudaPruebas.celda(5, 4) # cuatro celdas de caída
	var x0 := pl.global_position.x
	Input.action_press("RightArrow")
	var movidoCayendo := false
	var n := 0
	while not en(pl, 5, 8) and n < 100:
		await process_frame
		n += 1
		if pl.global_position.x != x0:
			movidoCayendo = true
	comprueba(not movidoCayendo, "cayendo: no se mueve en horizontal")
	comprueba(en(pl, 5, 8), "cayendo: aterriza en su columna")
	# Ya en el suelo, la flecha mantenida sí lo mueve
	var t := await hasta(func(): return en(pl, 6, 8) and pl.isStill)
	Input.action_release("RightArrow")
	comprueba(en(pl, 6, 8), "tras aterrizar: avanza con la flecha (%.2f s)" % t)


## Giro: con movimiento horizontal en el último medio segundo espera 0,2 s; desde parado, ninguna espera
func _giro() -> void:
	await carga({Vector2i(5, 8): "PL"})
	comprueba(pl.direction == 1 and pl.scale.x > 0, "giro: empieza mirando a la derecha")
	await pasoHasta(pl, "RightArrow", 6, 8)
	var x0 := pl.global_position.x
	Input.action_press("LeftArrow")
	await process_frame
	comprueba(pl.direction == -1 and pl.scale.x < 0, "giro: mira a la izquierda en el mismo fotograma")
	var t := await hasta(func(): return pl.global_position.x < x0) + DT
	entre(t, 0.2, 0.26, "giro tras caminar: espera 0,2 s")
	await hasta(func(): return en(pl, 5, 8) and pl.isStill)
	Input.action_release("LeftArrow")
	# Desde parado más de medio segundo
	await frames(30)
	x0 = pl.global_position.x
	Input.action_press("RightArrow")
	await process_frame
	comprueba(pl.direction == 1, "giro desde parado: mira a la derecha")
	comprueba(pl.global_position.x > x0, "giro desde parado: avanza en ese momento")
	await hasta(func(): return en(pl, 6, 8) and pl.isStill)
	Input.action_release("RightArrow")


## Escaleras: subir solo en escalera y con la celda de arriba libre, no caer sobre ella, bajar hasta la inferior
func _escaleras() -> void:
	var escalera := {Vector2i(5, 8): "L", Vector2i(5, 7): "L", Vector2i(5, 6): "L", Vector2i(3, 8): "PL"}
	await carga(escalera)
	# Fuera de la escalera la flecha arriba no hace nada
	Input.action_press("UpArrow")
	await frames(15)
	Input.action_release("UpArrow")
	comprueba(en(pl, 3, 8), "arriba fuera de escalera: no se mueve")
	# Sube por la escalera hasta la celda de encima del extremo superior
	pl.global_position = AyudaPruebas.celda(5, 8)
	await process_frame
	var t := await pasoHasta(pl, "UpArrow", 5, 5)
	entre(t, 0.54, 0.7, "sube tres celdas")
	Input.action_press("UpArrow")
	await frames(15)
	Input.action_release("UpArrow")
	comprueba(en(pl, 5, 5), "encima de la escalera: no sube más")
	# De pie sobre la escalera: no cae
	await frames(30)
	comprueba(en(pl, 5, 5) and not pl.isFalling, "de pie sobre la escalera: no cae")
	# Baja por ella hasta el suelo
	t = await pasoHasta(pl, "DownArrow", 5, 8)
	entre(t, 0.54, 0.7, "baja tres celdas")
	Input.action_press("DownArrow")
	await frames(10)
	Input.action_release("DownArrow")
	comprueba(en(pl, 5, 8), "abajo sobre el suelo: no baja")
	# Con la celda de arriba ocupada no sube
	for codigo in ["P", "R", "T", "CP"]:
		await carga({Vector2i(5, 8): "L", Vector2i(5, 7): codigo, Vector2i(3, 8): "PL"})
		pl.global_position = AyudaPruebas.celda(5, 8)
		await process_frame
		Input.action_press("UpArrow")
		await frames(15)
		Input.action_release("UpArrow")
		comprueba(en(pl, 5, 8), "escalera con %s encima: no sube" % codigo)


## Caída: 0,1 s de espera antes de la primera celda, las siguientes sin espera; sin caída si aparece apoyo
func _caida() -> void:
	await carga({Vector2i(9, 8): "PL"})
	pl.global_position = AyudaPruebas.celda(5, 5) # tres celdas vacías debajo
	var y0 := pl.global_position.y
	var t := await hasta(func(): return pl.global_position.y != y0) + DT
	# 0,1 s más un fotograma de margen: GameManager.time suma deltas de 0,02 y la espera puede durar uno más
	entre(t, 0.1, 0.16, "caída: espera 0,1 s antes de empezar")
	var llegadas := []
	for fila in [6, 7, 8]:
		llegadas.append(await hasta(func(): return en(pl, 5, fila)))
	entre(llegadas[1], 0.16, 0.22, "caída: segunda celda sin espera")
	entre(llegadas[2], 0.16, 0.22, "caída: tercera celda sin espera")
	await frames(10)
	comprueba(en(pl, 5, 8) and pl.isStill and not pl.isFalling, "caída: se apoya en el suelo")
	# Aparece apoyo durante la espera: no cae
	pl.global_position = AyudaPruebas.celda(5, 5)
	await frames(2)
	comprueba(pl.isFalling, "apoyo durante la espera: estaba esperando para caer")
	RuleTile.SetTile(LevelManager.platformTilemap, LevelManager._celda(Vector2i(5, 10 - 6)), LevelManager.instance.platformTile)
	await frames(15)
	comprueba(en(pl, 5, 5) and not pl.isFalling, "apoyo durante la espera: no cae")


## Un personaje justo encima del otro se apoya en él
func _apoyoSobreElOtro() -> void:
	await carga({Vector2i(5, 8): "CP", Vector2i(5, 7): "PL"})
	await frames(30)
	comprueba(en(pl, 5, 7) and not pl.isFalling, "apoyo sobre el otro personaje: no cae")
	comprueba(en(cp, 5, 8), "el de abajo sigue en su sitio")


## Solo responde el personaje con el control
func _soloConControl() -> void:
	await carga({Vector2i(3, 8): "PL", Vector2i(9, 8): "CP"})
	await pasoHasta(pl, "RightArrow", 4, 8)
	comprueba(en(cp, 9, 8), "con el control en el jugador, el co-jugador no se mueve")
	GameManager.playerControlID = GameInputManager.PlayerControlID.CoPlayer
	var t := await pasoHasta(cp, "RightArrow", 10, 8)
	entre(t, 0.16, 0.22, "con el control en el co-jugador, se mueve el co-jugador")
	comprueba(en(pl, 4, 8), "con el control en el co-jugador, el jugador no se mueve")
	GameManager.setPlayerControlIDToNoControl()
	Input.action_press("RightArrow")
	await frames(15)
	Input.action_release("RightArrow")
	comprueba(en(pl, 4, 8) and en(cp, 10, 8), "sin control nadie se mueve")
	GameManager.setPlayerControlIDToMainPlayer()


## Recargar el nivel a mitad de un paso: aparece quieto en su celda inicial, sin terminar el paso anterior
func _recolocarAMitadDePaso() -> void:
	await carga({Vector2i(3, 8): "PL"})
	Input.action_press("RightArrow")
	await frames(4)
	Input.action_release("RightArrow")
	comprueba(not pl.isStill, "a mitad del paso")
	LevelManager.cargaYDibujaNivelFromEditor(1)
	comprueba(en(pl, 3, 8) and pl.isStill and not pl.isMovingToRight, "recargado: quieto en su celda inicial")
	await frames(15)
	comprueba(en(pl, 3, 8), "recargado: no termina el paso anterior (%s)" % pl.global_position)


# --- 3.2: recorrido del nivel 1 ---

## Nivel 1 del CSV: el jugador empieza en (4, 5), en un pasillo de dos celdas de alto entre las columnas 3 y 11,
## con demonios en (6, 5) y (11, 5) y una roca en (8, 5). La prueba es del personaje: la roca y los demonios llevan
## dobles que no se mueven ni reaccionan (la roca apunta los golpes; los demonios, con el doble sin propiedad hit, no
## cuentan como vivos y no frenan), así el recorrido no depende de elementos-de-nivel. Secuencia y tiempos derivados
## de las reglas del original: tras más de medio
## segundo quieto, izquierda hasta la pared (giro sin pausa); 0,2 s después, derecha (giro con pausa de 0,2 s)
## cruzando el demonio, y golpe a la roca, que deja al jugador quieto 0,25 s entre golpes.
func _recorridoNivel1() -> void:
	_sueltaTodo()
	LevelManager.nivel = 1
	LevelManager.cargaYDibujaNivel()
	AyudaPruebas.ponDobles({"R": DoblesElementos.Roca, "D": DoblesElementos.SinComportamiento})
	await physics_frame
	await physics_frame
	await process_frame
	comprueba(en(pl, 4, 5), "nivel 1: empieza en (4, 5)")
	await frames(30) # más de medio segundo quieto: el primer giro no espera
	# Izquierda: (3, 5) y la pared en (2, 5) lo para
	Input.action_press("LeftArrow")
	var t := await hasta(func(): return en(pl, 3, 5) and pl.isStill)
	entre(t, 0.16, 0.22, "nivel 1: a (3, 5)")
	await frames(10)
	Input.action_release("LeftArrow")
	comprueba(en(pl, 3, 5), "nivel 1: la pared de (2, 5) lo para")
	# Derecha: se movió en horizontal hace menos de medio segundo, así que gira con pausa de 0,2 s
	Input.action_press("RightArrow")
	t = await hasta(func(): return en(pl, 4, 5) and pl.isStill)
	entre(t, 0.38, 0.46, "nivel 1: giro con pausa y paso a (4, 5)")
	# Sigue cruzando el demonio de (6, 5), que sin comportamiento no frena
	for c in [[5, 5], [6, 5], [7, 5]]:
		t = await hasta(func(): return en(pl, c[0], c[1]) and pl.isStill)
		entre(t, 0.16, 0.22, "nivel 1: a (%d, %d)" % [c[0], c[1]])
	# La roca de (8, 5) lo bloquea: golpe cada 0,25 s (más el fotograma en que vuelve a estar quieto)
	AyudaPruebas.olvidaSonidos()
	await frames(40)
	Input.action_release("RightArrow")
	comprueba(en(pl, 7, 5), "nivel 1: la roca de (8, 5) lo para")
	var golpes := AyudaPruebas.sonidos().count(_clip("scytheVSrockClip"))
	comprueba(golpes == 3, "nivel 1: tres golpes a la roca en 0,8 s (%d)" % golpes)


func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


# --- 4.1: golpes de guadaña ---

func _golpes() -> void:
	# Roca a cada lado: MoveToRight(1) / MoveToLeft(1), golpe de guadaña contra roca y 0,25 s quieto
	for lado in [["RightArrow", 4, "MoveToRight"], ["LeftArrow", 2, "MoveToLeft"]]:
		await carga({Vector2i(3, 8): "PL", Vector2i(lado[1], 8): "R"}, {"R": DoblesElementos.Roca})
		var roca: Node = LevelManager.levelDTO.rocksInstancesList[0]
		AyudaPruebas.olvidaSonidos()
		Input.action_press(lado[0])
		await process_frame
		comprueba(roca.llamadas == [[lado[2], 1]], "golpe a roca: %s(1) (%s)" % [lado[2], roca.llamadas])
		comprueba(AyudaPruebas.sonidos().has(_clip("scytheVSrockClip")), "golpe a roca: suena la guadaña contra la roca")
		comprueba(pl.isWaitingAfterHitRock, "golpe a roca: queda esperando")
		var t := await hasta(func(): return roca.llamadas.size() == 2) + DT
		Input.action_release(lado[0])
		entre(t, 0.26, 0.3, "golpe a roca: 0,25 s quieto antes del siguiente golpe")
		comprueba(en(pl, 3, 8), "golpe a roca: no se mueve")
		await process_frame
		comprueba(pl.estadoAnimator == "Attack", "golpe a roca: animación de ataque (%s)" % pl.estadoAnimator)
	# Terreno: Dissolve y avanza a su celda
	await carga({Vector2i(3, 8): "PL", Vector2i(4, 8): "T"}, {"T": DoblesElementos.Terreno})
	var terreno: Node = LevelManager.levelDTO.terrainInstancesList[0]
	Input.action_press("RightArrow")
	await process_frame
	Input.action_release("RightArrow")
	comprueba(terreno.llamadas == [["Dissolve"]], "golpe a terreno: Dissolve (%s)" % [terreno.llamadas])
	await hasta(func(): return pl.isStill)
	comprueba(en(pl, 4, 8), "golpe a terreno: avanza a su celda")
	# NPC: GoToHeavenOrHell con la dirección en que mira, y avanza a su celda
	for lado in [["RightArrow", 4, 1], ["LeftArrow", 2, -1]]:
		await carga({Vector2i(3, 8): "PL", Vector2i(lado[1], 8): "D"}, {"D": DoblesElementos.Npc})
		var npc: Node = LevelManager.levelDTO.demonsInstancesList[0]
		await frames(30) # quieto más de medio segundo: el giro a la izquierda no espera
		Input.action_press(lado[0])
		await process_frame
		Input.action_release(lado[0])
		comprueba(npc.llamadas == [["GoToHeavenOrHell", lado[2]]], "golpe a NPC: GoToHeavenOrHell(%d) (%s)" % [lado[2], npc.llamadas])
		await hasta(func(): return pl.isStill)
		comprueba(en(pl, lado[1], 8), "golpe a NPC: avanza a su celda")
	# Cayendo junto a una roca no hay golpe
	await carga({Vector2i(9, 8): "PL", Vector2i(6, 7): "R", Vector2i(6, 8): "P"}, {"R": DoblesElementos.Roca})
	var r: Node = LevelManager.levelDTO.rocksInstancesList[0]
	pl.global_position = AyudaPruebas.celda(5, 5)
	Input.action_press("RightArrow")
	await hasta(func(): return en(pl, 5, 8))
	comprueba(r.llamadas.is_empty(), "cayendo junto a una roca: no hay golpe (%s)" % [r.llamadas])
	Input.action_release("RightArrow")
