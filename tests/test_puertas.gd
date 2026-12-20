## Puertas (movimiento-jugador 4.2; spec player-movement, requisito Puertas; design D6): viaje a la otra puerta,
## puerta de destino ocupada, bloqueo de 0,5 s, escalera delante de una puerta y nivel con una sola puerta.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_puertas.gd
extends SceneTree

const NOMBRE := "puertas"
const DT := 0.02
const A := Vector2i(3, 8) # puerta de origen
const B := Vector2i(10, 8) # puerta de destino

var fallos := 0
var main: Node2D
var pl: PlayerMovementCR
var carpeta: String


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func entre(t: float, minimo: float, maximo: float, msg: String) -> void:
	comprueba(t >= minimo - 0.001 and t <= maximo + 0.001, "%s: %.3f s, se esperaba entre %.2f y %.2f" % [msg, t, minimo, maximo])


func _initialize() -> void:
	main = await AyudaPruebas.abreMain(self, NOMBRE)
	carpeta = "user://tests/" + NOMBRE
	pl = main.get_node("Player")

	await _viaje()
	await _destinoOcupado()
	await _escaleraDelanteDeLaPuerta()
	await _unaSolaPuerta()
	await _contadorDelTrigger()

	await AyudaPruebas.cierra(self, main)
	print("test_puertas: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

func carga(celdas: Dictionary) -> void:
	Input.action_release("UpArrow")
	var r := {}
	for col in range(1, 14):
		r[Vector2i(col, 9)] = "P"
	r.merge(celdas, true)
	await AyudaPruebas.cargaNivel(self, carpeta, 1, r)
	GameManager.setPlayerControlIDToMainPlayer()
	# Más de 0,5 s: ReiniciaMovimiento quita el bloqueo pero, como en Unity, no corta la corrutina que lo quitaría
	# (unlockMovementCR) del caso anterior, que al acabar acortaría un bloqueo nuevo
	await frames(30)


## Pone al jugador delante de la puerta (en su celda) y espera a que la física lo vea en el trigger. Movido a mano,
## Godot tarda dos pasos de física (el cuerpo cinemático se mueve en uno y el solape del Area2D se avisa al empezar
## el siguiente) y el personaje lo lee en el Update de después; Unity, un paso.
func delanteDe(celda: Vector2i) -> void:
	pl.global_position = AyudaPruebas.celda(celda.x, celda.y)
	await frames(4)


func en(col: int, fila: int) -> bool:
	return pl.global_position.distance_to(AyudaPruebas.celda(col, fila)) < 0.001


func frames(n: int) -> void:
	for i in n:
		await process_frame


func hasta(cond: Callable, maxFrames: int = 200) -> float:
	var t0 := GameManager.time
	var n := 0
	while not cond.call() and n < maxFrames:
		await process_frame
		n += 1
	return GameManager.time - t0


func puerta(i: int) -> DoorBehaviour:
	return LevelManager.doorsInstances()[i]


## Sonidos de puerta (abrir y aviso de bloqueada) apuntados desde el último olvidaSonidos
func sonidosDePuerta() -> Array:
	return AyudaPruebas.sonidos().filter(func(c): return c == clip("doorOpenClip") or c == clip("doorBlockedClip"))


func clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


# --- Casos ---

## Puerta libre: suena la puerta, la de origen se abre y el jugador aparece delante de la otra; 0,5 s de bloqueo
func _viaje() -> void:
	await carga({Vector2i(5, 8): "PL", A: "DR", B: "DR"})
	await delanteDe(A)
	comprueba(pl.isOnDoor and pl.sourceDoor == puerta(0), "delante de la puerta A: isOnDoor y puerta de origen")
	comprueba(not puerta(1).isBlocked, "la puerta B está libre")
	AyudaPruebas.olvidaSonidos()
	Input.action_press("UpArrow")
	await process_frame
	var tViaje := GameManager.time
	comprueba(en(B.x, B.y), "viaje: aparece delante de la puerta B (%s)" % pl.global_position)
	comprueba(AyudaPruebas.sonidos().count(clip("doorOpenClip")) == 1, "viaje: suena la puerta al abrirse (%s)" % [AyudaPruebas.sonidos()])
	comprueba(pl.bloqued, "viaje: movimiento bloqueado")
	await process_frame
	comprueba(puerta(0).animator.current_animation == "DoorOpen", "viaje: la puerta de origen se abre")
	comprueba(puerta(1).animator.current_animation == "DoorClosed", "viaje: la de destino sigue cerrada")
	var t := await hasta(func(): return puerta(0).animator.current_animation == "DoorClosed")
	entre(t, 0.16, 0.22, "viaje: la puerta de origen se cierra al acabar su animación (0,18 s)")
	# Con la flecha mantenida vuelve a la puerta A cuando pasa el bloqueo de 0,5 s
	await hasta(func(): return en(A.x, A.y))
	Input.action_release("UpArrow")
	entre(GameManager.time - tViaje, 0.5, 0.56, "viaje: 0,5 s bloqueado antes de volver a cruzar")


## La puerta de destino ocupada por una roca: suena el aviso, el jugador no se mueve y queda bloqueado 0,5 s
func _destinoOcupado() -> void:
	await carga({Vector2i(5, 8): "PL", A: "DR", B: "DR"})
	# La roca delante de la puerta B (el CSV no admite dos cosas en una celda): se coloca a mano
	var roca: Node2D = load("res://scenes/prefabs/Rock.tscn").instantiate()
	main.add_child(roca)
	roca.global_position = LevelManager.celdaAMundo(B.x, B.y, 1)
	await delanteDe(A)
	comprueba(puerta(1).isBlocked, "roca delante de la puerta B: bloqueada")
	AyudaPruebas.olvidaSonidos()
	Input.action_press("UpArrow")
	await process_frame
	comprueba(en(A.x, A.y), "puerta ocupada: el jugador se queda donde estaba")
	comprueba(AyudaPruebas.sonidos().count(clip("doorBlockedClip")) == 1 and not AyudaPruebas.sonidos().has(clip("doorOpenClip")),
			"puerta ocupada: aviso (%s)" % [AyudaPruebas.sonidos()])
	comprueba(pl.bloqued, "puerta ocupada: movimiento bloqueado")
	comprueba(puerta(0).animator.current_animation == "DoorClosed", "puerta ocupada: la de origen no se abre")
	var t := await hasta(func(): return AyudaPruebas.sonidos().count(clip("doorBlockedClip")) == 2) + DT
	Input.action_release("UpArrow")
	entre(t, 0.5, 0.56, "puerta ocupada: 0,5 s bloqueado antes del siguiente aviso")
	# Al quitar la roca la puerta se desbloquea
	roca.queue_free()
	await frames(3)
	comprueba(not puerta(1).isBlocked, "sin la roca: la puerta B se desbloquea")


## En una escalera delante de una puerta, con la celda de arriba libre, la flecha arriba sube y no viaja
func _escaleraDelanteDeLaPuerta() -> void:
	await carga({Vector2i(5, 8): "PL", A: "DR", B: "DR"})
	# La escalera en la celda de la puerta (el CSV no admite dos cosas en una celda): se pinta a mano
	RuleTile.SetTile(LevelManager.laddersTilemap, LevelManager._celda(Vector2i(A.x, 10 - A.y)), LevelManager.instance.ladderTile)
	await delanteDe(A)
	AyudaPruebas.olvidaSonidos()
	Input.action_press("UpArrow")
	await hasta(func(): return en(A.x, A.y - 1))
	Input.action_release("UpArrow")
	comprueba(en(A.x, A.y - 1), "escalera delante de una puerta: sube")
	comprueba(sonidosDePuerta().is_empty(), "escalera delante de una puerta: no suena la puerta (%s)" % [AyudaPruebas.sonidos()])


## Con una sola puerta no hay a dónde ir: ni se mueve ni suena nada
func _unaSolaPuerta() -> void:
	await carga({Vector2i(5, 8): "PL", A: "DR"})
	await delanteDe(A)
	comprueba(pl.isOnDoor, "una sola puerta: delante de ella")
	AyudaPruebas.olvidaSonidos()
	Input.action_press("UpArrow")
	await frames(10)
	Input.action_release("UpArrow")
	comprueba(en(A.x, A.y), "una sola puerta: no se mueve")
	comprueba(sonidosDePuerta().is_empty(), "una sola puerta: no suena la puerta (%s)" % [AyudaPruebas.sonidos()])


## El trigger cuenta lo que tiene Rigidbody2D en Unity (personajes, NPC, rocas) y no el terreno estático
func _contadorDelTrigger() -> void:
	await carga({Vector2i(5, 8): "PL", A: "DR", B: "DR"})
	var p: DoorBehaviour = puerta(1)
	comprueba(not p.isBlocked, "trigger vacío: libre")
	var elementos := []
	for ruta in ["Terrain", "Daemon", "Rock"]:
		var e: Node2D = load("res://scenes/prefabs/%s.tscn" % ruta).instantiate()
		main.add_child(e)
		e.global_position = LevelManager.celdaAMundo(B.x, B.y, 1)
		elementos.append(e)
		await frames(3)
		if ruta == "Terrain":
			comprueba(not p.isBlocked and p.objetosDelante == 0, "terreno delante de la puerta: no la bloquea")
	comprueba(p.isBlocked and p.objetosDelante == 2, "demonio y roca delante: bloqueada (%d)" % p.objetosDelante)
	elementos[1].queue_free()
	await frames(3)
	comprueba(p.isBlocked and p.objetosDelante == 1, "se va el demonio: sigue bloqueada por la roca")
	elementos[2].queue_free()
	await frames(3)
	comprueba(not p.isBlocked and p.objetosDelante == 0, "se va la roca: libre")
	await delanteDe(B)
	comprueba(p.isBlocked, "el jugador delante de la puerta también la bloquea")
	elementos[0].queue_free()
