## Demonios (elementos-de-nivel 4.2; spec level-elements, requisitos Caída de un demonio, Golpe a un demonio o una
## gárgola y Caída a la lava; spec level-gameplay, Contador de enemigos): quieto con apoyo, espera de 0,1 s y caída a
## 30 u/s, apoyos, golpe del personaje, salpicón y descuento. Niveles de usuario hechos a medida, sin dobles.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_demonios.gd
extends SceneTree

const NOMBRE := "demonios"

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

	await _quietoConApoyo()
	await _caida()
	await _apoyoDuranteLaEspera()
	await _apoyos()
	await _golpe()
	await _recargaMientrasMuere()

	await AyudaPruebas.cierra(self, main)
	print("test_demonios: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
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


func demonio(col: int, fila: int) -> DemonBehaviour:
	return AyudaPruebas.instanciaEn("D", col, fila) as DemonBehaviour


## El demonio está alineado en la celda (columna, fila) del CSV
func en(d: Node2D, col: int, fila: int) -> bool:
	return d.global_position.is_equal_approx(LevelManager.celdaAMundo(col, fila, 1))


func pos(d: Node2D) -> Vector2:
	return AyudaPruebas.posUnity(d)


func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


func cuenta(campo: String) -> int:
	return AyudaPruebas.sonidos().count(_clip(campo))


## Pone un terreno roto otra vez como estaba (SetActive(true))
func reactiva(t: Node2D) -> void:
	t.visible = true
	t.process_mode = Node.PROCESS_MODE_INHERIT


# --- Casos ---

## Con una plataforma debajo no se mueve
func _quietoConApoyo() -> void:
	await carga({Vector2i(5, 8): "D"})
	var d := demonio(5, 8)
	await AyudaPruebas.fotogramas(self, 20)
	comprueba(en(d, 5, 8) and d.isStill and not d.isFalling, "quieto con una plataforma debajo (%s)" % pos(d))
	comprueba(not d.hit and d.cuerpo.collision_layer == 1024, "vivo, en la capa Demons")


## Al romper el terreno de debajo espera 0,1 s y cae a 30 u/s, encadenando celdas, hasta el suelo
func _caida() -> void:
	await carga({Vector2i(5, 6): "D", Vector2i(5, 7): "T"})
	var d := demonio(5, 6)
	var t := AyudaPruebas.instanciaEn("T", 5, 7)
	await AyudaPruebas.fotogramas(self, 5)
	comprueba(en(d, 5, 6), "no cae con el terreno debajo")
	t.call("Dissolve")
	var y0 := pos(d).y
	var empieza := -1.0
	var anterior := y0
	var pasos: Array[float] = []
	for i in 40:
		await process_frame
		var y := pos(d).y
		if empieza < 0 and y < y0:
			empieza = GameManager.time - d.initialTime
		if y < anterior:
			pasos.append(anterior - y)
		anterior = y
		if d.isStill and en(d, 5, 8):
			break
	comprueba(empieza >= 0.1 - 1e-4 and empieza <= 0.14, "espera unos 0,1 s antes de caer (%.3f)" % empieza)
	comprueba(pasos.size() > 0, "cae")
	if pasos.size() > 0:
		cerca(pasos[0], 0.6, "primer paso a 30 u/s")
		cerca(pasos.slice(0, pasos.size() - 1).max(), 0.6, "pasos de 0,6 sin parar en cada celda")
		cerca(pasos.slice(0, pasos.size() - 1).min(), 0.6, "pasos de 0,6 sin parar en cada celda (mínimo)")
	comprueba(en(d, 5, 8) and d.isStill, "se apoya en el suelo en (5, 8) (%s)" % pos(d))
	await AyudaPruebas.fotogramas(self, 5)
	comprueba(en(d, 5, 8), "se queda en (5, 8)")


## Si durante la espera vuelve a tener apoyo, se queda quieto
func _apoyoDuranteLaEspera() -> void:
	await carga({Vector2i(5, 6): "D", Vector2i(5, 7): "T"})
	var d := demonio(5, 6)
	var t := AyudaPruebas.instanciaEn("T", 5, 7)
	await AyudaPruebas.fotogramas(self, 5)
	t.call("Dissolve")
	await AyudaPruebas.fotogramas(self, 2)
	comprueba(d.isFalling and en(d, 5, 6), "esperando para caer")
	reactiva(t)
	await AyudaPruebas.fotogramas(self, 15)
	comprueba(en(d, 5, 6) and d.isStill and not d.isFalling, "con apoyo durante la espera, quieto (%s)" % pos(d))


## Se apoya en escalera (en ella o encima), roca, terreno, otro NPC y personaje (también por los rayos de las
## esquinas); sin nada debajo cae hasta el suelo
func _apoyos() -> void:
	for codigo in ["L", "R", "T", "D", "PL", ""]:
		var celdas := {Vector2i(5, 7): "D"}
		if codigo != "":
			celdas[Vector2i(5, 8)] = codigo
		await carga(celdas)
		var d := demonio(5, 7)
		await AyudaPruebas.fotogramas(self, 20)
		if codigo == "":
			comprueba(en(d, 5, 8), "sin nada debajo cae a (5, 8) (%s)" % pos(d))
		else:
			comprueba(en(d, 5, 7), "%s debajo: no cae (%s)" % [codigo, pos(d)])
	# Dentro de una escalera, sin nada debajo hasta el suelo: el CSV no admite dos códigos en una celda, así que se
	# copia en la celda del demonio el tile de una escalera del nivel y se crea el demonio después
	await carga({Vector2i(2, 5): "L"})
	var escaleras := get_first_node_in_group("LaddersTileMap") as TileMapLayer
	var origen := DeteccionRejilla.celdaGodot(escaleras, DeteccionRejilla.aUnity(LevelManager.celdaAMundo(2, 5, 1)))
	var destino := DeteccionRejilla.celdaGodot(escaleras, DeteccionRejilla.aUnity(LevelManager.celdaAMundo(5, 5, 1)))
	comprueba(escaleras.get_cell_source_id(origen) >= 0, "hay escalera en (2, 5)")
	escaleras.set_cell(destino, escaleras.get_cell_source_id(origen), escaleras.get_cell_atlas_coords(origen), escaleras.get_cell_alternative_tile(origen))
	var e := LevelManager.Instantiate(LevelManager.instance.demonPrefab, LevelManager.celdaAMundo(5, 5, 1)) as DemonBehaviour
	await AyudaPruebas.fotogramas(self, 20)
	comprueba(e.isOnLadder and en(e, 5, 5), "en una escalera: no cae (%s)" % pos(e))
	e.free()
	# Personaje desplazado 1,5 unidades a un lado: solo lo ven los rayos de las esquinas
	for lado in [1.5, -1.5]:
		await carga({Vector2i(5, 7): "D", Vector2i(5, 8): "PL"})
		var g := demonio(5, 7)
		pl.global_position += Vector2(lado * 16.0, 0)
		await AyudaPruebas.fotogramas(self, 20)
		comprueba(en(g, 5, 7), "personaje debajo, desplazado %+.1f: no cae (%s)" % [lado, pos(g)])
	# Desplazado 2 unidades (en la celda de al lado): ya no lo ve ningún rayo
	await carga({Vector2i(5, 7): "D", Vector2i(5, 8): "PL"})
	var k := demonio(5, 7)
	pl.global_position += Vector2(2.0 * 16.0, 0)
	await AyudaPruebas.fotogramas(self, 20)
	comprueba(en(k, 5, 8) or not en(k, 5, 7), "personaje en la celda de al lado: cae (%s)" % pos(k))


## El personaje golpea un demonio: deja de bloquear al momento y el personaje avanza a su celda; solo atiende el
## primer golpe; suenan el impacto y el grito; salta a los 0,1 s y gira en el sentido del golpe; al bajar de
## y = 2,5 salpica una vez; a los 1,8 s del golpe se desactiva y se descuenta, con el texto actualizado
func _golpe() -> void:
	await carga({Vector2i(4, 8): "PL", Vector2i(5, 8): "D", Vector2i(10, 8): "D"})
	var d := demonio(5, 8)
	await AyudaPruebas.fotogramas(self, 30)
	comprueba(LevelManager.demonsAlive == 2, "dos demonios vivos (%d)" % LevelManager.demonsAlive)
	var texto := LevelManager.demonsText.text
	AyudaPruebas.olvidaSonidos()
	Input.action_press("RightArrow")
	await process_frame
	Input.action_release("RightArrow")
	var t0 := GameManager.time
	comprueba(d.hit, "golpeado")
	comprueba(cuenta("deathImpactDemonClip") == 1 and cuenta("screamDemonClip") == 1, "suenan el impacto y el grito (%s)" % [AyudaPruebas.sonidos()])
	var s := AyudaPruebas.sonidos()
	comprueba(s.find(_clip("deathImpactDemonClip")) < s.find(_clip("screamDemonClip")), "primero el impacto y después el grito")
	d.GoToHeavenOrHell(-1)
	comprueba(cuenta("deathImpactDemonClip") == 1, "solo atiende el primer golpe")
	# Salto a los 0,1 s del golpe
	var salto := -1.0
	var y0 := pos(d).y
	for i in 20:
		await process_frame
		if pos(d).y > y0 + 1e-4:
			salto = GameManager.time - t0
			break
	comprueba(salto >= 0.1 - 1e-4 and salto <= 0.14, "salta a los 0,1 s (%.3f)" % salto)
	# El personaje avanza a la celda del demonio: ya no bloquea
	await AyudaPruebas.fotogramas(self, 10)
	comprueba(pl.global_position.is_equal_approx(AyudaPruebas.celda(5, 8)), "el personaje avanza a (5, 8) (%s)" % AyudaPruebas.posUnity(pl))
	await AyudaPruebas.fotogramas(self, 10)
	comprueba(d.rotation > 0.1, "gira en sentido horario, el del golpe (%.3f)" % d.rotation)
	# Salpicón y descuento
	var desactivado := -1.0
	for i in 120:
		await process_frame
		if desactivado < 0 and not d.visible:
			desactivado = GameManager.time - t0
			break
	comprueba(cuenta("splashDemonClip") == 1, "el chapoteo suena una vez (%d)" % cuenta("splashDemonClip"))
	var salpicones := main.get_children().filter(func(e): return e is ParticulasUnity)
	comprueba(salpicones.size() == 2, "dos salpicones (%d)" % salpicones.size())
	comprueba(desactivado >= 1.8 - 1e-4 and desactivado <= 1.84, "se desactiva a los 1,8 s (%.3f)" % desactivado)
	comprueba(d.process_mode == Node.PROCESS_MODE_DISABLED, "sin proceso")
	comprueba(LevelManager.demonsAlive == 1, "queda un demonio (%d)" % LevelManager.demonsAlive)
	comprueba(LevelManager.demonsText.text != texto and LevelManager.demonsText.text.ends_with("1"), "texto actualizado (%s)" % LevelManager.demonsText.text)


## Recargar el nivel en el fotograma en que un NPC del nivel viejo termina de morir no descuenta un demonio del
## nivel nuevo: las instancias viejas dejan de procesarse en cuanto se borra el nivel
func _recargaMientrasMuere() -> void:
	var celdas := {Vector2i(4, 8): "PL", Vector2i(7, 8): "D", Vector2i(10, 8): "D"}
	await carga(celdas)
	var d := demonio(7, 8)
	await process_frame # process_frame llega antes de los _process de los nodos
	d.invoca(d.desactivaYRestaDemon, 0.0) # vence en el _process de este mismo fotograma
	LevelManager.cargaYDibujaNivelFromEditor(7)
	comprueba(not is_instance_valid(d) or d.process_mode == Node.PROCESS_MODE_DISABLED, "la instancia vieja deja de procesarse")
	await AyudaPruebas.fotogramas(self, 5)
	comprueba(LevelManager.demonsAlive == 2, "el nivel nuevo conserva sus dos demonios (%d)" % LevelManager.demonsAlive)
	comprueba(LevelManager.levelInGameStatus == 0, "el nivel nuevo sigue en curso (%d)" % LevelManager.levelInGameStatus)
