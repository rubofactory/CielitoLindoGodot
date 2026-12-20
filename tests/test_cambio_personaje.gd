## Cambio de personaje con la guadaña (movimiento-jugador 6.1; spec player-movement, requisitos Cambio de personaje
## con la guadaña y Número de jugadores): C solo con segundo jugador y con el control, vuelo a 20 u/s girando a
## 1000 °/s, nadie con el control mientras vuela, límite de 2 s, 0,1 s de espera y GetControl del otro.
## Las esperas admiten un fotograma de más: GameManager.time (Time.time) suma los deltas de 0,02 y la comparación
## con el final de la espera, igual que en el original, puede quedarse a una milésima por debajo.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_cambio_personaje.gd
extends SceneTree

const NOMBRE := "cambio_personaje"
const DT := 0.02
const PX := 16.0

var fallos := 0
var main: Node2D
var pl: PlayerMovementCR
var cp: PlayerMovementCR
var carpeta: String


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func entre(t: float, minimo: float, maximo: float, msg: String) -> void:
	comprueba(t >= minimo - 0.001 and t <= maximo + 0.001, "%s: %.3f, se esperaba entre %.3f y %.3f" % [msg, t, minimo, maximo])


func _initialize() -> void:
	main = await AyudaPruebas.abreMain(self, NOMBRE)
	carpeta = "user://tests/" + NOMBRE
	pl = main.get_node("Player")
	cp = main.get_node("CoPlayer")

	await _sinSegundoJugador()
	await _cambio()
	await _limiteDeDosSegundos()
	await _ocultaAlDesactivarse()
	await _ayudaDeDosJugadores()

	await AyudaPruebas.cierra(self, main)
	print("test_cambio_personaje: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

func frames(n: int) -> void:
	for i in n:
		await process_frame


func hasta(cond: Callable, maxFrames: int = 300) -> float:
	var t0 := GameManager.time
	var n := 0
	while not cond.call() and n < maxFrames:
		await process_frame
		n += 1
	return GameManager.time - t0


## Pulsa C durante un fotograma (GetKeyDown)
func pulsaC() -> void:
	Input.action_press("C")
	await process_frame
	Input.action_release("C")


func control() -> GameInputManager.PlayerControlID:
	return GameManager.GetPlayerControlID()


func cargaNivel(n: int) -> void:
	LevelManager.nivel = n
	LevelManager.cargaYDibujaNivel()
	await frames(30) # más de medio segundo: termina lo que quedara del caso anterior


func u(p: Vector2) -> Vector2:
	return Vector2(p.x / PX, -p.y / PX)


func visible_(n: Node) -> bool:
	return n != null and is_instance_valid(n) and n.visible


# --- Casos ---

## Sin segundo jugador, C no hace nada y el jugador conserva el control; GameManager.players = 1
func _sinSegundoJugador() -> void:
	await cargaNivel(1)
	comprueba(GameManager.players == 1, "nivel 1: un jugador (%d)" % GameManager.players)
	comprueba(not LevelManager.levelHasCoPlayer(), "nivel 1: sin co-jugador")
	await pulsaC()
	await frames(5)
	comprueba(control() == GameInputManager.PlayerControlID.MainPlayer, "nivel 1: C no quita el control")
	comprueba(not visible_(pl.scythe), "nivel 1: no se lanza la guadaña")


## Nivel 200: la guadaña vuela del jugador al co-jugador y le pasa el control; y vuelve
func _cambio() -> void:
	await cargaNivel(200)
	comprueba(GameManager.players == 2, "nivel 200: dos jugadores (%d)" % GameManager.players)
	comprueba(control() == GameInputManager.PlayerControlID.MainPlayer, "nivel 200: empieza el jugador")
	var origen := u(pl.global_position) + Vector2(0, 1)
	var destino := u(cp.global_position)
	AyudaPruebas.olvidaSonidos()
	await pulsaC()
	var guadana := pl.scythe
	comprueba(visible_(guadana), "C: se lanza la guadaña")
	comprueba(control() == GameInputManager.PlayerControlID.NoControlForPlayer, "C: nadie tiene el control mientras vuela")
	comprueba(AyudaPruebas.sonidos().has(_clip("deathImpactDemonClip")), "C: suena la guadaña (%s)" % [AyudaPruebas.sonidos()])
	# Ya ha dado su primer paso de vuelo (antes del primer yield): 20 u/s y 1000 °/s
	var recorrido := u(guadana.global_position).distance_to(origen)
	entre(recorrido, 20 * DT - 0.01, 20 * DT + 0.01, "C: 20 u/s en el primer fotograma")
	entre(-rad_to_deg(guadana.rotation), 1000 * DT - 0.5, 1000 * DT + 0.5, "C: 1000 °/s, antihorario")
	await frames(10)
	recorrido = u(guadana.global_position).distance_to(origen)
	entre(recorrido, 20 * 11 * DT - 0.05, 20 * 11 * DT + 0.05, "vuelo: 20 u/s tras 11 fotogramas")
	# Mientras vuela, otra C no lanza otra guadaña y las flechas no mueven a nadie
	var pos := [pl.global_position, cp.global_position]
	await pulsaC()
	Input.action_press("RightArrow")
	await frames(5)
	Input.action_release("RightArrow")
	comprueba(pl.global_position == pos[0] and cp.global_position == pos[1], "vuelo: nadie se mueve")
	comprueba(cp.scythe == null, "vuelo: el co-jugador no lanza su guadaña")
	# Llega a menos de 1 unidad de los pies del co-jugador, se oculta y 0,1 s después el co-jugador tiene el control
	await hasta(func(): return not visible_(guadana))
	comprueba(u(guadana.global_position).distance_to(destino) <= 1.0 + 0.01, "llega a los pies del co-jugador")
	comprueba(control() == GameInputManager.PlayerControlID.NoControlForPlayer, "al llegar: aún sin control")
	var t := await hasta(func(): return control() != GameInputManager.PlayerControlID.NoControlForPlayer) + DT
	entre(t, 0.1, 0.16, "0,1 s después de llegar")
	comprueba(control() == GameInputManager.PlayerControlID.CoPlayer, "el co-jugador tiene el control")
	# Y vuelve: del co-jugador al jugador, con su propia guadaña
	await frames(5)
	await pulsaC()
	comprueba(visible_(cp.scythe) and cp.scythe != guadana, "el co-jugador lanza su guadaña")
	await hasta(func(): return control() == GameInputManager.PlayerControlID.MainPlayer)
	comprueba(control() == GameInputManager.PlayerControlID.MainPlayer, "vuelta: el jugador recupera el control")
	# La guadaña del jugador se reutiliza, con la rotación reiniciada
	await frames(5)
	await pulsaC()
	comprueba(pl.scythe == guadana and visible_(guadana), "segundo lanzamiento: la misma guadaña")
	entre(-rad_to_deg(guadana.rotation), 1000 * DT - 0.5, 1000 * DT + 0.5, "segundo lanzamiento: rotación reiniciada")
	await hasta(func(): return control() == GameInputManager.PlayerControlID.CoPlayer)
	comprueba(main.get_children().filter(func(n): return n.scene_file_path.ends_with("scythe.tscn")).size() == 2,
			"una guadaña por personaje en la escena")


## Si el destino se aleja, la guadaña vuela como mucho 2 s y después pasa el control igualmente
func _limiteDeDosSegundos() -> void:
	await cargaNivel(200)
	await pulsaC()
	var t0 := GameManager.time - DT
	# El co-jugador se va lejos: la guadaña llega a donde estaba y se queda allí
	cp.global_position += Vector2(4000, 0)
	await hasta(func(): return not visible_(pl.scythe))
	entre(GameManager.time - t0, 2.0, 2.06, "límite: la guadaña desaparece a los 2 s")
	var t := await hasta(func(): return control() == GameInputManager.PlayerControlID.CoPlayer) + DT
	entre(t, 0.1, 0.16, "límite: el control pasa 0,1 s después")


## Al desactivarse el co-jugador (nivel sin él) con su guadaña en vuelo, se oculta; al reactivarse antes de los 2 s,
## la corrutina vieja no sigue (Unity para las corrutinas al desactivar el GameObject)
func _ocultaAlDesactivarse() -> void:
	await cargaNivel(200)
	GameManager.playerControlID = GameInputManager.PlayerControlID.CoPlayer
	await pulsaC()
	var guadana := cp.scythe
	comprueba(visible_(guadana), "el co-jugador lanza la guadaña")
	await frames(5)
	LevelManager.nivel = 1
	LevelManager.cargaYDibujaNivel()
	await process_frame
	comprueba(not visible_(guadana), "co-jugador desactivado: su guadaña se oculta")
	var pos := guadana.global_position
	await frames(5)
	LevelManager.nivel = 200
	LevelManager.cargaYDibujaNivel()
	await frames(10)
	comprueba(guadana.global_position == pos and not visible_(guadana), "reactivado: la guadaña vieja no sigue volando")
	comprueba(control() == GameInputManager.PlayerControlID.MainPlayer, "reactivado: el control es del jugador")
	await frames(100)
	comprueba(control() == GameInputManager.PlayerControlID.MainPlayer, "reactivado: nadie pasa el control después")


## La ayuda de controles de la partida usa el número de jugadores: al abrirse el telón en el nivel 200
func _ayudaDeDosJugadores() -> void:
	await cargaNivel(199)
	LevelManager.instance.enterLevelCurtains("nextLevelCR")
	await hasta(func(): return LevelManager.nivel == 200, 400)
	await hasta(func(): return GameManager.pcControlsInfo != GameManager.PCControlsInfo.None, 400)
	comprueba(GameManager.pcControlsInfo == GameManager.PCControlsInfo.InGameWithCoPlayer,
			"nivel 200: ayuda de dos jugadores (%s)" % GameManager.pcControlsInfo)
	await cargaNivel(1)
	LevelManager.instance.enterLevelCurtains("nextLevelCR")
	await hasta(func(): return LevelManager.nivel == 2, 400)
	await hasta(func(): return GameManager.pcControlsInfo != GameManager.PCControlsInfo.None, 400)
	comprueba(GameManager.pcControlsInfo == GameManager.PCControlsInfo.InGameOnePlayer,
			"nivel 2: ayuda de un jugador (%s)" % GameManager.pcControlsInfo)


func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()
