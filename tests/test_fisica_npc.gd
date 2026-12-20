## Física de los NPC golpeados (elementos-de-nivel 4.1; design D3 y D4): compara fotograma a fotograma la velocidad,
## la posición y el ángulo de un NPC que va al infierno con los valores de Box2D calculados a mano (impulsos, gravedad,
## par y amortiguación angular), y comprueba los pasos de la caída: pausa, capa, animación, orden de dibujo, salpicón
## y descuento. El NPC es un Daemon.tscn con HellNPCBehaviour (sin el movimiento de DemonBehaviour).
## También prueba el integrador por separado: amortiguación lineal, fuerzas y restricciones.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_fisica_npc.gd
extends SceneTree

const NOMBRE := "fisica_npc"
const H := 0.02
const G := 9.81
const INERCIA := 1.0 * (4.0 + 4.0) / 12.0 # caja de 2 × 2 y masa 1

var fallos := 0
var main: Node2D
var carpeta: String


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func cerca(a: float, b: float, msg: String, tol := 1e-4) -> bool:
	var ok := absf(a - b) <= tol
	comprueba(ok, "%s: %.6f, se esperaba %.6f" % [msg, a, b])
	return ok


func _initialize() -> void:
	main = await AyudaPruebas.abreMain(self, NOMBRE)
	carpeta = "user://tests/" + NOMBRE

	_integrador()
	await _caida(1)
	await _caida(-1)

	await AyudaPruebas.cierra(self, main)
	print("test_fisica_npc: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


## NPC de infierno sin movimiento propio en la celda (col, fila) del nivel cargado
func npc(col: int, fila: int) -> HellNPCBehaviour:
	var n: Node2D = load("res://scenes/prefabs/Daemon.tscn").instantiate()
	n.set_script(load("res://scripts/HellNPCBehaviour.gd"))
	var h := n as HellNPCBehaviour
	h.estadoDeGolpe = &"DemonHit"
	h.salpiconLavaPrefab = load("res://scenes/prefabs/FX/SalpiconLava.tscn")
	h.salpiconLava2Prefab = load("res://scenes/prefabs/FX/SalpiconLava2.tscn")
	n.position = LevelManager.celdaAMundo(col, fila, 1)
	main.add_child(n)
	return h


# --- Casos ---

## El integrador por separado, en un NPC fuera del árbol
func _integrador() -> void:
	var n := NPCBehaviour.new()
	# Amortiguación lineal: v = (v + h·g)/(1 + h·d)
	n.amortiguacionLineal = 2.0
	n.velocidad = Vector2(3, 4)
	n.pasoDeFisica(H)
	cerca(n.velocidad.x, 3.0 / 1.04, "amortiguación lineal en x")
	cerca(n.velocidad.y, (4.0 - H * G) / 1.04, "amortiguación lineal en y, tras la gravedad")
	cerca(n.position.x, H * 3.0 / 1.04 * 16.0, "la posición usa la velocidad nueva (x)", 1e-3)
	cerca(n.position.y, -H * (4.0 - H * G) / 1.04 * 16.0, "la posición usa la velocidad nueva (y)", 1e-3)
	# Impulso: cambia la velocidad al momento, dividido por la masa; el par se aplica en un paso y se borra
	n.amortiguacionLineal = 0.0
	n.masa = 2.0
	n.velocidad = Vector2.ZERO
	n.AddImpulse(Vector2(4, 0))
	cerca(n.velocidad.x, 2.0, "impulso / masa, al momento")
	n.AddTorque(10.0)
	cerca(n.velocidadAngular, 0.0, "el par no cambia nada hasta el paso")
	n.pasoDeFisica(H)
	var inercia2 := 2.0 * 8.0 / 12.0
	cerca(n.velocidadAngular, H * 10.0 / inercia2 / (1.0 + H * 0.05), "par / inercia y amortiguación angular")
	var w1 := n.velocidadAngular
	n.pasoDeFisica(H)
	cerca(n.velocidadAngular, w1 / (1.0 + H * 0.05), "el par se borra tras el paso")
	# Restricciones del santo (5: X y giro congelados) y gravedad 0
	var s := NPCBehaviour.new()
	s.restricciones = 5
	s.escalaGravedad = 0.0
	s.velocidad = Vector2(3, 16)
	s.AddTorque(100.0)
	s.pasoDeFisica(H)
	cerca(s.velocidad.x, 0.0, "restricción: X congelada")
	cerca(s.velocidad.y, 16.0, "sin gravedad")
	cerca(s.position.x, 0.0, "restricción: la X no cambia")
	cerca(s.rotation, 0.0, "restricción: no gira")
	cerca(s.position.y, -H * 16.0 * 16.0, "sube 16·h unidades", 1e-3)
	n.free()
	s.free()


## Golpe con dirección 1 (gira en sentido horario) o -1 (antihorario), comparado con Box2D calculado a mano
func _caida(direction: int) -> void:
	var celdas := {Vector2i(13, 0): "PL"}
	for col in range(1, 14):
		celdas[Vector2i(col, 9)] = "P"
	await AyudaPruebas.cargaNivel(self, carpeta, 9, celdas)
	var n := npc(6, 8)
	await AyudaPruebas.fotogramas(self, 3)
	var p0 := AyudaPruebas.posUnity(n)
	LevelManager.demonsAlive = 2
	AyudaPruebas.olvidaSonidos()
	var sentido := "horario" if direction > 0 else "antihorario"

	# Fotograma 0: golpe. Suena el impacto de la guadaña; se para el movimiento propio, pero aún no hay física
	n.GoToHeavenOrHell(direction)
	comprueba(n.hit and n.disableMainPhysicsAndMovement, "%s: golpeado y sin movimiento propio" % sentido)
	comprueba(AyudaPruebas.sonidos().count(_clip("deathImpactDemonClip")) == 1, "%s: suena el impacto" % sentido)
	n.GoToHeavenOrHell(direction)
	comprueba(AyudaPruebas.sonidos().count(_clip("deathImpactDemonClip")) == 1, "%s: solo atiende el primer golpe" % sentido)

	# Fotogramas 1 a 5: pausa de 0,1 s. Al empezar el _process del 5 se prepara la salida y salta (v = 5)
	for k in range(1, 6):
		await process_frame
		comprueba(not n.dinamico and n.cuerpo.collision_layer == 1024, "%s: quieto durante la pausa (fotograma %d)" % [sentido, k])
		comprueba(AyudaPruebas.posUnity(n).is_equal_approx(p0), "%s: no se mueve en la pausa (fotograma %d)" % [sentido, k])
	await process_frame # fotograma 6, tras su paso de física
	comprueba(n.dinamico, "%s: dinámico a los 0,1 s" % sentido)
	comprueba(n.cuerpo.collision_layer == 1, "%s: capa Default" % sentido)
	comprueba(n.animator.current_animation == "DemonHit", "%s: animación de golpe (%s)" % [sentido, n.animator.current_animation])
	comprueba(n.z_index == 900 and n.light_mask == 1 << 10, "%s: al frente, en la capa de orden Default" % sentido)
	# Primer paso, calculado a mano: v = 5 − 0,02·9,81 = 4,8038; y = y0 + 0,02·4,8038
	cerca(n.velocidad.y, 4.8038, "%s: velocidad tras el primer paso" % sentido)
	cerca(AyudaPruebas.posUnity(n).y, p0.y + 0.096076, "%s: altura tras el primer paso" % sentido)

	# Referencia: Box2D paso a paso (v += h·g; ω += h·τ/I; ω /= 1 + h·0,05; x += h·v; θ += h·ω)
	var v := Vector2(0, 5.0 - H * G)
	var y := p0.y + H * v.y
	var w := 0.0
	var theta := 0.0
	var paso := 1 # pasos de física integrados desde el salto
	var salpicon := -1 # fotograma en que el NPC queda por debajo de y = 2,5
	var fotograma := 6
	var bien := true
	while fotograma < 95:
		await process_frame
		fotograma += 1
		if not n.dinamico or n.process_mode == Node.PROCESS_MODE_DISABLED:
			break
		# Fotograma 15 (0,3 s): al empezar su _process, par y empujón hacia abajo; se integran en el paso del 16
		var tau := 0.0
		if fotograma == 16:
			v.y -= 15.0
			tau = -500.0 if direction > 0 else 500.0
		v.y -= H * G
		w = (w + H * tau / INERCIA) / (1.0 + H * 0.05)
		y += H * v.y
		theta += H * w
		paso += 1
		bien = cerca(n.velocidad.y, v.y, "%s: velocidad en el fotograma %d" % [sentido, fotograma]) and bien
		bien = cerca(AyudaPruebas.posUnity(n).y, y, "%s: altura en el fotograma %d" % [sentido, fotograma], 1e-3) and bien
		bien = cerca(n.velocidadAngular, w, "%s: velocidad angular en el fotograma %d" % [sentido, fotograma]) and bien
		bien = cerca(-n.rotation, theta, "%s: ángulo en el fotograma %d" % [sentido, fotograma]) and bien
		bien = cerca(AyudaPruebas.posUnity(n).x, p0.x, "%s: la X no cambia" % sentido) and bien
		if fotograma == 16:
			# Valores a mano del primer paso con giro: ω = 0,02·(∓500)/(2/3)/1,001 = ∓14,985; θ = 0,02·ω
			cerca(absf(n.velocidadAngular), 15.0 / 1.001, "%s: velocidad angular tras el par" % sentido)
			comprueba(signf(n.rotation) == signf(direction), "%s: gira en sentido %s" % [sentido, sentido])
			cerca(n.velocidad.y, 3.038 - 15.0 - H * G, "%s: empujón de 15 hacia abajo" % sentido)
		if salpicon < 0 and y < 2.5:
			salpicon = fotograma
			comprueba(AyudaPruebas.sonidos().count(_clip("splashDemonClip")) == 0, "%s: sin salpicón antes de bajar de 2,5" % sentido)
		elif salpicon > 0 and fotograma == salpicon + 1:
			_compruebaSalpicon(n, sentido)
		if not bien:
			break
	comprueba(salpicon > 0, "%s: baja de y = 2,5" % sentido)
	comprueba(AyudaPruebas.sonidos().count(_clip("splashDemonClip")) == 1, "%s: el chapoteo suena una vez" % sentido)
	# Descuento: Invoke a los 1,5 s del empujón (fotograma 15) → al empezar el _process del fotograma 90 (1,8 s)
	comprueba(fotograma == 91, "%s: se desactiva en el fotograma 90 (%d)" % [sentido, fotograma - 1])
	comprueba(not n.visible and n.process_mode == Node.PROCESS_MODE_DISABLED, "%s: desactivado" % sentido)
	comprueba(LevelManager.demonsAlive == 1, "%s: se descuenta de demonsAlive (%d)" % [sentido, LevelManager.demonsAlive])
	n.queue_free()


## Un fotograma después de bajar de y = 2,5: chapoteo y los dos salpicones en (x, 1 ± 0,75)
func _compruebaSalpicon(n: Node2D, sentido: String) -> void:
	comprueba(AyudaPruebas.sonidos().count(_clip("splashDemonClip")) == 1, "%s: suena el chapoteo" % sentido)
	var efectos := main.get_children().filter(func(e): return e is ParticulasUnity)
	comprueba(efectos.size() == 2, "%s: dos salpicones (%d)" % [sentido, efectos.size()])
	if efectos.size() != 2:
		return
	var rutas := efectos.map(func(e): return e.scene_file_path)
	comprueba(rutas.has("res://scenes/prefabs/FX/SalpiconLava.tscn") and rutas.has("res://scenes/prefabs/FX/SalpiconLava2.tscn"), "%s: SalpiconLava y SalpiconLava2" % sentido)
	var a := AyudaPruebas.posUnity(efectos[0])
	var b := AyudaPruebas.posUnity(efectos[1])
	comprueba(a.is_equal_approx(b), "%s: en la misma posición" % sentido)
	cerca(a.x, AyudaPruebas.posUnity(n).x, "%s: en la X del NPC" % sentido)
	comprueba(a.y >= 0.25 - 1e-4 and a.y <= 1.75 + 1e-4, "%s: altura 1 ± 0,75 (%f)" % [sentido, a.y])
	for e in efectos:
		e.queue_free()
