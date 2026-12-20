## Prueba de CurtainsManager (main-escena-y-niveles 4.4) con tiempo simulado: cada fotograma dura 1/50 s
## (con 50, el mismo ritmo que la física, el delta es exacto; con 60 el ajuste de jitter lo altera).
## godot --headless --path . --fixed-fps 50 --script res://tests/test_telon.gd
extends SceneTree

const PX := 16.0
const FPS := 50.0
const CAMARA := Vector2(15, 42) # unidades de Unity
var fallos := 0
var cm: CurtainsManager


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func x_de(cortina: Node2D) -> float:
	return cortina.global_position.x / PX


func y_de(cortina: Node2D) -> float:
	return -cortina.global_position.y / PX


func cerca(a: float, b: float, msg: String) -> void:
	comprueba(absf(a - b) < 0.001, "%s: %s, se esperaba %s" % [msg, a, b])


func sonidos() -> int:
	return AudioManager.instance.UISource.OneShotsSonando()


## Escena con una cámara MainCamera en CAMARA, como current_scene
func nueva_escena() -> Node2D:
	if current_scene != null:
		current_scene.free() # cambio de escena: las cortinas instanciadas se destruyen con ella
	var escena := Node2D.new()
	escena.name = "Escena"
	var cam := Camera2D.new()
	cam.position = Vector2(CAMARA.x, -CAMARA.y) * PX
	cam.add_to_group("MainCamera")
	escena.add_child(cam)
	root.add_child(escena)
	current_scene = escena
	return escena


func _initialize() -> void:
	cm = load("res://scripts/CurtainsManager.gd").new()
	cm.name = "CurtainsManager"
	for i in range(1, 6):
		cm.curtainAPrefab.append(load("res://scenes/prefabs/Transitions/cortina_catrina%d_liteA_Unlit.tscn" % i))
		cm.curtainBPrefab.append(load("res://scenes/prefabs/Transitions/cortina_catrina%d_liteB_Unlit.tscn" % i))
	var escena := nueva_escena()
	escena.add_child(cm)
	await process_frame
	await process_frame
	comprueba(CurtainsManager.instance == cm and cm.get_parent() == root, "singleton persistente en la raíz")
	comprueba(cm.curtainA.size() == 5 and cm.curtainB.size() == 5, "5 pares")
	var otro: CurtainsManager = load("res://scripts/CurtainsManager.gd").new()
	escena.add_child(otro)
	await process_frame
	comprueba(not is_instance_valid(otro) and CurtainsManager.instance == cm, "un segundo CurtainsManager se destruye")
	# El persistente sobrevive al cambio de escena
	escena = nueva_escena()
	await process_frame
	comprueba(is_instance_valid(cm) and CurtainsManager.instance == cm, "sobrevive al cambio de escena")

	# --- Sin cámara principal no hay telón ---
	var sin_camara := Node2D.new()
	current_scene.free()
	root.add_child(sin_camara)
	current_scene = sin_camara
	comprueba(not cm.initialize(), "sin MainCamera initialize da false")
	escena = nueva_escena()

	# --- initialize: posiciones respecto a la cámara, todas abiertas ---
	comprueba(cm.initialize(), "initialize")
	for i in 5:
		comprueba(cm.curtainA[i].get_parent() == escena and cm.curtainB[i].get_parent() == escena, "cortinas en la escena actual")
		cerca(x_de(cm.curtainA[i]), CAMARA.x - 35, "A%d abierta" % i)
		cerca(x_de(cm.curtainB[i]), CAMARA.x + 35, "B%d abierta" % i)
		cerca(y_de(cm.curtainA[i]), CAMARA.y, "altura A%d" % i)
	comprueba(is_equal_approx(CurtainsManager.defaultCurtainsSpeed, 40.0), "velocidad por defecto 40")

	# --- Cierre: par al azar guardado en curtainIndex, sonido al empezar, 25 u a 40 u/s ---
	var elegidos := {}
	for s in 40:
		seed(s)
		GameManager.curtainIndex = -1
		var antes := sonidos()
		cm.closeCurtainsCR(40.0)
		var idx := GameManager.curtainIndex
		elegidos[idx] = true
		if s > 0:
			# los cierres de prueba se paran cambiando de escena (las cortinas se destruyen)
			escena = nueva_escena()
			await process_frame
			continue
		comprueba(idx >= 0 and idx < 5, "índice en rango (%d)" % idx)
		comprueba(sonidos() == antes + 1, "sonido de cierre al empezar")
		var frames := 0
		var a := cm.curtainA[idx]
		var b := cm.curtainB[idx]
		var mitad_ok := false
		while frames < 200 and not is_equal_approx(x_de(a), CAMARA.x - 10):
			await process_frame
			frames += 1
			if frames == 25: # 0,5 s: 20 u recorridas (24 o 25 pasos según quién reanuda antes en el fotograma)
				var pasos := (x_de(a) - (CAMARA.x - 35)) * FPS / 40.0
				mitad_ok = (absf(pasos - 24) < 0.01 or absf(pasos - 25) < 0.01) and absf(x_de(a) - CAMARA.x + x_de(b) - CAMARA.x) < 0.001
				if not mitad_ok:
					printerr("pasos a mitad del cierre: ", pasos)
		comprueba(mitad_ok, "a mitad del cierre avanza 40 u/s")
		comprueba(frames >= 31 and frames <= 33, "el cierre dura 25/40 s = 31,25 fotogramas (%d)" % frames)
		cerca(x_de(a), CAMARA.x - 10, "A cerrada")
		cerca(x_de(b), CAMARA.x + 10, "B cerrada")
		for j in 5:
			if j != idx:
				cerca(x_de(cm.curtainA[j]), CAMARA.x - 35, "el resto de pares sigue abierto")
	comprueba(elegidos.size() > 1, "el par se elige al azar (%s)" % [elegidos.keys()])

	# --- Apertura tras cambiar de escena: el mismo par, 0,5 s cerrado y después a ±35 ---
	seed(0)
	cm.closeCurtainsCR(40.0)
	var par := GameManager.curtainIndex
	for k in 45:
		await process_frame
	escena = nueva_escena()
	await process_frame
	AudioManager.instance.UISource.Stop() # los 40 cierres de antes llenan la polifonía (el audio va en tiempo real)
	comprueba(not is_instance_valid(cm.curtainA[par]), "las cortinas se destruyen con la escena")
	var antes := sonidos()
	cm.openCurtainsCR(40.0)
	var a := cm.curtainA[par]
	var b := cm.curtainB[par]
	comprueba(is_instance_valid(a) and a.get_parent() == escena, "se vuelven a instanciar en la escena nueva")
	cerca(x_de(a), CAMARA.x - 10, "apertura: A empieza cerrada")
	cerca(x_de(b), CAMARA.x + 10, "apertura: B empieza cerrada")
	for k in 20:
		await process_frame
	cerca(x_de(a), CAMARA.x - 10, "sigue cerrada a los 0,4 s")
	comprueba(sonidos() == antes, "sin sonido de apertura antes de 0,5 s")
	var frames := 20
	var sonido_en := -1
	while frames < 200 and not is_equal_approx(x_de(a), CAMARA.x - 35):
		await process_frame
		frames += 1
		if sonido_en < 0 and sonidos() > antes:
			sonido_en = frames
	comprueba(sonido_en >= 25 and sonido_en <= 26, "sonido de apertura a los 0,5 s (fotograma %d)" % sonido_en)
	comprueba(frames >= 25 + 31 and frames <= 26 + 33, "la apertura dura 0,5 s + 25/40 s (%d fotogramas)" % frames)
	cerca(x_de(a), CAMARA.x - 35, "A abierta")
	cerca(x_de(b), CAMARA.x + 35, "B abierta")

	# --- Índice fuera de rango: se abre el par 0 ---
	GameManager.curtainIndex = 7
	cm.openCurtainsCR(40.0)
	cerca(x_de(cm.curtainA[0]), CAMARA.x - 10, "índice fuera de rango: par 0")
	for k in 70: # deja terminar la corrutina antes de salir
		await process_frame
	current_scene.free()
	cm.free()
	AudioManager.instance.UISource.Stop() # sin sonidos en marcha al salir (si no, Godot avisa de fugas)
	OS.delay_msec(50) # el servidor de audio suelta la reproducción en su hilo, en tiempo real
	await process_frame

	if fallos == 0:
		print("test_telon: OK")
	quit(1 if fallos > 0 else 0)
