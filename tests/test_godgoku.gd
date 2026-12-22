## GodGoku (modo-arcade-y-finales 4.2; spec level-gameplay, requisitos Lanzar el GodGoku, Cruce del GodGoku y
## Golpe del GodGoku): cómo se lanza (G, combo, truenos, espera), el cruce con la luz y la estela, y a quién golpea.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_godgoku.gd
## Con --fixed-fps 50 cada fotograma dura 0,02 s: GodGoku avanza 0,32 unidades por fotograma.
extends SceneTree

const NOMBRE := "godgoku"

var fallos := 0
var main: Node2D
var lm: LevelManager
var carpeta: String


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func _initialize() -> void:
	carpeta = "user://tests/" + NOMBRE
	main = await AyudaPruebas.abreMain(self, NOMBRE, true)
	lm = LevelManager.instance
	AyudaPruebas.espiaFuentes(["godGokuSource"])
	# La primera acción de salir o GodGoku espera 4,5 s desde initialtime = 0, como en el original
	await AyudaPruebas.fotogramas(self, 240) # el telón se abre y pasan 4,5 s de juego
	await _lanzarEnArcade()
	await _cruce()
	await _golpe()
	await _sentidoDelGolpe()
	await _gargolaQueLoRechaza()
	await _cambioDeNivel()
	await AyudaPruebas.cierra(self, main)

	main = await AyudaPruebas.abreMain(self, NOMBRE)
	lm = LevelManager.instance
	AyudaPruebas.espiaFuentes(["godGokuSource"])
	await AyudaPruebas.fotogramas(self, 160)
	await _lanzarEnHistoria()
	await AyudaPruebas.cierra(self, main)
	print("test_godgoku: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


func cuenta(campo: String) -> int:
	return AyudaPruebas.sonidos().count(_clip(campo))


func lanzamientos() -> int:
	return cuenta("godGokuClip")


func xGodGoku() -> float:
	return LevelManager._aUnity(lm.godGoku.global_position).x


func xCamara() -> float:
	return LevelManager._aUnity(lm.MainCamera.global_position).x


func estela() -> EstelaUnity:
	return lm.godGoku.get_node("Trail/TrailRenderer") as EstelaUnity


func pulsa(accion: String) -> void:
	Input.action_press(accion)
	await AyudaPruebas.fotogramas(self, 2)
	Input.action_release(accion)
	await AyudaPruebas.fotogramas(self, 2)


func conControl() -> void:
	GameManager.playerControlID = GameInputManager.PlayerControlID.MainPlayer
	GameManager.currentGameState = GameManager.GameState.InGame


## Espera a que GodGoku termine el cruce y vuelva a la derecha (unos 4,8 s)
func esperaFinDelCruce() -> void:
	await AyudaPruebas.fotogramas(self, 250)


## Nivel de usuario con suelo, el jugador a la izquierda y los NPC indicados
func nivel(n: int, npcs: Dictionary) -> void:
	var celdas := {Vector2i(1, 8): "PL"}
	for col in range(1, 14):
		celdas[Vector2i(col, 9)] = "P"
	for k in npcs:
		celdas[k] = npcs[k]
	await AyudaPruebas.cargaNivel(self, carpeta, n, celdas)
	conControl()


# --- Casos ---

## Arcade sin depuración: G gasta un trueno; un segundo G al poco no hace nada; sin truenos no se lanza, salvo
## en depuración
func _lanzarEnArcade() -> void:
	await nivel(1, {}) # sin NPC: el GodGoku no completa el nivel ni quita el control
	comprueba(GameManager.arcadeModeThundersAvailable == 3 and not GameManager.debugMode, "arcade con 3 truenos, sin depuración")
	AyudaPruebas.olvidaSonidos()
	await pulsa("G")
	comprueba(lanzamientos() == 1 and cuenta("menuClip") == 1, "G lanza el GodGoku con el sonido de menú (%s)" % [AyudaPruebas.sonidos()])
	comprueba(GameManager.arcadeModeThundersAvailable == 2 and LevelManager.numberOfThundersText.text == "x2",
			"gasta un trueno: x2 (%s)" % LevelManager.numberOfThundersText.text)
	await AyudaPruebas.fotogramas(self, 46) # 1 s después
	await pulsa("G")
	comprueba(lanzamientos() == 1 and GameManager.arcadeModeThundersAvailable == 2, "G a 1 s no hace nada")
	await AyudaPruebas.fotogramas(self, 170) # 4,4 s desde el primero
	await pulsa("G")
	comprueba(lanzamientos() == 1, "G a 4,4 s tampoco")
	await AyudaPruebas.fotogramas(self, 6) # 4,6 s
	await pulsa("G")
	comprueba(lanzamientos() == 2 and GameManager.arcadeModeThundersAvailable == 1, "G pasados 4,5 s sí (%d)" % lanzamientos())
	await esperaFinDelCruce()
	# Sin truenos
	await nivel(1, {})
	GameManager.arcadeModeThundersAvailable = 0
	LevelManager.numberOfThundersSetNumber(0)
	AyudaPruebas.olvidaSonidos()
	await pulsa("G")
	comprueba(lanzamientos() == 0 and cuenta("menuClip") == 0, "sin truenos no se lanza")
	GameManager.debugMode = true
	await pulsa("G")
	comprueba(lanzamientos() == 1 and GameManager.arcadeModeThundersAvailable == 0, "sin truenos, en depuración sí, sin gastar")
	GameManager.debugMode = false
	# Solo en partida
	await esperaFinDelCruce()
	GameManager.arcadeModeThundersAvailable = 3
	GameManager.currentGameState = GameManager.GameState.InLevelSelector
	AyudaPruebas.olvidaSonidos()
	await pulsa("G")
	comprueba(lanzamientos() == 0, "en el selector no se lanza")
	GameManager.currentGameState = GameManager.GameState.InGame
	await AyudaPruebas.fotogramas(self, 5)


## Cruce: de cámara + 30 a cámara − 30 a 16 u/s, a la altura de la cámara, con estela y la luz al azar entre 0 y
## 1,5; al final la luz vuelve a blanco y, 1 s después, GodGoku vuelve a la derecha sin estela
func _cruce() -> void:
	await nivel(2, {})
	var camX := xCamara()
	var camY := LevelManager._aUnity(lm.MainCamera.global_position).y
	var luz := lm.globalLight
	LevelManager.GodGoku()
	comprueba(is_equal_approx(xGodGoku(), camX + 30), "empieza en cámara + 30 (%.2f)" % (xGodGoku() - camX))
	comprueba(is_equal_approx(LevelManager._aUnity(lm.godGoku.global_position).y, camY), "a la altura de la cámara")
	comprueba(estela().enabled and estela().visible, "estela activa")
	var anterior := xGodGoku()
	var fotogramas := 0
	var pasos := []
	var luces := []
	while xGodGoku() > camX - 30 + 0.33 and fotogramas < 300:
		await process_frame
		fotogramas += 1
		pasos.append(anterior - xGodGoku())
		anterior = xGodGoku()
		luces.append(luz.color.r)
	comprueba(fotogramas >= 185 and fotogramas <= 189, "cruza en unos 3,75 s (%d fotogramas)" % fotogramas)
	comprueba(pasos.slice(1, 100).all(func(p): return absf(p - 0.32) < 0.001), "avanza 0,32 por fotograma")
	comprueba(luces.all(func(v): return v >= 0.0 and v <= 1.5), "luz entre 0 y 1,5")
	comprueba(luces.any(func(v): return v > 1.0) and luces.any(func(v): return v < 0.5), "la luz parpadea (por encima de 1 y por debajo de 0,5)")
	comprueba(luces.all(func(v): return luz.color.r == luz.color.g), "luz gris")
	comprueba(estela().numeroDeVertices() > 10 and estela().numeroDeVertices() < 70, "la estela dura 1 s (%d vértices)" % estela().numeroDeVertices())
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(luz.color == Color.WHITE, "al terminar, la luz vuelve a 1 (%s)" % luz.color)
	comprueba(xGodGoku() < camX - 29.6, "se queda a la izquierda")
	var f := 0
	while xGodGoku() < camX and f < 80:
		await process_frame
		f += 1
	comprueba(f >= 47 and f <= 52, "vuelve a la derecha 1 s después (%d fotogramas)" % f)
	comprueba(is_equal_approx(xGodGoku(), camX + 30) and not estela().enabled and not estela().visible
			and estela().get_point_count() == 0, "a la derecha y sin estela")
	await AyudaPruebas.fotogramas(self, 5)


## Golpe: cada NPC cae hacia la izquierda cuando GodGoku pasa a 4 unidades o menos a su derecha; en arcade, los
## demonios suman y completan el nivel
func _golpe() -> void:
	await nivel(3, {Vector2i(4, 8): "D", Vector2i(8, 8): "S", Vector2i(11, 8): "D"})
	await AyudaPruebas.fotogramas(self, 5)
	var npcs: Array = []
	for lista in [LevelManager.levelDTO.demonsInstancesList, LevelManager.levelDTO.saintsInstancesList]:
		npcs.append_array(lista)
	comprueba(npcs.size() == 3, "tres NPC")
	var golpeadoEn := {}
	var demonios0 := GameManager.arcadeModeDaemonsCounter
	LevelManager.GodGoku()
	var minX := xGodGoku()
	var previoMinX := minX
	for i in 220:
		previoMinX = minX
		await process_frame
		minX = minf(minX, xGodGoku())
		for n in npcs:
			if not golpeadoEn.has(n) and n.hit:
				golpeadoEn[n] = [previoMinX, minX, LevelManager._aUnity(n.global_position).x]
	for n in npcs:
		var g: Array = golpeadoEn.get(n, [])
		comprueba(not g.is_empty(), "%s golpeado" % n.name)
		if not g.is_empty():
			comprueba(g[1] <= g[2] + 4.0 and g[0] > g[2] + 4.0 - 0.33,
					"%s cae al pasar GodGoku a 4 unidades (de %.2f a %.2f, NPC en %.2f)" % [n.name, g[0], g[1], g[2]])
	comprueba(await _hasta(func(): return LevelManager.levelInGameStatus == 1, 200), "el nivel se completa")
	comprueba(GameManager.arcadeModeDaemonsCounter - demonios0 >= 2, "los demonios suman al contador (%d)" % (GameManager.arcadeModeDaemonsCounter - demonios0))
	await AyudaPruebas.fotogramas(self, 400)


## Sentido del giro de un demonio 20 fotogramas después de golpearlo con la dirección dada, o con el GodGoku (0)
func _giroDeDemonio(n: int, direccion: int) -> float:
	await nivel(n, {Vector2i(6, 8): "D"})
	await AyudaPruebas.fotogramas(self, 5)
	var d := LevelManager.levelDTO.demonsInstancesList[0] as NPCBehaviour
	if direccion == 0:
		LevelManager.GodGoku()
		await _hasta(func(): return d.hit, 200)
	else:
		d.GoToHeavenOrHell(direccion)
	await AyudaPruebas.fotogramas(self, 20)
	var giro := signf(d.rotation)
	await AyudaPruebas.fotogramas(self, 300)
	return giro


## El GodGoku golpea hacia la izquierda (dirección -1), como un golpe del jugador mirando a la izquierda
func _sentidoDelGolpe() -> void:
	var izquierda := await _giroDeDemonio(8, -1)
	var derecha := await _giroDeDemonio(9, 1)
	var godgoku := await _giroDeDemonio(10, 0)
	comprueba(izquierda != 0 and izquierda != derecha, "los golpes a izquierda y derecha giran al revés (%s, %s)" % [izquierda, derecha])
	comprueba(godgoku == izquierda, "el GodGoku golpea hacia la izquierda (%s)" % godgoku)


## Una gárgola que espera (o vuela) rechaza el golpe y se sigue intentando, aunque GodGoku ya haya vuelto a la
## derecha: cae en cuanto se para
func _gargolaQueLoRechaza() -> void:
	await nivel(4, {Vector2i(10, 8): "G", Vector2i(10, 5): "P", Vector2i(5, 8): "D"})
	await AyudaPruebas.fotogramas(self, 5)
	var g := LevelManager.levelDTO.gargoylesInstancesList[0] as GargoyleBehaviour
	g.finalTime = GameManager.time + 5.4 # espera más que el cruce y la vuelta; después sube dos celdas y se para
	comprueba(g.isWaiting, "la gárgola espera")
	LevelManager.GodGoku()
	await AyudaPruebas.fotogramas(self, 255) # cruce terminado y GodGoku de vuelta a la derecha
	comprueba(g.isWaiting and not g.hit, "la gárgola que espera no cae")
	comprueba(xGodGoku() > xCamara() + 29, "GodGoku ya ha vuelto")
	var golpeVolando := false
	var paradaAntes := false
	for i in 300:
		await process_frame
		if g.hit:
			paradaAntes = g.isStill and not g.isFlying
			break
		golpeVolando = golpeVolando or g.isFlying
	comprueba(golpeVolando, "llega a volar sin caer")
	comprueba(g.hit and paradaAntes, "cae cuando se para")
	await AyudaPruebas.fotogramas(self, 400)


## Si el nivel cambia durante el cruce, el barrido termina y no golpea a los del nivel nuevo
func _cambioDeNivel() -> void:
	await nivel(5, {Vector2i(3, 8): "D"})
	LevelManager.GodGoku()
	await AyudaPruebas.fotogramas(self, 20)
	await nivel(6, {Vector2i(3, 8): "D", Vector2i(12, 8): "S"})
	await AyudaPruebas.fotogramas(self, 230)
	var nuevos: Array = LevelManager.levelDTO.demonsInstancesList + LevelManager.levelDTO.saintsInstancesList
	comprueba(nuevos.size() == 2 and nuevos.all(func(n): return not n.hit), "los del nivel nuevo no caen")
	await AyudaPruebas.fotogramas(self, 60)


## Modo historia sin depuración: G no hace nada; el combo abajo + arriba + C sí, sin truenos
func _lanzarEnHistoria() -> void:
	GameManager.debugMode = false
	await nivel(7, {})
	AyudaPruebas.olvidaSonidos()
	await pulsa("G")
	comprueba(lanzamientos() == 0, "historia: G no lanza")
	Input.action_press("DownArrow")
	Input.action_press("UpArrow")
	await AyudaPruebas.fotogramas(self, 2)
	await pulsa("C")
	Input.action_release("DownArrow")
	Input.action_release("UpArrow")
	await AyudaPruebas.fotogramas(self, 2)
	comprueba(lanzamientos() == 1, "historia: abajo + arriba + C lanza (%s)" % [AyudaPruebas.sonidos()])
	await esperaFinDelCruce()
	GameManager.debugMode = true
	conControl()
	await AyudaPruebas.fotogramas(self, 10)
	AyudaPruebas.olvidaSonidos()
	await pulsa("G")
	comprueba(lanzamientos() == 1, "historia en depuración: G lanza")
	await esperaFinDelCruce()


func _hasta(cond: Callable, n: int) -> bool:
	for i in n:
		if cond.call():
			return true
		await process_frame
	return cond.call()
