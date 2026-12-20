## Gárgolas (elementos-de-nivel 4.3; spec level-elements, requisitos Subida de una gárgola, Gárgola intocable y Golpe
## a un demonio o una gárgola): sube al retirar lo que tiene encima, tras una espera de 0,5 s semitransparente; vuelve
## a opaca si aparece algo encima durante la espera; sube encadenando celdas a 30 u/s; no atiende golpes mientras
## espera o sube; quieta y opaca, el golpe la manda al infierno con su grito. Niveles de usuario, sin dobles.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_gargolas.gd
extends SceneTree

const NOMBRE := "gargolas"

var fallos := 0
var main: Node2D
var pl: PlayerMovementCR
var carpeta: String


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func cerca(a: float, b: float, msg: String, tol := 0.001) -> void:
	comprueba(absf(a - b) <= tol, "%s: %.4f, se esperaba %.4f" % [msg, a, b])


func _initialize() -> void:
	main = await AyudaPruebas.abreMain(self, NOMBRE)
	carpeta = "user://tests/" + NOMBRE
	pl = main.get_node("Player")

	await _quietaConAlgoEncima()
	await _subida()
	await _apoyoDuranteLaEspera()
	await _intocable()
	await _golpe()

	await AyudaPruebas.cierra(self, main)
	print("test_gargolas: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

## Nivel de usuario con suelo de plataformas en la fila 9 (columnas 1 a 13) y las celdas dadas encima
func carga(celdas: Dictionary) -> void:
	var todas := celdas.duplicate()
	for col in range(1, 14):
		if not todas.has(Vector2i(col, 9)):
			todas[Vector2i(col, 9)] = "P"
	if not todas.values().has("PL"):
		todas[Vector2i(13, 0)] = "PL" # el jugador, lejos y sin molestar
	await AyudaPruebas.cargaNivel(self, carpeta, 7, todas)


func gargola(col: int, fila: int) -> GargoyleBehaviour:
	return AyudaPruebas.instanciaEn("G", col, fila) as GargoyleBehaviour


func en(g: Node2D, col: int, fila: int) -> bool:
	return g.global_position.is_equal_approx(LevelManager.celdaAMundo(col, fila, 1))


func pos(g: Node2D) -> Vector2:
	return AyudaPruebas.posUnity(g)


func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


func cuenta(campo: String) -> int:
	return AyudaPruebas.sonidos().count(_clip(campo))


func opaca(g: GargoyleBehaviour) -> bool:
	return is_equal_approx(g.self_modulate.a, 1.0)


func reactiva(t: Node2D) -> void:
	t.visible = true
	t.process_mode = Node.PROCESS_MODE_INHERIT


# --- Casos ---

## Con una plataforma, escalera, roca, terreno, NPC o personaje encima no sube y sigue opaca
func _quietaConAlgoEncima() -> void:
	for codigo in ["P", "L", "R", "T", "D", "PL"]:
		var celdas := {Vector2i(5, 8): "G", Vector2i(5, 7): codigo}
		if codigo == "D":
			celdas[Vector2i(5, 6)] = "P" # el demonio se apoya en la gárgola: que no la empuje nada más
		await carga(celdas)
		var g := gargola(5, 8)
		await AyudaPruebas.fotogramas(self, 40)
		comprueba(en(g, 5, 8) and g.isStill and opaca(g), "%s encima: quieta y opaca (%s)" % [codigo, pos(g)])
	# Personaje encima desplazado 1,5 unidades: solo lo ven los rayos de las esquinas
	for lado in [1.5, -1.5]:
		await carga({Vector2i(5, 8): "G", Vector2i(5, 7): "PL", Vector2i(4, 8): "P", Vector2i(6, 8): "P"})
		pl.global_position += Vector2(lado * 16.0, 0)
		var g := gargola(5, 8)
		await AyudaPruebas.fotogramas(self, 40)
		comprueba(en(g, 5, 8), "personaje encima, desplazado %+.1f: no sube (%s)" % [lado, pos(g)])


## Al romper el terreno de encima: 0,5 s semitransparente y quieta, y después sube a 30 u/s encadenando celdas hasta
## la plataforma de la fila 4; al llegar vuelve a opaca
func _subida() -> void:
	await carga({Vector2i(5, 8): "G", Vector2i(5, 7): "T", Vector2i(5, 4): "P"})
	var g := gargola(5, 8)
	var t := AyudaPruebas.instanciaEn("T", 5, 7)
	await AyudaPruebas.fotogramas(self, 5)
	t.call("Dissolve")
	var y0 := pos(g).y
	var empieza := -1.0
	var anterior := y0
	var pasos: Array[float] = []
	var transparente := false
	var opacaAlSubir := true
	var primeraTransparente := true
	for i in 70:
		await process_frame
		var y := pos(g).y
		if empieza < 0:
			if g.isWaiting:
				transparente = transparente or is_equal_approx(g.self_modulate.a, 0.5)
				comprueba(is_equal_approx(g.self_modulate.a, 0.5) or i == 0 or i == 1, "semitransparente mientras espera (fotograma %d)" % i)
			if y > y0:
				empieza = GameManager.time - g.initialTime
		if y > anterior:
			pasos.append(y - anterior)
			# Como en el original, isWaiting no se borra hasta llegar a la primera celda: la sube semitransparente
			var primeraCelda := y < y0 + 2.0 - 1e-4
			if primeraCelda:
				primeraTransparente = primeraTransparente and is_equal_approx(g.self_modulate.a, 0.5)
			else:
				opacaAlSubir = opacaAlSubir and opaca(g)
		anterior = y
		if empieza >= 0 and g.isStill:
			break
	comprueba(transparente, "semitransparente durante la espera")
	comprueba(empieza >= 0.5 - 1e-4 and empieza <= 0.54, "espera 0,5 s antes de subir (%.3f)" % empieza)
	comprueba(pasos.size() > 0, "sube")
	if pasos.size() > 1:
		cerca(pasos[0], 0.6, "primer paso a 30 u/s")
		cerca(pasos.slice(0, pasos.size() - 1).min(), 0.6, "pasos de 0,6 sin parar en cada celda")
		cerca(pasos.slice(0, pasos.size() - 1).max(), 0.6, "pasos de 0,6 sin parar en cada celda (máximo)")
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(en(g, 5, 5) and g.isStill, "se para bajo la plataforma, en (5, 5) (%s)" % pos(g))
	comprueba(primeraTransparente, "sube la primera celda semitransparente")
	comprueba(opaca(g) and opacaAlSubir, "opaca desde la segunda celda y al llegar")


## Si aparece algo encima durante la espera, se queda quieta y vuelve a opaca
func _apoyoDuranteLaEspera() -> void:
	await carga({Vector2i(5, 8): "G", Vector2i(5, 7): "T"})
	var g := gargola(5, 8)
	var t := AyudaPruebas.instanciaEn("T", 5, 7)
	await AyudaPruebas.fotogramas(self, 5)
	t.call("Dissolve")
	await AyudaPruebas.fotogramas(self, 5)
	comprueba(g.isWaiting and not opaca(g), "esperando, semitransparente")
	reactiva(t)
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(not g.isWaiting and opaca(g), "con algo encima vuelve a opaca")
	await AyudaPruebas.fotogramas(self, 40)
	comprueba(en(g, 5, 8) and g.isStill, "y se queda quieta (%s)" % pos(g))


## Mientras espera o sube, los golpes no le hacen nada
func _intocable() -> void:
	await carga({Vector2i(5, 8): "G", Vector2i(5, 7): "T", Vector2i(5, 2): "P"})
	var g := gargola(5, 8)
	var t := AyudaPruebas.instanciaEn("T", 5, 7)
	await AyudaPruebas.fotogramas(self, 5)
	t.call("Dissolve")
	await AyudaPruebas.fotogramas(self, 5)
	AyudaPruebas.olvidaSonidos()
	comprueba(g.isWaiting, "esperando")
	g.GoToHeavenOrHell(1)
	comprueba(not g.hit and AyudaPruebas.sonidos().is_empty(), "esperando: no atiende el golpe")
	await AyudaPruebas.fotogramas(self, 23)
	comprueba(g.isFlying and g.isWaiting and pos(g).y > AyudaPruebas.posUnity(t).y - 2.0 + 0.1, "subiendo la primera celda, aún esperando")
	g.GoToHeavenOrHell(1)
	comprueba(not g.hit and AyudaPruebas.sonidos().is_empty(), "subiendo la primera celda: no atiende el golpe")
	await AyudaPruebas.fotogramas(self, 5)
	comprueba(g.isFlying and not g.isWaiting and opaca(g), "subiendo, ya opaca")
	g.GoToHeavenOrHell(1)
	comprueba(not g.hit and AyudaPruebas.sonidos().is_empty(), "subiendo opaca: no atiende el golpe")
	await AyudaPruebas.fotogramas(self, 30)
	comprueba(en(g, 5, 3) and g.isStill, "llega a (5, 3) (%s)" % pos(g))
	g.GoToHeavenOrHell(1)
	comprueba(g.hit, "quieta: atiende el golpe")


## Quieta y opaca, el personaje la golpea: impacto y grito de gárgola, salto a los 0,1 s, giro en el sentido del
## golpe (antihorario, golpe hacia la izquierda), salpicón y descuento a los 1,8 s
func _golpe() -> void:
	await carga({Vector2i(6, 8): "PL", Vector2i(5, 8): "G", Vector2i(5, 7): "P", Vector2i(10, 8): "D"})
	var g := gargola(5, 8)
	await AyudaPruebas.fotogramas(self, 30)
	comprueba(LevelManager.demonsAlive == 2, "dos enemigos vivos (%d)" % LevelManager.demonsAlive)
	AyudaPruebas.olvidaSonidos()
	Input.action_press("LeftArrow")
	await process_frame
	Input.action_release("LeftArrow")
	var t0 := GameManager.time
	comprueba(g.hit, "golpeada")
	comprueba(cuenta("deathImpactDemonClip") == 1 and cuenta("screamGargoyleClip") == 1, "suenan el impacto y el grito de gárgola (%s)" % [AyudaPruebas.sonidos()])
	comprueba(cuenta("screamDemonClip") == 0, "sin el grito del demonio")
	var salto := -1.0
	var y0 := pos(g).y
	for i in 20:
		await process_frame
		if pos(g).y > y0 + 1e-4:
			salto = GameManager.time - t0
			break
	comprueba(salto >= 0.1 - 1e-4 and salto <= 0.14, "salta a los 0,1 s (%.3f)" % salto)
	comprueba(g.animator.current_animation == "GargoyleHitted", "animación de golpe (%s)" % g.animator.current_animation)
	await AyudaPruebas.fotogramas(self, 20)
	comprueba(g.rotation < -0.1, "gira en sentido antihorario, el del golpe (%.3f)" % g.rotation)
	var desactivada := -1.0
	for i in 120:
		await process_frame
		if not g.visible:
			desactivada = GameManager.time - t0
			break
	comprueba(cuenta("splashDemonClip") == 1, "el chapoteo suena una vez (%d)" % cuenta("splashDemonClip"))
	comprueba(desactivada >= 1.8 - 1e-4 and desactivada <= 1.84, "se desactiva a los 1,8 s (%.3f)" % desactivada)
	comprueba(LevelManager.demonsAlive == 1, "queda un enemigo (%d)" % LevelManager.demonsAlive)
