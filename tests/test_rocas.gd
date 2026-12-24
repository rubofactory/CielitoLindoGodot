## Rocas (elementos-de-nivel 2.2; spec level-elements, requisitos Empujar una roca y Caída de una roca): empuje de
## una celda a 50 u/s, bloqueos, sin empuje en el aire, espera de 0,15 s antes de caer, caída encadenada a 30 u/s,
## apoyos y sonido. Niveles de usuario hechos a medida, sin dobles, y una roca del nivel 1 empujada por el jugador.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_rocas.gd
extends SceneTree

const NOMBRE := "rocas"
const DT := 0.02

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

	await _empuje()
	await _bloqueos()
	await _sinApoyo()
	await _esperaAntesDeCaer()
	await _apoyoDuranteLaEspera()
	await _caidaEncadenada()
	await _apoyos()
	await _nivel1()
	await _rocaSoloArriba()

	await AyudaPruebas.cierra(self, main)
	print("test_rocas: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

## Nivel de usuario con suelo de plataformas en la fila 9 (columnas 1 a 13) y las celdas dadas encima
func carga(celdas: Dictionary, conSuelo := true) -> void:
	var todas := celdas.duplicate()
	if conSuelo:
		for col in range(1, 14):
			if not todas.has(Vector2i(col, 9)):
				todas[Vector2i(col, 9)] = "P"
	if not todas.values().has("PL"):
		todas[Vector2i(13, 0)] = "PL" # el jugador, lejos y sin molestar
	await AyudaPruebas.cargaNivel(self, carpeta, 7, todas)


func roca(col: int, fila: int) -> RockMovement:
	return AyudaPruebas.instanciaEn("R", col, fila) as RockMovement


func unaRoca() -> RockMovement:
	return LevelManager.levelDTO.rocksInstancesList[0] as RockMovement


## La roca está alineada en la celda (columna, fila) del CSV
func en(r: Node2D, col: int, fila: int) -> bool:
	return r.global_position.is_equal_approx(LevelManager.celdaAMundo(col, fila, 1))


func pos(r: Node2D) -> Vector2:
	return AyudaPruebas.posUnity(r)


func golpesDeRoca() -> int:
	return AyudaPruebas.sonidos().count(_clip("rockClip"))


func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


# --- Casos ---

## Empuje de una celda: 1 unidad en el primer fotograma (50 u/s) y alineada en el segundo; suena el golpe al
## empezar; a la izquierda igual; un segundo empujón la mueve otra celda
func _empuje() -> void:
	await carga({Vector2i(5, 8): "R"})
	var r := unaRoca()
	await AyudaPruebas.fotogramas(self, 3)
	var x0 := pos(r).x
	AyudaPruebas.olvidaSonidos()
	r.MoveToRight(1)
	await process_frame
	cerca(pos(r).x - x0, 1.0, "empuje: 1 unidad en el primer fotograma (50 u/s)")
	comprueba(golpesDeRoca() == 1, "empuje: suena el golpe de roca al empezar (%d)" % golpesDeRoca())
	await process_frame
	comprueba(en(r, 6, 8), "empuje: alineada en (6, 8) en el segundo fotograma (%s)" % pos(r))
	await AyudaPruebas.fotogramas(self, 5)
	comprueba(en(r, 6, 8) and r.isStill, "empuje: una sola celda (%s)" % pos(r))
	comprueba(golpesDeRoca() == 1, "empuje: sin más golpes al quedarse quieta (%d)" % golpesDeRoca())
	r.MoveToLeft(1)
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(en(r, 5, 8), "empuje a la izquierda: vuelve a (5, 8) (%s)" % pos(r))
	# A mitad de un paso, otro empujón se pierde: el mensaje se consume sin moverse
	r.MoveToRight(1)
	await process_frame
	r.MoveToRight(1)
	await AyudaPruebas.fotogramas(self, 5)
	comprueba(en(r, 6, 8), "empujón a mitad de paso: se pierde (%s)" % pos(r))


## Plataforma, escalera, roca, terreno, NPC y personaje en el destino la bloquean; el golpe se pierde
func _bloqueos() -> void:
	for codigo in ["P", "L", "R", "T", "D", "PL"]:
		for lado in [1, -1]:
			var destino := Vector2i(5 + lado, 8)
			var celdas := {Vector2i(5, 8): "R", destino: codigo}
			if codigo == "L":
				celdas[Vector2i(5 + lado, 9)] = "L" # la escalera llega al suelo: el jugador no está en ella
			await carga(celdas)
			var r := roca(5, 8)
			await AyudaPruebas.fotogramas(self, 3)
			AyudaPruebas.olvidaSonidos()
			if lado == 1:
				r.MoveToRight(1)
			else:
				r.MoveToLeft(1)
			await AyudaPruebas.fotogramas(self, 5)
			comprueba(en(r, 5, 8), "%s a %s: la roca no se mueve (%s)" % [codigo, "la derecha" if lado == 1 else "la izquierda", pos(r)])
			comprueba(golpesDeRoca() == 0, "%s: sin sonido" % codigo)
			comprueba(not r.moveToRightMessage and not r.moveToLeftMessage, "%s: el golpe se pierde" % codigo)


## Sin apoyo no se mueve en horizontal, aunque esté quieta: se rompe el terreno de debajo (sale del espacio de
## física al momento) y en el mismo fotograma se empuja; empieza a caer y el empujón se pierde
func _sinApoyo() -> void:
	await carga({Vector2i(5, 6): "R", Vector2i(5, 7): "T"})
	var r := roca(5, 6)
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(r.isStill, "sobre terreno: quieta")
	var x0 := pos(r).x
	(AyudaPruebas.instanciaEn("T", 5, 7) as Node).process_mode = Node.PROCESS_MODE_DISABLED
	r.MoveToRight(1)
	await process_frame
	cerca(pos(r).x, x0, "sin apoyo: no se empuja")
	comprueba(r.isFalling, "sin apoyo: empieza a caer")
	await AyudaPruebas.fotogramas(self, 40)
	comprueba(en(r, 5, 8), "sin apoyo: cae hasta el suelo (%s)" % pos(r))


## Espera de 0,15 s antes de la primera celda: el primer fotograma en que baja es el primero tras cumplirse
func _esperaAntesDeCaer() -> void:
	await carga({Vector2i(5, 7): "R"})
	var r := roca(5, 7)
	var y0 := pos(r).y
	var n := 0
	while is_equal_approx(pos(r).y, y0) and n < 60:
		await process_frame
		n += 1
	var t := GameManager.time - r.initialTime
	comprueba(t >= 0.15 - 0.001 and t <= 0.15 + 2 * DT + 0.001, "espera antes de caer: %.3f s" % t)
	cerca(y0 - pos(r).y, 30.0 * DT, "primer fotograma de caída: 30 u/s")


## Si durante la espera aparece apoyo, no cae
func _apoyoDuranteLaEspera() -> void:
	await carga({Vector2i(5, 6): "R", Vector2i(5, 7): "T"})
	var r := roca(5, 6)
	var t: Node2D = AyudaPruebas.instanciaEn("T", 5, 7)
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(en(r, 5, 6) and r.isStill, "sobre terreno: quieta")
	t.process_mode = Node.PROCESS_MODE_DISABLED # el cuerpo sale del espacio de física: sin apoyo
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(r.isFalling and en(r, 5, 6), "sin terreno: empieza la espera")
	t.process_mode = Node.PROCESS_MODE_INHERIT # vuelve antes de 0,15 s
	await AyudaPruebas.fotogramas(self, 20)
	comprueba(en(r, 5, 6) and r.isStill and not r.isFalling, "apoyo durante la espera: no cae (%s)" % pos(r))


## Caída de seis celdas: 0,6 unidades por fotograma sin pararse en cada celda, alineada al final y un golpe al apoyarse
func _caidaEncadenada() -> void:
	await carga({Vector2i(5, 2): "R"})
	var r := roca(5, 2)
	AyudaPruebas.olvidaSonidos()
	var y := pos(r).y
	var m := 0
	while is_equal_approx(pos(r).y, y) and m < 60:
		await process_frame
		m += 1
	var pasos: Array[float] = []
	y = pos(r).y
	while not en(r, 5, 8) and pasos.size() < 60:
		await process_frame
		pasos.append(y - pos(r).y)
		y = pos(r).y
	# 12 unidades a 0,6: 20 fotogramas, el primero antes del bucle
	comprueba(pasos.size() == 19, "caída encadenada: 19 fotogramas más (%d)" % pasos.size())
	for i in pasos.size():
		cerca(pasos[i], 0.6, "caída encadenada: fotograma %d" % (i + 1))
	comprueba(golpesDeRoca() == 1, "caída: un golpe al apoyarse (%d)" % golpesDeRoca())
	await AyudaPruebas.fotogramas(self, 10)
	comprueba(en(r, 5, 8) and golpesDeRoca() == 1, "caída: se queda en el suelo sin más golpes")


## Se para sobre el personaje, un NPC, una escalera (encima de ella) y otra roca
func _apoyos() -> void:
	for codigo in ["PL", "D", "L", "R"]:
		var celdas := {Vector2i(5, 3): "R", Vector2i(5, 8): codigo}
		await carga(celdas)
		var r := roca(5, 3)
		await AyudaPruebas.fotogramas(self, 40)
		comprueba(en(r, 5, 7), "%s debajo: la roca se para en (5, 7) (%s)" % [codigo, pos(r)])
	# Sin nada en (5, 8) llega al suelo, como referencia de los casos anteriores
	await carga({Vector2i(5, 3): "R"})
	await AyudaPruebas.fotogramas(self, 40)
	comprueba(en(unaRoca(), 5, 8), "sin nada debajo: llega a (5, 8) (%s)" % pos(unaRoca()))
	# En una escalera (su celda tiene escalera): tampoco cae, aunque no haya suelo
	var esc := {}
	for f in range(5, 10):
		esc[Vector2i(5, f)] = "L"
	esc[Vector2i(5, 5)] = "R"
	await carga(esc, false)
	var r2 := roca(5, 5)
	await AyudaPruebas.fotogramas(self, 20)
	comprueba(en(r2, 5, 5), "en una escalera: no cae (%s)" % pos(r2))


## Nivel 1: el jugador, junto a la roca de (8, 5), la golpea a la derecha: pasa a (9, 5), que no tiene suelo debajo
## (en (9, 6) hay una decoración), y cae a (9, 6) con su golpe
func _nivel1() -> void:
	LevelManager.nivel = 1
	LevelManager.cargaYDibujaNivel()
	await physics_frame
	await physics_frame
	var r := roca(8, 5)
	comprueba(r != null, "nivel 1: roca en (8, 5)")
	if r == null:
		return
	pl.global_position = AyudaPruebas.celda(7, 5)
	await AyudaPruebas.fotogramas(self, 30)
	AyudaPruebas.olvidaSonidos()
	Input.action_press("RightArrow")
	await process_frame
	Input.action_release("RightArrow")
	comprueba(AyudaPruebas.sonidos().has(_clip("scytheVSrockClip")), "nivel 1: la guadaña golpea la roca")
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(en(r, 9, 5) or r.isFalling, "nivel 1: la roca pasa a (9, 5) (%s)" % pos(r))
	await AyudaPruebas.fotogramas(self, 30)
	comprueba(en(r, 9, 6), "nivel 1: la roca cae a (9, 6) (%s)" % pos(r))
	comprueba(golpesDeRoca() == 2, "nivel 1: golpe al empujarla y al apoyarse (%d)" % golpesDeRoca())


## Registra los errores del motor y de los scripts mientras está añadido con OS.add_logger
class RegistroErrores extends Logger:
	var errores: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		errores.append("%s:%d %s %s %s" % [file, line, function, code, rationale])


## Golpe a una roca que solo toca el rayo de arriba (más alta que el personaje, por ejemplo cayendo por su lado):
## como en el original, suena el golpe y se lanza el ataque sin empujar nada, y no sale ningún error
func _rocaSoloArriba() -> void:
	for lado in [1, -1]:
		await carga({Vector2i(5, 8): "PL", Vector2i(5 + lado, 8): "R"})
		var r := roca(5 + lado, 8)
		r.global_position.y -= 1.2 * 16.0 # 1,2 unidades más arriba: el rayo central (1,1) ya no la toca
		await physics_frame
		await physics_frame
		var x0 := pos(r).x
		var registro := RegistroErrores.new()
		OS.add_logger(registro)
		AyudaPruebas.olvidaSonidos()
		var accion := "RightArrow" if lado > 0 else "LeftArrow"
		Input.action_press(accion)
		await AyudaPruebas.fotogramas(self, 2)
		Input.action_release(accion)
		await process_frame
		OS.remove_logger(registro)
		var nombre := "derecha" if lado > 0 else "izquierda"
		comprueba(registro.errores.is_empty(), "roca solo arriba (%s): sin errores (%s)" % [nombre, registro.errores])
		comprueba(AyudaPruebas.sonidos().has(_clip("scytheVSrockClip")), "roca solo arriba (%s): suena el golpe (%s)" % [nombre, AyudaPruebas.sonidos()])
		cerca(pos(r).x, x0, "roca solo arriba (%s): no se empuja" % nombre)
		comprueba(not pl.isWaitingAfterHitRock and pl.global_position.is_equal_approx(AyudaPruebas.celda(5, 8)), "roca solo arriba (%s): el personaje no se mueve ni espera" % nombre)
