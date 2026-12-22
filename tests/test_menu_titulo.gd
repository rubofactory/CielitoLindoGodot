## Título y navegación de menús (tareas 3.3 y 3.4 de menus; spec menus-navigation; design D2 y D3).
## Uso: godot --headless --path . --fixed-fps 50 --script res://tests/test_menu_titulo.gd
## Las teclas se simulan como eventos de teclado reales, para que activen todas sus acciones (la flecha abajo es
## "DownArrow" y también el eje "Vertical-", como en Unity). SceneManager.soloRegistrar evita los cambios de
## escena: se comprueba qué escena se pide y cuándo.
extends SceneTree

const CARPETA := "menu_titulo"
var titulo: Node2D
var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame # AudioManager.instance se asigna en su _ready
	AyudaPruebas.carpetaDeDatos(CARPETA)
	PlayerPrefs.Recargar("user://tests/%s/PlayerPrefs.cfg" % CARPETA)
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()
	AyudaPruebas.espiaFuentes(["UISource", "musicSource"])
	SceneManager.soloRegistrar = true
	GameManager.gameLicense = GameManager.GameLicense.Pay
	GameManager.arcadeMode = false
	if OS.get_cmdline_user_args().has("escape"):
		await _modoEscape()
		return

	await _musicaDelTitulo() # la primera, antes de que nada ponga la música
	await _enterEnElLogo()
	await abreTitulo(GameManager.MenuItem.StartAtLevel)
	await _recorridoCompleta()
	await _recorridoLite()
	await _espera()
	await _ejeMantenido()
	await _activaciones()
	await _teclaD()
	await _segundoTitulo()
	await _textoEmpezar()
	await _latido()
	await _telon()
	_escapeCierraElJuego()
	await _salidaDesdeMain("Escape", KEY_ESCAPE)
	await _salidaDesdeMain("Q", KEY_Q)

	await AyudaPruebas.cierra(self, titulo)
	SceneManager.soloRegistrar = false
	print("test_menu_titulo: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


# --- Utilidades ---

## Abre Title como al llegar desde otra pantalla, con la opción dada seleccionada
func abreTitulo(opcion: GameManager.MenuItem) -> void:
	if is_instance_valid(titulo):
		await AyudaPruebas.cierra(self, titulo)
	GameManager.currentGameState = GameManager.GameState.InTitle
	GameManager.currentMenuItem = opcion
	titulo = load("res://scenes/Title.tscn").instantiate()
	root.add_child(titulo)
	current_scene = titulo
	await frames(20) # más de 0,25 s: ninguna acción anterior bloquea
	AyudaPruebas.olvidaSonidos()
	SceneManager.escenasPedidas.clear()


func frames(n: int) -> void:
	for i in n:
		await process_frame


## Pulsa una tecla física durante un fotograma
func tecla(codigo: Key) -> void:
	_evento(codigo, true)
	await process_frame
	_evento(codigo, false)
	await process_frame


func _evento(codigo: Key, pulsada: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = codigo
	e.physical_keycode = codigo
	e.pressed = pulsada
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Pulsa la tecla y espera 0,3 s (más que la espera entre acciones)
func pulsaYEspera(codigo: Key) -> void:
	await tecla(codigo)
	await frames(14)


func menus() -> int:
	var clip := _nombre(AudioManager.instance.menuClip)
	return AyudaPruebas.sonidos().count(clip)


func _nombre(c: AudioStream) -> String:
	return c.resource_path.get_file().get_basename()


func opcion() -> String:
	return GameManager.MenuItem.keys()[GameManager.currentMenuItem]


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		printerr("FALLA: " + msg)


# --- Casos ---

## En Unity MenuItemRoll no existe hasta el primer Title: Enter en el logo no hace nada
func _enterEnElLogo() -> void:
	comprueba(MenuItemRoll.instance == null, "no hay MenuItemRoll antes del título")
	GameManager.currentGameState = GameManager.GameState.InTitle
	GameManager.currentMenuItem = GameManager.MenuItem.StartAtLevel
	var logo: Node2D = load("res://scenes/Logo.tscn").instantiate()
	root.add_child(logo)
	current_scene = logo
	await frames(5)
	AyudaPruebas.olvidaSonidos()
	await tecla(KEY_ENTER)
	await frames(40)
	comprueba(SceneManager.escenasPedidas.is_empty(), "Enter en el logo no carga nada (%s)" % [SceneManager.escenasPedidas])
	comprueba(menus() == 0, "Enter en el logo no suena")
	logo.free()
	AyudaPruebas.olvidaSonidos()


func _recorridoCompleta() -> void:
	comprueba(is_instance_valid(MenuItemRoll.instance) and MenuItemRoll.instance.get_parent() == root,
		"MenuItemRoll pasa a la raíz del árbol (DontDestroyOnLoad)")
	comprueba(opcion() == "StartAtLevel", "primera vez: empezar o continuar")
	var abajo := ["SelectLevel", "ArcadeMode", "LevelEditor", "Options", "Info", "StartAtLevel"]
	for esperada in abajo:
		await pulsaYEspera(KEY_DOWN)
		comprueba(opcion() == esperada, "abajo -> %s (%s)" % [esperada, opcion()])
	var arriba := ["Info", "Options", "LevelEditor", "ArcadeMode", "SelectLevel", "StartAtLevel"]
	for esperada in arriba:
		await pulsaYEspera(KEY_UP)
		comprueba(opcion() == esperada, "arriba -> %s (%s)" % [esperada, opcion()])
	comprueba(menus() == 12, "un sonido de menú por movimiento (%d)" % menus())


func _recorridoLite() -> void:
	GameManager.gameLicense = GameManager.GameLicense.Free
	await abreTitulo(GameManager.MenuItem.ArcadeMode)
	comprueba(not titulo.get_node("LevelEditorText").visible, "Lite: el editor está oculto")
	comprueba(titulo.get_node("FreeText/TextMesh/Label").visible, "Lite: se ve el rótulo Lite")
	await pulsaYEspera(KEY_DOWN)
	comprueba(opcion() == "Options", "Lite: de modo arcade abajo a opciones (%s)" % opcion())
	await pulsaYEspera(KEY_UP)
	comprueba(opcion() == "ArcadeMode", "Lite: de opciones arriba a modo arcade (%s)" % opcion())
	GameManager.gameLicense = GameManager.GameLicense.Pay
	await abreTitulo(GameManager.MenuItem.StartAtLevel)
	comprueba(titulo.get_node("LevelEditorText").visible, "completa: se ve el editor")
	comprueba(not titulo.get_node("FreeText/TextMesh/Label").visible, "completa: no se ve el rótulo Lite")


## Dos pulsaciones en menos de 0,25 s avanzan una sola posición
func _espera() -> void:
	await abreTitulo(GameManager.MenuItem.StartAtLevel)
	await tecla(KEY_DOWN)
	await tecla(KEY_DOWN)
	await frames(14)
	comprueba(opcion() == "SelectLevel", "dos pulsaciones seguidas: un solo paso (%s)" % opcion())
	comprueba(menus() == 1, "dos pulsaciones seguidas: un solo sonido (%d)" % menus())


## Mantener la flecha abajo 1 s: la primera acción al pulsar (0 s) y luego el eje (más de 0,5 desde los 0,17 s)
## repite cada algo más de 0,25 s: 0,28, 0,54 y 0,80 s. Al soltar, el eje tarda 0,17 s en bajar de 0,5 (gravedad 3),
## así que aún da un paso más, hacia 1,06 s, igual que en Unity: 5 pasos
func _ejeMantenido() -> void:
	await abreTitulo(GameManager.MenuItem.StartAtLevel)
	_evento(KEY_DOWN, true)
	await frames(50)
	_evento(KEY_DOWN, false)
	await frames(30) # el eje vuelve a 0
	comprueba(menus() == 5, "1 s con la flecha abajo: 5 pasos (%d)" % menus())
	comprueba(opcion() == "Info", "5 pasos desde empezar llegan a info (%s)" % opcion())


## Cada opción del título: escena pedida, espera, estado, modo arcade, telón y opción resultante
func _activaciones() -> void:
	# [opción, nivel actual, escena, espera (s), estado, arcade, telón, opción después]
	var casos := [
		["StartAtLevel", 1, "Intro10", 0.5, "InIntro", false, false, "StartAtLevel"],
		["StartAtLevel", 20, "Main", 1.0, "InGame", false, true, "StartAtLevel"],
		["SelectLevel", 20, "Main", 1.0, "InLevelSelector", false, true, "SelectLevel"],
		["ArcadeMode", 20, "Main", 1.0, "InGame", true, true, "ArcadeMode"],
		["LevelEditor", 20, "Main", 1.0, "InLevelEditor", false, true, "LevelEditor"],
		["Options", 20, "Options", 0.25, "InOptions", false, false, "Options_Language"],
		["Info", 20, "InfoScrolled", 0.25, "InCredits", false, false, "Info_Back"],
	]
	var cierre := _nombre(AudioManager.instance.closeCurtainClip)
	for c in casos:
		await abreTitulo(GameManager.MenuItem[c[0]])
		GameManager.currentLevel = c[1]
		GameManager.arcadeMode = not c[5] # para ver que lo fija
		var t0 := GameManager.time
		await tecla(KEY_ENTER)
		var n := 0
		while SceneManager.escenasPedidas.is_empty() and n < 100:
			await process_frame
			n += 1
		var espera := GameManager.time - t0
		var nombre := "%s (nivel %d)" % [c[0], c[1]]
		comprueba(SceneManager.escenasPedidas == [c[2]], "%s: pide %s (%s)" % [nombre, c[2], SceneManager.escenasPedidas])
		comprueba(absf(espera - c[3]) <= 0.05, "%s: %.2f s de espera (%.2f)" % [nombre, c[3], espera])
		comprueba(GameManager.GameState.keys()[GameManager.currentGameState] == c[4],
			"%s: estado %s (%s)" % [nombre, c[4], GameManager.GameState.keys()[GameManager.currentGameState]])
		comprueba(GameManager.arcadeMode == c[5] or c[2] == "Options" or c[2] == "InfoScrolled",
			"%s: arcadeMode %s" % [nombre, c[5]])
		comprueba(AyudaPruebas.sonidos().has(cierre) == c[6], "%s: telón %s" % [nombre, "cerrado" if c[6] else "sin cerrar"])
		comprueba(opcion() == c[7], "%s: opción después %s (%s)" % [nombre, c[7], opcion()])
		comprueba(menus() == 1, "%s: un sonido de menú (%d)" % [nombre, menus()])
		await frames(70) # termina de cerrarse el telón
	GameManager.arcadeMode = false


## D enciende y apaga la depuración solo con empezar como opción activa (sin sonido)
func _teclaD() -> void:
	await abreTitulo(GameManager.MenuItem.StartAtLevel)
	GameManager.debugMode = false
	await pulsaYEspera(KEY_D)
	comprueba(GameManager.debugMode, "D con empezar: enciende la depuración")
	await pulsaYEspera(KEY_D)
	comprueba(not GameManager.debugMode, "otra D: la apaga")
	comprueba(menus() == 0, "D no suena")
	await abreTitulo(GameManager.MenuItem.SelectLevel)
	await pulsaYEspera(KEY_D)
	comprueba(not GameManager.debugMode, "D con seleccionar nivel: no hace nada")


## Un segundo título no crea otro MenuItemRoll
func _segundoTitulo() -> void:
	var primero := MenuItemRoll.instance
	GameManager.currentGameState = GameManager.GameState.InTitle
	var otro: Node2D = load("res://scenes/Title.tscn").instantiate()
	root.add_child(otro)
	await frames(3)
	comprueba(MenuItemRoll.instance == primero, "el segundo título no sustituye al MenuItemRoll")
	var cuantos := 0
	for n in root.get_children():
		if n is MenuItemRoll:
			cuantos += 1
	comprueba(cuantos == 1 and otro.get_node("MenuItemRoll").get_child_count() == 0,
		"el MenuItemRoll del segundo título se destruye (%d en la raíz)" % cuantos)
	otro.free()


# --- Tarea 3.4 ---

## Texto de empezar o continuar según el último nivel cargado, en castellano y en inglés, y CurrentUserLevel
func _textoEmpezar() -> void:
	# [último nivel, idioma, texto]
	for c in [[1, "es", "- Empezar el modo historia -"], [20, "es", "- Continuar en nivel 20 -"],
			[1, "en", "- Start story mode -"], [20, "en", "- Continue at level 20 -"]]:
		PersistenceManager.instance.GuardarProgresoDeNiveles([], c[0])
		I18n.idiomaDelSistemaForzado = c[1]
		I18n.LoadLanguage()
		GameManager.currentLevel = 99
		GameManager.currentLevelLeidoDelProgreso = false
		await abreTitulo(GameManager.MenuItem.StartAtLevel)
		var texto: String = titulo.get_node("StartAtLevelText/TextMesh/Label").text
		comprueba(texto == c[2], "último nivel %d en %s: '%s' ('%s')" % [c[0], c[1], c[2], texto])
		comprueba(GameManager.currentLevel == c[0] and GameManager.currentLevelLeidoDelProgreso,
			"el título lee el último nivel %d del progreso (%d)" % [c[0], GameManager.currentLevel])
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()
	PersistenceManager.instance.GuardarProgresoDeNiveles([], 1)
	PlayerPrefs.SetInt("CurrentUserLevel", 7)
	GameManager.currentUserLevel = 1
	await abreTitulo(GameManager.MenuItem.StartAtLevel)
	comprueba(GameManager.currentUserLevel == 7, "el título lee CurrentUserLevel (%d)" % GameManager.currentUserLevel)
	PlayerPrefs.DeleteKey("CurrentUserLevel")


## Latido: la opción activa crece 0,08 por segundo desde 0,3 hasta 0,33 y vuelve; las demás, a 0,3
func _latido() -> void:
	await abreTitulo(GameManager.MenuItem.SelectLevel)
	var activa: Node2D = titulo.get_node("SelectLevelText")
	var otra: Node2D = titulo.get_node("ArcadeModeText")
	var minimo := 1.0
	var maximo := 0.0
	var pasosBien := true
	var anterior := activa.scale.x
	for i in 60:
		await process_frame
		var e := activa.scale.x
		minimo = minf(minimo, e)
		maximo = maxf(maximo, e)
		# cada fotograma crece o encoge 0,08 * 0,02, salvo el del cambio de sentido, en que no cambia
		var d := absf(e - anterior)
		if not (is_equal_approx(d, 0.08 * 0.02) or is_zero_approx(d)):
			pasosBien = false
		anterior = e
		if not is_equal_approx(otra.scale.x, 0.3):
			pasosBien = false
	comprueba(pasosBien, "late a 0,08 por segundo y las demás opciones siguen a 0,3")
	comprueba(maximo >= 0.33 and maximo < 0.33 + 0.002, "llega a 1,1 veces su tamaño (%.4f)" % maximo)
	comprueba(minimo < 0.3 + 0.002, "vuelve a su tamaño normal (%.4f)" % minimo)
	await pulsaYEspera(KEY_DOWN)
	await process_frame
	comprueba(is_equal_approx(activa.scale.x, 0.3), "la opción que deja de estar activa vuelve a 0,3 (%.4f)" % activa.scale.x)
	comprueba(otra.scale.x > 0.3, "la nueva opción activa late")


## La música del título suena al abrirlo y no vuelve a empezar al abrirlo otra vez
func _musicaDelTitulo() -> void:
	AudioManager.instance.isPlayingTitleMusicClip = false
	await abreTitulo(GameManager.MenuItem.StartAtLevel)
	# abreTitulo olvida los sonidos al final: se mira la bandera y que haya clip de título en la fuente
	comprueba(AudioManager.instance.isPlayingTitleMusicClip, "la música del título queda marcada como sonando")
	comprueba(AudioManager.instance.musicSource.clip == AudioManager.instance.titleMusicClip, "la fuente de música tiene la del título")
	AyudaPruebas.olvidaSonidos()
	var otro: Node2D = load("res://scenes/Title.tscn").instantiate()
	root.add_child(otro)
	await frames(3)
	comprueba(AyudaPruebas.sonidos().is_empty(), "otro título no vuelve a empezar la música (%s)" % [AyudaPruebas.sonidos()])
	otro.free()
	await AyudaPruebas.cierra(self, titulo) # también libera el MenuItemRoll: la prueba siguiente empieza sin él


## El telón se abre al llegar al título solo si se viene de la partida (loadSceneFromGame)
func _telon() -> void:
	var apertura := _nombre(AudioManager.instance.openCurtainClip)
	GameManager.loadSceneFromGame = false
	await abreTitulo(GameManager.MenuItem.StartAtLevel)
	await frames(40)
	comprueba(not AyudaPruebas.sonidos().has(apertura), "sin venir de la partida no se abre el telón")
	GameManager.loadSceneFromGame = true
	if is_instance_valid(titulo):
		await AyudaPruebas.cierra(self, titulo)
	GameManager.currentGameState = GameManager.GameState.InTitle
	AyudaPruebas.olvidaSonidos()
	titulo = load("res://scenes/Title.tscn").instantiate()
	root.add_child(titulo)
	current_scene = titulo
	await frames(40) # 0,5 s cerrado y luego se abre con su sonido
	comprueba(AyudaPruebas.sonidos().has(apertura), "viniendo de la partida se abre el telón")
	comprueba(not GameManager.loadSceneFromGame, "loadSceneFromGame vuelve a false")
	await frames(60) # termina de abrirse antes de cerrar la escena


## Escape en el título cierra el juego. Se prueba en otro proceso (este mismo script con -- escape): si el proceso
## termina solo, Escape lo ha cerrado; si no, escribe SIGUE_ABIERTO y sale con 3
func _escapeCierraElJuego() -> void:
	var salida: Array = []
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "50",
		"--script", "res://tests/test_menu_titulo.gd", "--", "escape"]
	var codigo := OS.execute(OS.get_executable_path(), args, salida, true)
	var texto := "\n".join(salida)
	comprueba(codigo == 0 and texto.contains("ESCAPE_PULSADO") and not texto.contains("SIGUE_ABIERTO"),
		"Escape en el título cierra el juego (código %d)" % codigo)


func _modoEscape() -> void:
	PlayerPrefs.Recargar("user://tests/%s/PlayerPrefs_escape.cfg" % CARPETA)
	await abreTitulo(GameManager.MenuItem.StartAtLevel)
	print("ESCAPE_PULSADO")
	await tecla(KEY_ESCAPE)
	await frames(20)
	print("SIGUE_ABIERTO")
	quit(3)


## Salir de la partida con Escape o con Q lleva a la escena Title de verdad, con continuar seleccionado, el telón
## abriéndose y sin cerrar el juego (la misma pulsación no llega a ApplicationQUIT)
func _salidaDesdeMain(nombre: String, codigo: Key) -> void:
	if is_instance_valid(titulo):
		await AyudaPruebas.cierra(self, titulo)
	SceneManager.soloRegistrar = false
	GameManager.loadSceneFromGame = false
	var main := await AyudaPruebas.abreMain(self, CARPETA)
	await frames(80) # se abre el telón de la partida
	await tecla(codigo)
	var n := 0
	while (current_scene == null or current_scene.scene_file_path != "res://scenes/Title.tscn") and n < 300:
		await process_frame
		n += 1
	comprueba(current_scene != null and current_scene.scene_file_path == "res://scenes/Title.tscn",
		"%s en la partida: se carga el título" % nombre)
	titulo = current_scene
	await frames(60)
	comprueba(opcion() == "StartAtLevel", "%s: continuar seleccionado (%s)" % [nombre, opcion()])
	comprueba(GameManager.currentGameState == GameManager.GameState.InTitle, "%s: estado InTitle" % nombre)
	comprueba(not GameManager.loadSceneFromGame, "%s: el título abre el telón" % nombre)
	comprueba(is_instance_valid(MenuItemRoll.instance), "%s: el menú responde" % nombre)
	await pulsaYEspera(KEY_DOWN)
	comprueba(opcion() == "SelectLevel", "%s: las flechas mueven el menú del título (%s)" % [nombre, opcion()])
	SceneManager.soloRegistrar = true
