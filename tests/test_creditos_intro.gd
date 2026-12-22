## Créditos e introducción (tareas 5.1 y 5.2 de menus; spec menus-navigation, requisitos Créditos, Introducción y
## Escape en los menús).
## Uso: godot --headless --path . --fixed-fps 50 --script res://tests/test_creditos_intro.gd
## Como en test_menu_opciones: teclas como eventos reales y SceneManager.soloRegistrar para ver qué escena se pide.
extends SceneTree

const CARPETA := "creditos_intro"
const FOTOGRAMA := 0.02
var escena: Node2D
var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame # AudioManager.instance se asigna en su _ready
	AyudaPruebas.carpetaDeDatos(CARPETA)
	PlayerPrefs.Recargar("user://tests/%s/PlayerPrefs.cfg" % CARPETA)
	PlayerPrefs.DeleteKey("Language")
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()
	AyudaPruebas.espiaFuentes(["UISource"])
	SceneManager.soloRegistrar = true
	GameManager.gameLicense = GameManager.GameLicense.Pay
	# El Enter de los créditos lo atiende el MenuItemRoll persistente que crea el título
	await abre("Title", GameManager.GameState.InTitle, GameManager.MenuItem.StartAtLevel)

	await _creditos()
	await _introduccion()

	await AyudaPruebas.cierra(self, escena)
	SceneManager.soloRegistrar = false
	print("test_creditos_intro: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


# --- Utilidades ---

func abre(nombre: String, estado: GameManager.GameState, opcion_: GameManager.MenuItem, esperar := 20) -> void:
	if is_instance_valid(escena):
		escena.free()
	GameManager.currentGameState = estado
	GameManager.currentMenuItem = opcion_
	escena = load("res://scenes/%s.tscn" % nombre).instantiate()
	root.add_child(escena)
	current_scene = escena
	await frames(esperar)
	AyudaPruebas.olvidaSonidos()
	SceneManager.escenasPedidas.clear()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _evento(codigo: Key, pulsada: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = codigo
	e.physical_keycode = codigo
	e.pressed = pulsada
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tecla(codigo: Key) -> void:
	_evento(codigo, true)
	await process_frame
	_evento(codigo, false)
	await process_frame


## Pulsa la tecla y espera a que se pida una escena; devuelve [escenas pedidas, segundos]
func activa(codigo: Key) -> Array:
	var t0 := GameManager.time
	await tecla(codigo)
	var n := 0
	while SceneManager.escenasPedidas.is_empty() and n < 100:
		await process_frame
		n += 1
	return [SceneManager.escenasPedidas.duplicate(), GameManager.time - t0]


func opcion() -> String:
	return GameManager.MenuItem.keys()[GameManager.currentMenuItem]


func estado() -> String:
	return GameManager.GameState.keys()[GameManager.currentGameState]


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		printerr("FALLA: " + msg)


## Escape: la escena destino se pide en el mismo fotograma, con la opción y el estado indicados
func _escape(nombre: String, estado_: GameManager.GameState, opcion_: GameManager.MenuItem, estadoDestino: String,
		opcionDestino: String) -> void:
	await abre(nombre, estado_, opcion_)
	_evento(KEY_ESCAPE, true)
	await process_frame
	var pedidas := SceneManager.escenasPedidas.duplicate()
	_evento(KEY_ESCAPE, false)
	await process_frame
	comprueba(pedidas == ["Title"], "Escape en %s: pide el título al momento (%s)" % [nombre, pedidas])
	comprueba(estado() == estadoDestino and opcion() == opcionDestino,
		"Escape en %s: %s y %s (%s, %s)" % [nombre, estadoDestino, opcionDestino, estado(), opcion()])


# --- 5.1 Créditos ---

func _creditos() -> void:
	AudioManager.PlayTitleMusic()
	await abre("InfoScrolled", GameManager.GameState.InCredits, GameManager.MenuItem.Info_Back, 1)
	var musica := AudioManager.instance.musicSource
	comprueba(musica.clip == AudioManager.instance.levelEditorMusicClip and not AudioManager.instance.isPlayingTitleMusicClip,
		"suena la música del editor de niveles")
	var bloque: Node2D = escena.get_node("RollingTextSet")
	var rodillo: RollingText = bloque.get_node("RollingText")
	# Empieza en -11 (ya ha subido un fotograma) y sube 1,2 u/s
	var y0 := rodillo.y()
	comprueba(absf(y0 - (-11.0 + 1.2 * FOTOGRAMA)) < 0.001, "empieza en -11 (%.4f)" % y0)
	await frames(50)
	comprueba(absf(rodillo.y() - y0 - 1.2) < 0.001, "sube 1,2 u en 1 s (%.4f)" % (rodillo.y() - y0))
	# Al pasar de 34 vuelve a -11
	bloque.position.y = -33.99 * RollingText.PX
	await process_frame # 33,99 + 0,024 > 34
	comprueba(absf(rodillo.y() - (-11.0)) < 0.001, "pasado 34 vuelve a -11 (%.4f)" % rodillo.y())
	await process_frame
	comprueba(absf(rodillo.y() - (-11.0 + 1.2 * FOTOGRAMA)) < 0.001, "y sigue subiendo (%.4f)" % rodillo.y())
	# Textos traducidos
	var label := func(ruta: String) -> String: return escena.get_node(ruta + "/TextMesh/Label").text
	comprueba(label.call("CreditsText") == I18n.Fields["Info.CreditsText.text"], "título de créditos traducido")
	comprueba(label.call("RollingTextSet/TestingTitle") == I18n.Fields["Info.RollingTextSet.TestingTitle"], "bloque traducido")
	comprueba(label.call("BackText") == I18n.Fields["Info.BackText.text"], "volver traducido")
	# Adornos: santo y demonio animados, el jugador y la versión inactivos, bandas negras
	for n in ["Saint", "Daemon"]:
		var ap: AnimationPlayer = escena.get_node(n + "/AnimationPlayer")
		comprueba(ap.is_playing(), "%s animado" % n)
	comprueba(not escena.get_node("Player").visible and not escena.get_node("VersionText").visible, "jugador y versión ocultos")
	for n in ["TopBlackBand", "BottonBlackBand"]:
		comprueba((escena.get_node(n) as Sprite2D).self_modulate == Color.BLACK, "%s negra" % n)
	# Enter: título a los 0,25 s con info
	var r := await activa(KEY_ENTER)
	comprueba(r[0] == ["Title"] and absf(r[1] - 0.25) <= 0.05, "Enter: título a los 0,25 s (%s, %.2f)" % [r[0], r[1]])
	comprueba(estado() == "InTitle" and opcion() == "Info", "Enter: InTitle con info (%s, %s)" % [estado(), opcion()])
	comprueba(AyudaPruebas.sonidos().size() == 1, "Enter: suena el menú (%s)" % [AyudaPruebas.sonidos()])
	await frames(10)
	await _escape("InfoScrolled", GameManager.GameState.InCredits, GameManager.MenuItem.Info_Back, "InTitle", "Info")


# --- 5.2 Introducción ---

func _introduccion() -> void:
	# El texto: vacío hasta 1 s; después una letra cada 0,07 s (a 50 fps, cada 4 fotogramas: 0,08 s)
	await abre("Intro10", GameManager.GameState.InIntro, GameManager.MenuItem.StartAtLevel, 0)
	var texto: Label = escena.get_node("IntroInputCanvas/CanvasScaler/StoryText")
	var completo: String = I18n.Fields["Intro10.IntroInputCanvas.StoryText.text"]
	var t0 := GameManager.time
	var tiempos: Array[float] = []
	var largo := 0
	var n := 0
	while largo < 6 and n < 200:
		await process_frame
		n += 1
		if texto.text.length() > largo:
			largo = texto.text.length()
			tiempos.append(GameManager.time - t0)
		comprueba(completo.begins_with(texto.text), "el texto es un principio del traducido")
	comprueba(tiempos.size() == 6, "salen las letras de una en una (%s)" % [tiempos])
	if tiempos.size() == 6:
		comprueba(tiempos[0] >= 1.07 - 0.001 and tiempos[0] <= 1.07 + 2 * FOTOGRAMA + 0.001,
			"la primera letra, a 1 s + 0,07 s (%.2f)" % tiempos[0])
		for i in range(1, 6):
			var paso := tiempos[i] - tiempos[i - 1]
			comprueba(paso >= 0.07 - 0.001 and paso <= 0.07 + FOTOGRAMA + 0.001, "letra %d a 0,07 s de la anterior (%.2f)" % [i + 1, paso])
	# Al final, el texto completo
	await frames(int((completo.length() * 0.08 + 0.5) / FOTOGRAMA))
	comprueba(texto.text == completo, "al final se ve el texto entero")

	# La cadena hasta Main: Enter carga la siguiente a los 0,5 s, una sola vez
	GameManager.currentLevel = 1
	for c in [["Intro10", "Intro20", "InIntro"], ["Intro20", "Intro30", "InIntro"], ["Intro30", "Main", "InGame"]]:
		await abre(c[0], GameManager.GameState.InIntro, GameManager.MenuItem.StartAtLevel)
		var imagen := escena.get_node("Imagen") as Sprite2D
		comprueba(imagen != null and imagen.texture != null, "%s: tiene su imagen" % c[0])
		var r := await activa(KEY_ENTER)
		comprueba(r[0] == [c[1]] and absf(r[1] - 0.5) <= 0.05, "%s: Enter carga %s a los 0,5 s (%s, %.2f)" % [c[0], c[1], r[0], r[1]])
		comprueba(estado() == c[2], "%s: estado %s (%s)" % [c[0], c[2], estado()])
		await tecla(KEY_ENTER)
		await frames(30)
		comprueba(SceneManager.escenasPedidas.size() == 1, "%s: un segundo Enter no carga otra vez (%s)" % [c[0], SceneManager.escenasPedidas])
	comprueba(GameManager.currentLevel == 1, "la partida empieza en el nivel 1")
	# Enter antes de que acabe el texto: también carga (aquí, nada más abrir)
	await abre("Intro20", GameManager.GameState.InIntro, GameManager.MenuItem.StartAtLevel, 1)
	var r := await activa(KEY_ENTER)
	comprueba(r[0] == ["Intro30"], "Enter con el texto a medias también carga (%s)" % [r[0]])
	# Fire1 también vale
	await abre("Intro10", GameManager.GameState.InIntro, GameManager.MenuItem.StartAtLevel)
	r = await activa(KEY_CTRL)
	comprueba(r[0] == ["Intro20"], "el botón principal (Fire1) también carga (%s)" % [r[0]])
	# Escape en cada pantalla: título con empezar
	for n_ in ["Intro10", "Intro20", "Intro30"]:
		await _escape(n_, GameManager.GameState.InIntro, GameManager.MenuItem.StartAtLevel, "InTitle", "StartAtLevel")
