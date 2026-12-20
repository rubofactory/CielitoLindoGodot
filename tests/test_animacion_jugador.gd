## Animación y sonidos del personaje (movimiento-jugador 5.1; design D4; spec player-movement, requisitos
## Animación del personaje y Sonidos del personaje): máquina de estados de Player.controller en código, eventos de
## las animaciones y sonido de aterrizaje.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_animacion_jugador.gd
extends SceneTree

const NOMBRE := "animacion_jugador"
const DT := 0.02

## Transiciones de Player.controller copiadas de .port/animaciones.md (no del script): origen, destino, condiciones
const CONTROLLER := [
	["Stand", "Falling", {"IsFalling": true}],
	["Stand", "Climbing", {"IsOnLadder": true, "IsMovingUpOrDown": true}],
	["Stand", "StandUnderRock", {"IsUnderRock": true}],
	["Stand", "StandClimbing", {"IsOnLadder": true, "IsMovingUpOrDown": false, "IsGrounded": false}],
	["Stand", "Walking", {"IsMovingRightOrLeft": true, "IsGrounded": true}],
	["Stand", "StandNoScythe", {"NoControl": true}],
	["Falling", "Stand", {"IsGrounded": true}],
	["Climbing", "Stand", {"IsGrounded": true}],
	["Climbing", "Falling", {"IsFalling": true}],
	["Climbing", "StandClimbing", {"IsMovingUpOrDown": false}],
	["StandUnderRock", "Stand", {"IsUnderRock": false}],
	["StandUnderRock", "StandUnderRockNoScythe", {"NoControl": true, "IsUnderRock": true}],
	["StandClimbing", "Stand", {"IsGrounded": true}],
	["StandClimbing", "Falling", {"IsFalling": true}],
	["StandClimbing", "Climbing", {"IsMovingUpOrDown": true}],
	["StandClimbing", "StandClimbingNoScythe", {"NoControl": true}],
	["Walking", "Stand", {"IsMovingRightOrLeft": false, "IsGrounded": true}],
	["Walking", "Falling", {"IsFalling": true}],
	["Walking", "StandClimbing", {"IsOnLadder": true, "IsGrounded": false}],
	["Attack", "Stand", {"AttackEnd": true}],
	["StandNoScythe", "Stand", {"NoControl": false}],
	["StandClimbingNoScythe", "StandClimbing", {"NoControl": false}],
	["StandUnderRockNoScythe", "StandUnderRock", {"NoControl": false, "IsUnderRock": true}],
	["StandUnderRockNoScythe", "Stand", {"IsUnderRock": false}],
]
## Con todos los parámetros en false (y en NoControl false), lo que hace cada estado
const SIN_PARAMETROS := {"Stand": "Stand", "Falling": "Falling", "Climbing": "StandClimbing",
		"StandUnderRock": "Stand", "StandClimbing": "StandClimbing", "Walking": "Walking", "Attack": "Attack",
		"StandNoScythe": "Stand", "StandClimbingNoScythe": "StandClimbing", "StandUnderRockNoScythe": "Stand"}
const BOOLS := ["IsFalling", "IsGrounded", "IsOnLadder", "IsUnderRock", "IsMovingUpOrDown", "IsMovingRightOrLeft",
		"NoControl"]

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

	await _maquinaDeEstados()
	await _ataqueEnPartida()
	await _sinControl()
	await _giroDelSprite()
	await _sonidos()

	await AyudaPruebas.cierra(self, main)
	print("test_animacion_jugador: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

func carga(celdas: Dictionary, dobles: Dictionary = {}) -> void:
	for a in ["RightArrow", "LeftArrow", "UpArrow", "DownArrow"]:
		Input.action_release(a)
	var r := {}
	for col in range(1, 14):
		r[Vector2i(col, 9)] = "P"
	r.merge(celdas, true)
	await AyudaPruebas.cargaNivel(self, carpeta, 1, r, dobles)
	GameManager.setPlayerControlIDToMainPlayer()
	await frames(30)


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


func en(col: int, fila: int) -> bool:
	return pl.global_position.distance_to(AyudaPruebas.celda(col, fila)) < 0.001


## Pone el Animator en un estado con los parámetros dados (el resto en false y sin triggers) y lo evalúa una vez
func evalua(estado: String, parametros: Dictionary) -> void:
	pl.estadoAnimator = estado
	pl.animator.play(estado)
	for b in BOOLS:
		pl.parametrosAnimator[b] = false
	pl.parametrosAnimator["Attack"] = false
	pl.parametrosAnimator["AttackEnd"] = false
	for p in parametros:
		pl.parametrosAnimator[p] = parametros[p]
	pl._evaluaAnimator()


## Sonidos de la Muerte (fuente deathSource) apuntados: [método, tono]
func sonidosMuerte() -> Array:
	return AyudaPruebas.registroDeSonidos().filter(func(r): return r[0] == "deathSource").map(func(r): return [r[2], r[3]])


# --- Casos ---

## Cada transición del controller con sus parámetros, AnyState -> Attack, triggers que se consumen y una sola
## transición por evaluación. Sin Update del personaje, que pisaría los parámetros
func _maquinaDeEstados() -> void:
	pl.set_process(false)
	for t in CONTROLLER:
		evalua(t[0], t[2])
		comprueba(pl.estadoAnimator == t[1], "%s -> %s con %s: queda en %s" % [t[0], t[1], t[2], pl.estadoAnimator])
		comprueba(pl.animator.current_animation == t[1], "%s -> %s: suena el clip %s" % [t[0], t[1], pl.animator.current_animation])
		# Con cualquiera de sus condiciones al revés, la transición no se dispara
		for c in t[2]:
			var otra: Dictionary = t[2].duplicate()
			otra[c] = not otra[c]
			evalua(t[0], otra)
			comprueba(pl.estadoAnimator != t[1], "%s -> %s no debe dispararse con %s" % [t[0], t[1], otra])
	for estado in SIN_PARAMETROS:
		evalua(estado, {})
		comprueba(pl.estadoAnimator == SIN_PARAMETROS[estado], "%s sin parámetros: queda en %s" % [estado, pl.estadoAnimator])
	# AnyState -> Attack desde cualquier estado, consumiendo el trigger
	for estado in SIN_PARAMETROS:
		evalua(estado, {"Attack": true, "IsFalling": true, "NoControl": true})
		comprueba(pl.estadoAnimator == "Attack", "AnyState -> Attack desde %s (%s)" % [estado, pl.estadoAnimator])
		comprueba(pl.parametrosAnimator["Attack"] == false, "AnyState -> Attack desde %s: consume el trigger" % estado)
	# Attack -> Attack reinicia el clip
	evalua("Attack", {})
	pl.animator.advance(0.1)
	comprueba(pl.animator.current_animation_position > 0.09, "Attack avanzado")
	pl.SetTrigger("Attack")
	pl._evaluaAnimator()
	comprueba(pl.estadoAnimator == "Attack" and pl.animator.current_animation_position < 0.01,
			"Attack -> Attack: vuelve a empezar (%s)" % pl.animator.current_animation_position)
	# Attack -> Stand consume AttackEnd
	evalua("Attack", {"AttackEnd": true})
	comprueba(pl.estadoAnimator == "Stand" and pl.parametrosAnimator["AttackEnd"] == false, "Attack -> Stand consume AttackEnd")
	# Un trigger que no usa ninguna transición del estado se queda activado
	evalua("Stand", {"AttackEnd": true})
	comprueba(pl.estadoAnimator == "Stand" and pl.parametrosAnimator["AttackEnd"] == true, "AttackEnd en Stand: sigue activado")
	# Una sola transición por evaluación: Stand -> Falling, y Falling -> Stand no se evalúa hasta la siguiente
	evalua("Stand", {"IsFalling": true, "IsGrounded": true})
	comprueba(pl.estadoAnimator == "Falling", "una transición por fotograma: Stand -> Falling (%s)" % pl.estadoAnimator)
	pl._evaluaAnimator()
	comprueba(pl.estadoAnimator == "Stand", "en la evaluación siguiente: Falling -> Stand")
	# Al activarse el nodo, el Animator vuelve a Stand con los parámetros por defecto
	evalua("Walking", {"IsGrounded": true, "IsMovingRightOrLeft": true})
	pl.propagate_notification(Node.NOTIFICATION_ENABLED)
	comprueba(pl.estadoAnimator == "Stand" and pl.parametrosAnimator["IsGrounded"] == false, "OnEnable: Animator reiniciado")
	pl.set_process(true)


## En partida: el golpe a una roca pone Attack y, al acabar el clip (evento setTriggerAttackEnd), vuelve a Stand
func _ataqueEnPartida() -> void:
	await carga({Vector2i(3, 8): "PL", Vector2i(4, 8): "R"}, {"R": DoblesElementos.Roca})
	comprueba(pl.estadoAnimator == "Stand", "de pie: Stand")
	Input.action_press("RightArrow")
	await process_frame
	Input.action_release("RightArrow")
	comprueba(pl.estadoAnimator == "Attack" and pl.animator.current_animation == "Attack", "golpe: Attack")
	var t := await hasta(func(): return pl.estadoAnimator != "Attack") + DT
	comprueba(pl.estadoAnimator == "Stand", "al acabar el ataque: Stand (%s)" % pl.estadoAnimator)
	entre(t, 0.16, 0.24, "el ataque dura su clip hasta el evento (0,17 s)")
	# Roca encima: aguantando la roca
	await carga({Vector2i(3, 8): "PL", Vector2i(3, 7): "R"})
	comprueba(pl.estadoAnimator == "StandUnderRock", "roca encima: StandUnderRock (%s)" % pl.estadoAnimator)
	# Andando, cayendo y en escalera
	await carga({Vector2i(3, 8): "PL", Vector2i(8, 8): "L", Vector2i(8, 7): "L"})
	Input.action_press("RightArrow")
	await frames(3)
	comprueba(pl.estadoAnimator == "Walking", "andando: Walking (%s)" % pl.estadoAnimator)
	await hasta(func(): return en(8, 8) and pl.isStill)
	Input.action_release("RightArrow")
	Input.action_press("UpArrow")
	# Al pie de la escalera, con suelo debajo, cuenta como apoyado (IsGrounded) hasta subir una unidad: entonces
	# IsMovingUpOrDown pasa a true y empieza Climbing, como en el original
	await frames(7)
	comprueba(pl.estadoAnimator == "Climbing", "subiendo: Climbing (%s)" % pl.estadoAnimator)
	await hasta(func(): return en(8, 7) and pl.isStill)
	Input.action_release("UpArrow")
	await frames(3)
	comprueba(pl.estadoAnimator == "StandClimbing", "quieto en la escalera: StandClimbing (%s)" % pl.estadoAnimator)
	pl.global_position = AyudaPruebas.celda(5, 4)
	await frames(8)
	comprueba(pl.estadoAnimator == "Falling", "cayendo: Falling (%s)" % pl.estadoAnimator)
	await hasta(func(): return en(5, 8))
	await frames(2)
	comprueba(pl.estadoAnimator == "Stand", "al aterrizar: Stand (%s)" % pl.estadoAnimator)


## Sin el control: de pie, en escalera o aguantando, sin guadaña
func _sinControl() -> void:
	for caso in [[{Vector2i(3, 8): "PL"}, "StandNoScythe"],
			[{Vector2i(3, 8): "PL", Vector2i(3, 7): "R"}, "StandUnderRockNoScythe"]]:
		await carga(caso[0])
		GameManager.setPlayerControlIDToNoControl()
		await frames(3)
		comprueba(pl.estadoAnimator == caso[1], "sin control: %s (%s)" % [caso[1], pl.estadoAnimator])
		GameManager.setPlayerControlIDToMainPlayer()
		await frames(3)
		comprueba(pl.estadoAnimator in ["Stand", "StandUnderRock"], "con el control otra vez: con guadaña (%s)" % pl.estadoAnimator)
	await carga({Vector2i(4, 8): "PL", Vector2i(3, 7): "L", Vector2i(3, 6): "L"})
	pl.global_position = AyudaPruebas.celda(3, 7) # en la escalera, sin suelo debajo
	await frames(3)
	Input.action_press("UpArrow")
	await hasta(func(): return en(3, 6) and pl.isStill)
	Input.action_release("UpArrow")
	await frames(3)
	comprueba(pl.estadoAnimator == "StandClimbing", "quieto en la escalera: StandClimbing (%s)" % pl.estadoAnimator)
	GameManager.setPlayerControlIDToNoControl()
	await frames(3)
	comprueba(pl.estadoAnimator == "StandClimbingNoScythe", "sin control en la escalera: StandClimbingNoScythe (%s)" % pl.estadoAnimator)
	GameManager.setPlayerControlIDToMainPlayer()


## El personaje mira hacia el último lado al que se movió (escala X)
func _giroDelSprite() -> void:
	await carga({Vector2i(5, 8): "PL"})
	Input.action_press("LeftArrow")
	await hasta(func(): return en(4, 8) and pl.isStill)
	Input.action_release("LeftArrow")
	await frames(5)
	comprueba(pl.scale.x == -1.0 and pl.direction == -1, "tras ir a la izquierda: mira a la izquierda")
	await frames(30)
	Input.action_press("RightArrow")
	await hasta(func(): return en(5, 8) and pl.isStill)
	Input.action_release("RightArrow")
	comprueba(pl.scale.x == 1.0 and pl.direction == 1, "tras ir a la derecha: mira a la derecha")


## Pasos al andar (tono 0,9-1,1), escalera al subir (0,7-0,8) y aterrizaje al apoyarse tras una caída (Play, tono 1).
## Como en el original, el suelo se detecta 0,6 unidades antes de llegar (la casilla de debajo de los pies) y,
## mientras sigue cayendo, cada fotograma vuelve a empezar el clip con Play: se oye un solo aterrizaje.
func _sonidos() -> void:
	await carga({Vector2i(3, 8): "PL", Vector2i(8, 8): "L", Vector2i(8, 7): "L"})
	AyudaPruebas.olvidaSonidos()
	await frames(20)
	comprueba(sonidosMuerte().is_empty(), "de pie: sin sonidos (%s)" % [sonidosMuerte()])
	Input.action_press("RightArrow")
	await hasta(func(): return en(8, 8) and pl.isStill)
	Input.action_release("RightArrow")
	var pasos := sonidosMuerte().filter(func(s): return s[0] == "PlayOneShot" and s[1] >= 0.9 and s[1] <= 1.1)
	comprueba(pasos.size() >= 2, "andando cinco celdas: pasos (%s)" % [sonidosMuerte()])
	AyudaPruebas.olvidaSonidos()
	Input.action_press("UpArrow")
	await hasta(func(): return en(8, 6) and pl.isStill)
	Input.action_release("UpArrow")
	var escalera := sonidosMuerte().filter(func(s): return s[0] == "PlayOneShot" and s[1] >= 0.7 and s[1] <= 0.8)
	comprueba(escalera.size() >= 1, "subiendo: sonido de escalera (%s)" % [sonidosMuerte()])
	# Caída de dos celdas: un solo aterrizaje, al apoyarse
	await frames(5)
	pl.global_position = AyudaPruebas.celda(3, 6)
	AyudaPruebas.olvidaSonidos()
	await hasta(func(): return en(3, 7))
	comprueba(sonidosMuerte().is_empty(), "cayendo: sin aterrizaje todavía (%s)" % [sonidosMuerte()])
	await hasta(func(): return en(3, 8))
	var alLlegar := sonidosMuerte().size()
	await frames(20)
	var aterrizajes := sonidosMuerte().filter(func(s): return s[0] == "Play" and is_equal_approx(s[1], 1.0))
	comprueba(aterrizajes.size() >= 1 and aterrizajes.size() <= 4 and aterrizajes.size() == sonidosMuerte().size(),
			"caída de dos celdas: aterrizaje con tono normal en los últimos fotogramas (%s)" % [sonidosMuerte()])
	comprueba(sonidosMuerte().size() == alLlegar, "apoyado: el aterrizaje no vuelve a sonar (%s)" % [sonidosMuerte()])
