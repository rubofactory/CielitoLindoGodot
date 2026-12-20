## Santos (elementos-de-nivel 4.4; spec level-elements, requisitos Santo fijo, Golpe a un santo y Luz celestial):
## fijo sin suelo; golpe con impacto y coro; subida a 16 u/s sin gravedad ni giro y con la X fija; luz una sola vez
## al pasar de y = 15, en (x, 25), girada 180° y borrada a los 0,75 s; la luz se registra y desaparece al cambiar de
## nivel; descuento a los 1,6 s del golpe. Niveles de usuario hechos a medida, sin dobles.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_santos.gd
extends SceneTree

const NOMBRE := "santos"
const LUZ := "res://scenes/prefabs/FX/LuzAscensoCono.tscn"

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

	await _fijo()
	await _golpe()
	await _luzAlCambiarDeNivel()

	await AyudaPruebas.cierra(self, main)
	print("test_santos: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

## Nivel de usuario con suelo de plataformas en la fila 9 (columnas 1 a 13) y las celdas dadas encima
func carga(celdas: Dictionary, n := 7) -> void:
	var todas := celdas.duplicate()
	for col in range(1, 14):
		if not todas.has(Vector2i(col, 9)):
			todas[Vector2i(col, 9)] = "P"
	if not todas.values().has("PL"):
		todas[Vector2i(13, 0)] = "PL" # el jugador, lejos y sin molestar
	await AyudaPruebas.cargaNivel(self, carpeta, n, todas)


func santo(col: int, fila: int) -> SaintBehaviour:
	return AyudaPruebas.instanciaEn("S", col, fila) as SaintBehaviour


func pos(n: Node2D) -> Vector2:
	return AyudaPruebas.posUnity(n)


func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


func cuenta(campo: String) -> int:
	return AyudaPruebas.sonidos().count(_clip(campo))


func luces() -> Array:
	return main.get_children().filter(func(n): return n.scene_file_path == LUZ and not n.is_queued_for_deletion())


## Golpe del personaje desde (4, 8) al santo de (5, 8)
func golpea() -> float:
	AyudaPruebas.olvidaSonidos()
	Input.action_press("RightArrow")
	await process_frame
	Input.action_release("RightArrow")
	return GameManager.time


# --- Casos ---

## Sin nada debajo no cae: no tiene gravedad propia del juego
func _fijo() -> void:
	await carga({Vector2i(5, 4): "S"})
	var s := santo(5, 4)
	var p0 := pos(s)
	await AyudaPruebas.fotogramas(self, 40)
	comprueba(pos(s).is_equal_approx(p0), "fijo sin suelo (%s)" % pos(s))
	comprueba(not s.hit and not s.dinamico and s.cuerpo.collision_layer == 1024, "vivo, en la capa Demons")


## El personaje lo golpea: impacto y coro; a los 0,1 s sube a 16 u/s, sin gravedad ni giro y con la X fija; la luz
## aparece una vez al pasar de y = 15, en (x, 25), girada 180°, registrada, y se borra a los 0,75 s; a los 1,6 s
## del golpe se desactiva y se descuenta
func _golpe() -> void:
	await carga({Vector2i(4, 8): "PL", Vector2i(5, 8): "S", Vector2i(10, 8): "D"})
	var s := santo(5, 8)
	await AyudaPruebas.fotogramas(self, 30)
	comprueba(LevelManager.demonsAlive == 2, "dos enemigos vivos (%d)" % LevelManager.demonsAlive)
	var p0 := pos(s)
	var t0 := await golpea()
	comprueba(s.hit, "golpeado")
	comprueba(cuenta("deathImpactDemonClip") == 1 and cuenta("celestialChorusClip") == 1, "suenan el impacto y el coro (%s)" % [AyudaPruebas.sonidos()])
	s.GoToHeavenOrHell(1)
	comprueba(cuenta("celestialChorusClip") == 1, "solo atiende el primer golpe")
	var subida := -1.0
	var anterior := p0.y
	var anteriorAnterior := p0.y
	var pasos: Array[float] = []
	var luz: Node2D = null
	var luzEn := -1.0
	var yAlAparecer := 0.0
	var yAntes := 0.0
	var luzBorrada := -1.0
	var desactivado := -1.0
	var masDeUnaLuz := false
	for i in 120:
		await process_frame
		var y := pos(s).y if s.visible else anterior
		if s.visible:
			if subida < 0 and y > p0.y + 1e-4:
				subida = GameManager.time - t0
			if y > anterior + 1e-6:
				pasos.append(y - anterior)
			cerca(pos(s).x, p0.x, "la X no cambia (fotograma %d)" % i)
			cerca(s.rotation, 0.0, "no gira (fotograma %d)" % i)
		var ls := luces()
		masDeUnaLuz = masDeUnaLuz or ls.size() > 1
		# (un objeto liberado compara igual a null: se usa luzEn para saber si ya ha aparecido)
		if luzEn < 0 and ls.size() == 1:
			luz = ls[0]
			luzEn = GameManager.time
			# Se instancia en el _process del fotograma anterior, el primero en que el santo ya estaba por encima de 15
			yAlAparecer = anterior
			yAntes = anteriorAnterior
		elif luzEn >= 0 and luzBorrada < 0 and (not is_instance_valid(luz) or luz.is_queued_for_deletion()):
			luzBorrada = GameManager.time - luzEn
		if desactivado < 0 and not s.visible:
			desactivado = GameManager.time - t0
		anteriorAnterior = anterior
		anterior = y
		if desactivado >= 0 and luzBorrada >= 0:
			break
	comprueba(subida >= 0.1 - 1e-4 and subida <= 0.14, "sube a los 0,1 s (%.3f)" % subida)
	comprueba(pasos.size() > 5, "sube")
	if pasos.size() > 5:
		cerca(pasos[0], 16.0 * 0.02, "16 u/s desde el primer paso")
		cerca(pasos.max(), 16.0 * 0.02, "16 u/s, sin gravedad (máximo)")
		cerca(pasos.min(), 16.0 * 0.02, "16 u/s, sin gravedad (mínimo)")
	comprueba(s.animator.current_animation == "SaintHitted" or not s.visible, "animación de golpe")
	# Luz
	comprueba(luzEn >= 0, "aparece la luz")
	comprueba(not masDeUnaLuz, "una sola luz")
	if luzEn >= 0:
		comprueba(yAntes <= 15.0 and yAlAparecer > 15.0, "aparece al pasar de y = 15 (%.3f -> %.3f)" % [yAntes, yAlAparecer])
		comprueba(luzBorrada >= 0.75 - 1e-4 and luzBorrada <= 0.8, "se borra a los 0,75 s (%.3f)" % luzBorrada)
	# Descuento
	comprueba(desactivado >= 1.6 - 1e-4 and desactivado <= 1.64, "se desactiva a los 1,6 s (%.3f)" % desactivado)
	comprueba(LevelManager.demonsAlive == 1, "queda un enemigo (%d)" % LevelManager.demonsAlive)


## La luz se registra en celestialLightsInstancesList, en (x del santo, 25) y girada 180°, y desaparece al cambiar de
## nivel aunque no haya acabado su animación
func _luzAlCambiarDeNivel() -> void:
	await carga({Vector2i(4, 8): "PL", Vector2i(5, 8): "S", Vector2i(10, 8): "D"})
	var s := santo(5, 8)
	await AyudaPruebas.fotogramas(self, 30)
	var x := pos(s).x
	await golpea()
	var luz: Node2D = null
	for i in 80:
		await process_frame
		if luces().size() > 0:
			luz = luces()[0]
			break
	comprueba(luz != null, "aparece la luz")
	if luz == null:
		return
	comprueba(LevelManager.levelDTO.celestialLightsInstancesList.has(luz), "registrada en celestialLightsInstancesList")
	comprueba(pos(luz).is_equal_approx(Vector2(x, 25.0)), "en (x del santo, 25) (%s)" % pos(luz))
	cerca(absf(luz.rotation_degrees), 180.0, "girada 180°")
	await AyudaPruebas.fotogramas(self, 5)
	await carga({Vector2i(4, 8): "P"}, 8)
	comprueba(not is_instance_valid(luz) or luz.is_queued_for_deletion(), "desaparece al cambiar de nivel")
	comprueba(luces().is_empty(), "sin luces en el nivel nuevo")
