## Prueba del selector de niveles de Main (main-escena-y-niveles 6.1-6.2): spec level-selector.
## Rejilla, cursor con teclas simuladas, desplazamiento, cámara, sonido de menú, Enter y Q con sus bloqueos de 1 s.
## Los valores esperados salen del C# del original (dibujaRecuadrosNiveles, ProcessSelectorMovement, moveCursorCR).
## Necesita --fixed-fps 50 (delta exacto de 0,02 s; la física, a 60 por segundo, pasa en todos los fotogramas):
## godot --headless --path . --fixed-fps 50 --script res://tests/test_selector.gd
extends SceneTree

const PX := 16.0
const CELDA := 2.0 * PX # las celdas del grid miden 2 unidades de Unity
var fallos := 0
var main: Node2D
var lm: LevelManager
var espia: EspiaFuente
var fuenteOriginal: AudioSource


## Fuente de sonido de interfaz que solo apunta los one-shots (sin sonar: nada queda en el servidor de audio)
class EspiaFuente extends AudioSource:
	var clips: Array = []

	func PlayOneShot(unClip: AudioStream, _volumeScale: float = 1.0) -> void:
		clips.append(unClip)


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func cerca(a: Vector2, b: Vector2, msg: String) -> void:
	comprueba(a.distance_to(b) < 0.01, "%s: %s, se esperaba %s" % [msg, a, b])


## Celda de Unity -> Godot
func c(x: int, y: int) -> Vector2i:
	return Vector2i(x, -y - 1)


## Columna y fila de Unity de la celda superior derecha del recuadro de un nivel (la de su posición)
func celdaRecuadro(n: int) -> Vector2i:
	return Vector2i(2 + 3 * ((n - 1) % 4) + 1, -5 - 3 * ((n - 1) / 4))


## Posición en Godot del recuadro de un nivel: esquina inferior izquierda de esa celda de Unity
func posRecuadro(n: int) -> Vector2:
	var celda := celdaRecuadro(n)
	return Vector2(celda.x * CELDA, -celda.y * CELDA)


func sonidosMenu() -> int:
	return espia.clips.count(AudioManager.instance.menuClip)


func progreso_con(resueltos: Array) -> void:
	var arr: Array = []
	arr.resize(300)
	for n in resueltos:
		var s := LevelStatus.new()
		s.levelState = LevelManager.LevelResolution.Resolved
		arr[n - 1] = s
	PersistenceManager.instance.GuardarProgresoDeNiveles(arr, 1)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func suelta_todo() -> void:
	for a in ["LeftArrow", "RightArrow", "UpArrow", "DownArrow", "Return", "KeypadEnter", "Q"]:
		Input.action_release(a)


## Pulsa una tecla durante un fotograma (GameInputManager la lee antes que LevelManager: process_priority -100)
func toca(accion: String) -> void:
	Input.action_press(accion)
	await process_frame
	Input.action_release(accion)


## Espera a que el cursor termine de desplazarse; devuelve los fotogramas que tardó
func espera_cursor() -> int:
	var n := 0
	while lm.selectorLock and n < 100:
		await process_frame
		n += 1
	return n


## Pone el cursor en un nivel como si se hubiera llegado a él
func cursor_en(n: int) -> void:
	await espera_cursor()
	LevelManager.nivel = n
	lm.posicionaCursor(n)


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


func recuadros() -> Array:
	var r := []
	for n in main.get_children():
		if n.scene_file_path.ends_with("/LevelNumberSelect.tscn") and not n.is_queued_for_deletion():
			r.append(n)
	return r


func camara() -> Vector2:
	return main.get_node("Main Camera").global_position


func _initialize() -> void:
	AyudaPruebas.carpetaDeDatos("selector")
	PlayerPrefs.Recargar("user://tests/selector/PlayerPrefs.cfg")
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()
	GameManager.arcadeMode = false
	await process_frame # AudioManager.instance se asigna en su _ready
	espia = EspiaFuente.new()
	AudioManager.instance.add_child(espia)
	fuenteOriginal = AudioManager.instance.UISource
	AudioManager.instance.UISource = espia

	await _rejilla_pago()
	await _rejilla_gratuita()
	GameManager.gameLicense = GameManager.GameLicense.Pay
	GameManager.nivelMax = GameManager.calculateNivelMax()
	await _cursor()
	await _desplazamiento()
	await _enter()
	await _salir_con_q() # el último: cambia de escena

	suelta_todo()
	AudioManager.instance.UISource = fuenteOriginal
	espia.free()
	await AyudaPruebas.cierra(self, main)
	if fallos == 0:
		print("test_selector: OK")
	quit(1 if fallos > 0 else 0)


# --- Rejilla de niveles ---

func _rejilla_pago() -> void:
	GameManager.gameLicense = GameManager.GameLicense.Pay
	GameManager.nivelMax = GameManager.calculateNivelMax()
	progreso_con([1, 2, 5])
	await abre_main(6, GameManager.GameState.InLevelSelector)
	var rs := recuadros()
	comprueba(rs.size() == 200, "200 recuadros en la versión de pago (%d)" % rs.size())
	# Un recuadro por nivel, numerado, en filas de 4 desde las columnas 2, 5, 8 y 11 y las celdas y -5/-6
	var bien := 0
	for i in rs.size():
		var n := i + 1
		if rs[i].global_position.distance_to(posRecuadro(n)) < 0.01 \
				and (rs[i].get_node("TextMesh/Label") as Label).text == str(n):
			bien += 1
	comprueba(bien == rs.size(), "recuadros numerados y en su sitio (%d de %d)" % [bien, rs.size()])
	cerca(posRecuadro(1), Vector2(3 * CELDA, 5 * CELDA), "recuadro 1 (celdas 2-3, -5/-6)")
	cerca(posRecuadro(4), Vector2(12 * CELDA, 5 * CELDA), "recuadro 4 (celdas 11-12)")
	cerca(posRecuadro(5), Vector2(3 * CELDA, 8 * CELDA), "recuadro 5 (segunda fila, celdas -8/-9)")
	# Nivel 6: celdas 5 y 6, filas -8 y -9, sin plataforma; plataforma alrededor
	var pf := LevelManager.platformTilemap
	var bg := LevelManager.backgroundTilemap
	var libres := 0
	for celda in [c(5, -8), c(6, -8), c(5, -9), c(6, -9)]:
		if RuleTile.GetTile(pf, celda) == "":
			libres += 1
	comprueba(libres == 4, "recuadro 6 sin plataforma (%d de 4 celdas libres)" % libres)
	var alrededor := 0
	for celda in [c(4, -8), c(7, -8), c(4, -9), c(7, -9), c(5, -7), c(6, -7), c(5, -10), c(6, -10)]:
		if RuleTile.GetTile(pf, celda) == "PlatformsRuleTileGrey":
			alrededor += 1
	comprueba(alrededor == 8, "plataforma alrededor del recuadro 6 (%d de 8)" % alrededor)
	comprueba(RuleTile.GetTile(pf, c(-6, -2)) == "PlatformsRuleTileGrey"
			and RuleTile.GetTile(pf, c(20, -203)) == "PlatformsRuleTileGrey"
			and RuleTile.GetTile(pf, c(21, -100)) != "PlatformsRuleTileGrey", "zona de plataforma x -6..20, y -203..-2")
	# Fondo verde en los resueltos 1, 2 y 5; gris en el resto
	for n in [1, 2, 3, 4, 5, 6, 200]:
		var k := celdaRecuadro(n)
		var esperado := "Background_Green" if n in [1, 2, 5] else "Background_Grey"
		var iguales := 0
		for celda in [c(k.x - 1, k.y), c(k.x, k.y), c(k.x - 1, k.y - 1), c(k.x, k.y - 1)]:
			if RuleTile.GetTile(bg, celda) == esperado:
				iguales += 1
		comprueba(iguales == 4, "fondo %s en el recuadro %d (%d de 4)" % [esperado, n, iguales])
	# Cursor sobre el nivel actual y cámara en (15, altura del recuadro)
	comprueba(is_instance_valid(lm.selector), "recuadro selector creado")
	if is_instance_valid(lm.selector):
		cerca(lm.selector.global_position, posRecuadro(6), "selector en el nivel 6")
	cerca(camara(), Vector2(15 * PX, posRecuadro(6).y), "cámara en el recuadro 6")


func _rejilla_gratuita() -> void:
	GameManager.gameLicense = GameManager.GameLicense.Free
	GameManager.nivelMax = GameManager.calculateNivelMax()
	await abre_main(1, GameManager.GameState.InLevelSelector)
	var rs := recuadros()
	comprueba(rs.size() == 50, "50 recuadros en la versión gratuita (%d)" % rs.size())
	var maximo := 0
	for r in rs:
		maximo = max(maximo, int((r.get_node("TextMesh/Label") as Label).text))
	comprueba(maximo == 50, "el último recuadro es el 50 (%d)" % maximo)
	# Donde iría el 51 hay plataforma
	var k := celdaRecuadro(51)
	comprueba(RuleTile.GetTile(LevelManager.platformTilemap, c(k.x, k.y)) == "PlatformsRuleTileGrey", "sin recuadro 51")


# --- Cursor: teclas, bordes, filas, flecha mantenida, sonido y cámara ---

func _mueve(accion: String, desde: int, hasta: int, msg: String) -> void:
	await cursor_en(desde)
	var sonidos := sonidosMenu()
	await toca(accion)
	await espera_cursor()
	comprueba(LevelManager.nivel == hasta, "%s: nivel %d (se esperaba %d)" % [msg, LevelManager.nivel, hasta])
	comprueba(sonidosMenu() == sonidos + 1, "%s: un sonido de menú (%d)" % [msg, sonidosMenu() - sonidos])
	cerca(lm.selector.global_position, posRecuadro(hasta), msg + ": selector en su recuadro")
	cerca(camara(), Vector2(15 * PX, posRecuadro(hasta).y), msg + ": cámara con el selector")


func _cursor() -> void:
	progreso_con([])
	await abre_main(6, GameManager.GameState.InLevelSelector)
	await _mueve("DownArrow", 6, 10, "abajo desde el 6")
	await _mueve("UpArrow", 10, 6, "arriba desde el 10")
	await _mueve("RightArrow", 4, 5, "derecha desde el 4 (siguiente fila)")
	await _mueve("LeftArrow", 5, 4, "izquierda desde el 5")
	# Bordes: no se mueve, pero suena
	await _mueve("UpArrow", 2, 2, "arriba desde el 2 (borde)")
	await _mueve("LeftArrow", 1, 1, "izquierda desde el 1 (borde)")
	await _mueve("RightArrow", 200, 200, "derecha desde el 200 (borde)")
	await _mueve("DownArrow", 197, 197, "abajo desde el 197 (borde)")
	await _mueve("DownArrow", 196, 200, "abajo desde el 196")

	# La cámara sigue al selector durante el desplazamiento (en vertical, x fija en 15)
	await cursor_en(6)
	Input.action_press("DownArrow")
	await process_frame
	Input.action_release("DownArrow")
	await process_frame
	comprueba(lm.selectorLock, "desplazamiento en curso")
	var y := lm.selector.global_position.y
	comprueba(y > posRecuadro(6).y and y < posRecuadro(10).y, "selector a medio camino (%s)" % y)
	cerca(camara(), Vector2(15 * PX, y), "cámara siguiendo al selector")

	# Flecha mantenida: avanza nivel a nivel mientras siga pulsada
	await cursor_en(1)
	var sonidos := sonidosMenu()
	var vistos := [1]
	Input.action_press("RightArrow")
	for i in 30:
		await process_frame
		if LevelManager.nivel != vistos[-1]:
			vistos.append(LevelManager.nivel)
	Input.action_release("RightArrow")
	await espera_cursor()
	if LevelManager.nivel != vistos[-1]:
		vistos.append(LevelManager.nivel)
	var seguidos := vistos.size() >= 4
	for i in range(1, vistos.size()):
		seguidos = seguidos and vistos[i] == vistos[i - 1] + 1
	comprueba(seguidos, "flecha mantenida: nivel a nivel (%s)" % [vistos])
	comprueba(sonidosMenu() - sonidos == vistos.size() - 1, "un sonido por paso (%d)" % (sonidosMenu() - sonidos))
	await frames(3)
	comprueba(LevelManager.nivel == vistos[-1], "al soltar se para")

	# Bloqueo: abajo durante el desplazamiento del 3 al 4 se ignora (y no suena)
	await cursor_en(3)
	sonidos = sonidosMenu()
	await toca("RightArrow")
	comprueba(lm.selectorLock, "3 -> 4 en curso")
	await toca("DownArrow")
	await espera_cursor()
	await frames(2)
	comprueba(LevelManager.nivel == 4, "abajo durante el desplazamiento se ignora (nivel %d)" % LevelManager.nivel)
	comprueba(sonidosMenu() == sonidos + 1, "solo suena la flecha aceptada (%d)" % (sonidosMenu() - sonidos))


# --- Desplazamiento: velocidad, llegada en 0,2 s ---

func _desplazamiento() -> void:
	# 50 unidades por segundo: el primer paso (en la misma llamada, delta 0,02) avanza 1 unidad = 16 px
	await cursor_en(5)
	LevelManager.nivel = 6
	lm.selectorLock = true
	lm.moveCursorCR(5, 6)
	comprueba(absf(lm.selector.global_position.x - posRecuadro(5).x - 16.0) < 0.01,
			"desde el 5: 50 u/s (%s px)" % (lm.selector.global_position.x - posRecuadro(5).x))
	# 100 unidades por segundo desde un múltiplo de 4: 2 unidades = 32 px en el primer paso
	await cursor_en(4)
	LevelManager.nivel = 5
	lm.selectorLock = true
	lm.moveCursorCR(4, 5)
	var paso := lm.selector.global_position.distance_to(posRecuadro(4))
	comprueba(absf(paso - 32.0) < 0.01, "desde el 4: 100 u/s (%s px)" % paso)
	await espera_cursor()

	# Llegada garantizada: aunque el destino esté lejos (del 1 al 200, ~600 unidades), a los 0,2 s está en él
	await cursor_en(1)
	LevelManager.nivel = 200
	lm.selectorLock = true
	var t0 := GameManager.time
	lm.moveCursorCR(1, 200)
	var n := 0
	while lm.selectorLock and n < 100:
		await process_frame
		n += 1
	var dt := GameManager.time - t0
	comprueba(dt >= 0.2 - 0.001 and dt <= 0.24 + 0.001, "llegada a los 0,2 s (%s s)" % dt)
	cerca(lm.selector.global_position, posRecuadro(200), "selector en el 200 al acabar el tiempo")
	cerca(camara(), Vector2(15 * PX, posRecuadro(200).y), "cámara en el 200")


# --- Enter: entrar en el nivel 30, bloqueo de 1 s ---

func _enter() -> void:
	await abre_main(30, GameManager.GameState.InLevelSelector)
	await frames(60) # más de 1 s de juego desde el arranque (initialtime empieza en 0)
	cerca(lm.selector.global_position, posRecuadro(30), "selector en el 30")
	AudioManager.instance.musicSource.clip = null
	var sonidos := sonidosMenu()
	await toca("Return")
	comprueba(sonidosMenu() == sonidos + 1, "Enter suena")
	# Antes de 1 s, ni otro Enter ni Q hacen nada
	await frames(10)
	await toca("KeypadEnter")
	await frames(10)
	await toca("Q")
	comprueba(sonidosMenu() == sonidos + 1, "Enter y Q antes de 1 s no suenan (%d)" % (sonidosMenu() - sonidos))
	comprueba(GameManager.currentGameState == GameManager.GameState.InLevelSelector, "Q antes de 1 s no sale")
	# Tras el telón empieza la partida en el nivel 30
	var n := 0
	while GameManager.currentGameState != GameManager.GameState.InGame and n < 300:
		await process_frame
		n += 1
	comprueba(GameManager.currentGameState == GameManager.GameState.InGame, "en partida tras el telón")
	comprueba(LevelManager.nivel == 30 and LevelManager.levelDTO != null and LevelManager.levelText.text.ends_with(" 30"),
			"nivel 30 cargado (%s)" % LevelManager.levelText.text)
	cerca(camara(), Vector2(15 * PX, -12 * PX), "cámara en la partida (15, 12)")
	comprueba(AudioManager.instance.musicSource.clip in AudioManager.instance.musicClip, "música de juego")
	# Espera a que se abra el telón antes de seguir
	var lienzo: CanvasLayer = main.get_node("InGameCanvas")
	n = 0
	while not lienzo.visible and n < 300:
		await process_frame
		n += 1
	comprueba(lienzo.visible, "el telón se abre")


# --- Q: volver al título con el nivel del cursor ---

func _salir_con_q() -> void:
	await abre_main(12, GameManager.GameState.InLevelSelector)
	await frames(60)
	var sonidos := sonidosMenu()
	await toca("Q")
	comprueba(sonidosMenu() == sonidos + 1, "Q suena")
	comprueba(GameManager.currentGameState == GameManager.GameState.InTitle, "Q pasa al título")
	comprueba(GameManager.currentMenuItem == GameManager.MenuItem.SelectLevel, "opción de elegir nivel")
	# Al cerrarse el telón se carga la escena Title
	GameManager.currentLevel = 1
	GameManager.loadSceneFromGame = false
	await scene_changed
	comprueba(SceneManager.ultimaEscenaPedida == "Title", "se pide Title (%s)" % SceneManager.ultimaEscenaPedida)
	comprueba(GameManager.currentLevel == 12, "nivel 12 como nivel actual (%d)" % GameManager.currentLevel)
	comprueba(GameManager.loadSceneFromGame, "loadSceneFromGame")
	comprueba(current_scene != null and current_scene.scene_file_path == "res://scenes/Title.tscn", "se llega al título")
	main = current_scene # se cierra el título como Main
	await process_frame
