## Prueba del dibujo y la navegación de niveles en Main (main-escena-y-niveles 5.2-5.4): specs level-display,
## level-gameplay (inicio, siguiente, anterior, siguiente sin completar, escena al entrar) y level-format.
## Los valores esperados salen de NivelesPC.csv y del C# del original leídos a mano.
## godot --headless --path . --script res://tests/test_dibujo_nivel.gd
extends SceneTree

const PX := 16.0
var fallos := 0
var main: Node2D
var lm: LevelManager


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func cerca(a: Vector2, b: Vector2, msg: String) -> void:
	comprueba(a.distance_to(b) < 0.01, "%s: %s, se esperaba %s" % [msg, a, b])


## Posición de Unity (unidades, y hacia arriba) -> Godot
func u(x: float, y: float) -> Vector2:
	return Vector2(x * PX, -y * PX)


## Celda de Unity -> Godot
func c(x: int, y: int) -> Vector2i:
	return Vector2i(x, -y - 1)


func estado(nivel: int, resuelto: bool) -> void:
	var s := LevelStatus.new()
	s.levelState = LevelManager.LevelResolution.Resolved if resuelto else LevelManager.LevelResolution.Pending
	LevelManager.levelStatusArray[nivel - 1] = s


func progreso_con(resueltos: Array) -> void:
	var arr: Array = []
	arr.resize(300)
	for n in resueltos:
		var s := LevelStatus.new()
		s.levelState = LevelManager.LevelResolution.Resolved
		arr[n - 1] = s
	PersistenceManager.instance.GuardarProgresoDeNiveles(arr, 1)


## Abre Main como al venir del título, con el nivel actual y la pantalla indicados, y espera a su Start
func abre_main(nivel: int, pantalla: GameManager.GameState) -> void:
	if is_instance_valid(main):
		await AyudaPruebas.cierra(self, main)
	GameManager.currentLevel = nivel
	GameManager.currentLevelLeidoDelProgreso = true
	GameManager.currentGameState = pantalla
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	lm = LevelManager.instance
	main.get_node("GameInputManager").set_process(false) # sin teclas en esta prueba


func instancias(escena: String) -> Array:
	var r := []
	for n in main.get_children():
		if n.scene_file_path.ends_with("/" + escena + ".tscn") and not n.is_queued_for_deletion():
			r.append(n)
	return r


func _initialize() -> void:
	AyudaPruebas.carpetaDeDatos("dibujo_nivel")
	PlayerPrefs.Recargar("user://tests/dibujo_nivel/PlayerPrefs.cfg")
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()
	GameManager.arcadeMode = false
	GameManager.gameLicense = GameManager.GameLicense.Pay
	GameManager.nivelMax = GameManager.calculateNivelMax()
	comprueba(GameManager.nivelMax == 200, "200 niveles en la versión de pago (%d)" % GameManager.nivelMax)

	await _nivel_1()
	await _nivel_200_y_vuelta()
	await _ultimo_nivel_cargado()
	await _navegacion()
	await _pantallas_al_entrar()
	await _juego_completado() # el último: cambia de escena
	await AyudaPruebas.paraSonidos(self)
	if fallos == 0:
		print("test_dibujo_nivel: OK")
	quit(1 if fallos > 0 else 0)


# --- level-display y level-gameplay: nivel 1 ---

func _nivel_1() -> void:
	await abre_main(1, GameManager.GameState.InGame)
	comprueba(LevelManager.nivel == 1, "nivel 1")
	# Fuera del modo arcade, Start oculta su UI (temporizador, trueno y número de truenos)
	comprueba(LevelManager.arcadeUIDisponible, "Main tiene la UI del arcade")
	comprueba(not LevelManager.timerText.visible and not LevelManager.thunderImage.visible
			and not LevelManager.numberOfThundersText.visible and not LevelManager.addedTimeText.visible,
			"UI del arcade oculta fuera del modo arcade")
	# Jugador en la fila 5, columna 4: celda (4, 5), pies en el borde inferior (centro x, y de abajo)
	var p: Node2D = main.get_node("Player")
	cerca(p.global_position, u(4 * 2 + 1, 5 * 2), "jugador del nivel 1")
	# Roca en la fila 5, columna 8: centro de la celda (8, 5)
	var rocas := instancias("Rock")
	comprueba(rocas.size() == 1, "una roca (%d)" % rocas.size())
	if rocas.size() == 1:
		cerca(rocas[0].global_position, u(8 * 2 + 1, 5 * 2 + 1), "roca del nivel 1")
	# Fondo detrás de la roca
	comprueba(RuleTile.GetTile(LevelManager.backgroundTilemap, c(8, 5)) == "Background_Grey", "fondo bajo la roca")
	# Recuentos del CSV: 2 velas, 1 marca, 1 montón de huesos, 2 demonios
	comprueba(instancias("Candle(CD)").size() == 2 and instancias("HailMark(M1)").size() == 1
			and instancias("pileOfBonesSmall(POBS)").size() == 1 and instancias("Daemon").size() == 2, "elementos del nivel 1")
	# Orden de creación (afecta al orden de los _ready): rocas, puertas, velas, marcas, telarañas, huesos, terreno,
	# demonios, gárgolas y santos
	var orden := []
	for n in main.get_children():
		var f := n.scene_file_path.get_file().get_basename()
		if f in ["Rock", "Door", "Candle(CD)", "HailMark(M1)", "pileOfBonesSmall(POBS)", "Terrain", "Daemon", "Gargoyle", "Saint"]:
			orden.append(f)
	comprueba(orden == ["Rock", "Candle(CD)", "Candle(CD)", "HailMark(M1)", "pileOfBonesSmall(POBS)", "Daemon", "Daemon"],
			"orden de creación: %s" % [orden])
	# 111 plataformas del nivel en la zona de juego (x 1-13, y 1-10), con el sprite de sus reglas
	var plataformas := 0
	for x in range(1, 14):
		for y in range(1, 11):
			if RuleTile.GetTile(LevelManager.platformTilemap, c(x, y)) == "PlatformsRuleTileGrey":
				plataformas += 1
	comprueba(plataformas == 111, "111 plataformas (%d)" % plataformas)
	_compruebaReglas("nivel 1")
	# Sin CP: el segundo jugador está aparcado en la celda (-2, 12), oculto y sin procesar
	var cp: Node2D = main.get_node("CoPlayer")
	cerca(cp.global_position, u(-2 * 2 + 1, 12 * 2), "co-jugador aparcado")
	comprueba(not cp.visible and not cp.can_process(), "co-jugador inactivo")
	comprueba(not LevelManager.levelHasCoPlayer(), "levelHasCoPlayer false")
	# Textos (castellano) y control
	comprueba(LevelManager.levelText.text == "Nivel: 1", "texto de nivel: '%s'" % LevelManager.levelText.text)
	comprueba(LevelManager.demonsText.text == "Daemons: 2", "texto de demonios: '%s'" % LevelManager.demonsText.text)
	comprueba(GameManager.playerControlID == GameInputManager.PlayerControlID.MainPlayer, "control del jugador principal")
	comprueba(not LevelManager.levelCompletedTextMeshRenderer.visible, "sin rótulo de nivel completado")
	comprueba(LevelManager.levelStatusText.text == "Level Status: In progress", "estado del nivel")


## Cada plataforma de la zona de juego tiene el sprite que le dan sus reglas (refresco de vecinas al cambiar)
func _compruebaReglas(cuando: String) -> void:
	var capa := LevelManager.platformTilemap
	var mal := 0
	for x in range(-1, 17):
		for y in range(-1, 13):
			var celda := c(x, y)
			if RuleTile.GetTile(capa, celda) == "":
				continue
			if capa.get_cell_source_id(celda) != RuleTile.SpriteSegunReglas(capa, celda):
				mal += 1
	comprueba(mal == 0, "%s: %d plataformas con un sprite distinto del de sus reglas" % [cuando, mal])


# --- Nivel 200 (co-jugador) y vuelta al 1 sin restos ---

func _nivel_200_y_vuelta() -> void:
	LevelManager.nivel = 200
	LevelManager.cargaYDibujaNivel()
	var cp: Node2D = main.get_node("CoPlayer")
	cerca(cp.global_position, u(7 * 2 + 1, 9 * 2), "co-jugador del nivel 200 en la celda (7, 9)")
	comprueba(cp.visible and cp.can_process(), "co-jugador activo")
	comprueba(cp.self_modulate.is_equal_approx(Color(1, 0.92156863, 0.015686275, 1)), "co-jugador amarillo")
	cerca(main.get_node("Player").global_position, u(2 * 2 + 1, 2 * 2), "jugador del nivel 200 (fila 8, columna 2)")
	comprueba(LevelManager.demonsAlive == 53 and LevelManager.demonsText.text == "Daemons: 53", "53 demonios")
	await process_frame
	comprueba(instancias("Daemon").size() == 53 and instancias("Rock").size() == 18, "elementos del nivel 200")
	comprueba(instancias("Candle(CD)").is_empty(), "del nivel 1 no queda nada")
	_compruebaReglas("nivel 200")
	# Del 200 al 1
	LevelManager.nivel = 1
	LevelManager.cargaYDibujaNivel()
	await process_frame
	comprueba(instancias("Daemon").size() == 2 and instancias("Rock").size() == 1 and instancias("Candle(CD)").size() == 2,
			"tras volver al 1 solo están sus elementos")
	comprueba(not cp.visible and not cp.can_process(), "co-jugador inactivo otra vez")
	comprueba(RuleTile.GetTile(LevelManager.platformTilemap, c(7, 9)) == "PlatformsRuleTileGrey", "plataforma del nivel 1 en (7, 9)")
	_compruebaReglas("vuelta al nivel 1")
	# clearLevel deja la columna 14 (y la fila 0 de la línea separadora): fondo fuera de la zona 1-13 x 1-10
	LevelManager.clearLevel()
	comprueba(RuleTile.GetTile(LevelManager.backgroundTilemap, c(14, 5)) == "Background_Grey", "columna 14 sigue pintada")
	comprueba(RuleTile.GetTile(LevelManager.backgroundTilemap, c(13, 5)) == "", "columna 13 borrada")
	comprueba(RuleTile.GetTile(LevelManager.platformTilemap, c(1, 1)) == "", "plataformas de la zona borradas")
	await process_frame
	comprueba(instancias("Daemon").is_empty() and LevelManager.demonsAlive == 0, "clearLevel destruye las instancias")
	comprueba(LevelManager.demonsText.text == "Daemons: 0", "clearLevel pone los demonios a 0")
	LevelManager.levelDTO = null


# --- level-format: último nivel cargado ---

func _ultimo_nivel_cargado() -> void:
	progreso_con([1, 2])
	LevelManager.levelStatusArray = PersistenceManager.instance.CargarProgresoDeNiveles().levelStatusArray
	LevelManager.nivel = 9
	LevelManager.cargaYDibujaNivel()
	var d := PersistenceManager.instance.CargarProgresoDeNiveles()
	comprueba(d.lastLevelLoaded == 9, "último nivel cargado 9 (%d)" % d.lastLevelLoaded)
	comprueba(d.levelStatusArray[0] != null and d.levelStatusArray[0].levelState == LevelManager.LevelResolution.Resolved
			and d.levelStatusArray[1].levelState == LevelManager.LevelResolution.Resolved, "conserva los resueltos")
	# Modo arcade: no cambia
	GameManager.arcadeMode = true
	LevelManager.cargaNivelDesdeCsv(12, false)
	GameManager.arcadeMode = false
	comprueba(PersistenceManager.instance.CargarProgresoDeNiveles().lastLevelLoaded == 9, "arcade: el progreso no cambia")
	# Nivel de usuario 3 (fichero de prueba), en inglés: no cambia y el texto es "Level: U3"
	var f := FileAccess.open(PersistenceManager.instance.carpetaDatos.path_join("U3.csv"), FileAccess.WRITE)
	f.store_string("3,P,P,P,P,P,P,P,P,P,P,P,P,P,\n3,P,PL,,,,D,,,,,,CP,P,\n3,P,P,P,P,P,P,P,P,P,P,P,P,P,\n")
	f.close()
	I18n.idiomaDelSistemaForzado = "en"
	I18n.LoadLanguage()
	LevelManager.cargaYDibujaNivelFromEditor(3)
	comprueba(LevelManager.levelText.text == "Level: U3", "nivel de usuario en inglés: '%s'" % LevelManager.levelText.text)
	comprueba(LevelManager.loadFromEditor and LevelManager.demonsAlive == 1, "nivel de usuario cargado")
	comprueba(PersistenceManager.instance.CargarProgresoDeNiveles().lastLevelLoaded == 9, "nivel de usuario: el progreso no cambia")
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()


# --- level-gameplay: siguiente, anterior y siguiente sin completar ---

func _navegacion() -> void:
	# Del 200 al 1 con el nivel 4 sin resolver; el recuadro del selector pasa al 1
	for n in range(1, 201):
		estado(n, n != 4)
	LevelManager.nivel = 200
	LevelManager.siguienteNivel()
	comprueba(LevelManager.nivel == 1 and LevelManager.levelText.text == "Nivel: 1", "del 200 al 1")
	cerca(lm.selector.global_position, lm.getPosicionCursor(1), "selector en el nivel 1")
	comprueba(SceneManager.ultimaEscenaPedida != "Ending10", "sin final con niveles pendientes")
	LevelManager.siguienteNivel()
	comprueba(LevelManager.nivel == 2, "siguiente: del 1 al 2")
	# Anterior al primero: el último disponible
	LevelManager.nivel = 1
	LevelManager.nivelAnterior()
	comprueba(LevelManager.nivel == 200 and LevelManager.levelText.text == "Nivel: 200", "anterior al 1: el 200")
	cerca(lm.selector.global_position, lm.getPosicionCursor(200), "selector en el nivel 200")
	LevelManager.nivelAnterior()
	comprueba(LevelManager.nivel == 199, "anterior: del 200 al 199")
	# Siguiente sin completar con 1, 2 y 4 resueltos (lee el fichero de progreso)
	progreso_con([1, 2, 4])
	LevelManager.siguienteNivelNoCompletado()
	comprueba(LevelManager.nivel == 3, "siguiente sin completar: 3 (%d)" % LevelManager.nivel)
	# Todos resueltos: el primero
	var todos := []
	for n in range(1, 201):
		todos.append(n)
	progreso_con(todos)
	LevelManager.siguienteNivelNoCompletado()
	comprueba(LevelManager.nivel == 1, "todos resueltos: siguiente sin completar es el 1")


# --- Start: cámara, progreso, música y textos según la pantalla ---

func _pantallas_al_entrar() -> void:
	progreso_con([1, 2, 5])
	await abre_main(7, GameManager.GameState.InGame)
	cerca(lm.MainCamera.global_position, u(15, 12), "partida: cámara sobre el nivel")
	comprueba(LevelManager.nivel == 7 and LevelManager.levelText.text == "Nivel: 7", "entra en el nivel actual 7")
	comprueba(LevelManager.levelStatusArray[4] != null and LevelManager.levelStatusArray[4].levelState == LevelManager.LevelResolution.Resolved,
			"Start carga el progreso")
	comprueba(AudioManager.instance.musicSource.isPlaying and AudioManager.instance.musicSource.clip in AudioManager.instance.musicClip,
			"música de juego en partida")
	for i in 5:
		await process_frame
	comprueba(LevelManager.levelText.visible and LevelManager.demonsText.visible and not LevelManager.selectLevelText.visible,
			"partida: nivel y demonios visibles")
	# Selector: cámara sobre el recuadro del nivel actual, sin música de juego, "Elige nivel"
	AudioManager.StopMusicSource()
	await abre_main(30, GameManager.GameState.InLevelSelector)
	cerca(lm.MainCamera.global_position, Vector2(u(15, 0).x, lm.getPosicionCursor(30).y), "selector: cámara en el recuadro 30")
	cerca(lm.selector.global_position, lm.getPosicionCursor(30), "recuadro selector en el 30")
	comprueba(not AudioManager.instance.musicSource.isPlaying, "selector: sin música de juego")
	for i in 5:
		await process_frame
	comprueba(not LevelManager.levelText.visible and not LevelManager.demonsText.visible and LevelManager.selectLevelText.visible
			and LevelManager.selectLevelText.text == "Elige nivel", "selector: solo 'Elige nivel'")
	# Editor: cámara en el editor y ningún texto
	await abre_main(30, GameManager.GameState.InLevelEditor)
	cerca(lm.MainCamera.global_position, u(16, 42), "editor: cámara en el editor")
	for i in 5:
		await process_frame
	comprueba(not LevelManager.levelText.visible and not LevelManager.demonsText.visible and not LevelManager.selectLevelText.visible,
			"editor: sin textos")


# --- Juego completado en la versión de pago: Ending10 (cambia de escena: va al final) ---

func _juego_completado() -> void:
	await abre_main(200, GameManager.GameState.InGame)
	for n in range(1, 201):
		estado(n, true)
	LevelManager.nivel = 200
	LevelManager.siguienteNivel()
	comprueba(SceneManager.ultimaEscenaPedida == "Ending10", "juego completado: Ending10 (%s)" % SceneManager.ultimaEscenaPedida)
	await scene_changed # Ending10 aún no está portada: SceneManager vuelve a Title
	comprueba(current_scene.scene_file_path == "res://scenes/Title.tscn", "juego completado: sin Ending10 se vuelve al título")
	main = null
	if is_instance_valid(CurtainsManager.instance):
		CurtainsManager.instance.free()
	current_scene.free()
