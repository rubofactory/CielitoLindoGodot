## Pantallas finales (modo-arcade-y-finales 5.1 y 5.2; specs menus-navigation, requisitos Final del modo historia y
## Salir del final del modo historia, y arcade-mode, requisitos Pantallas de fin del arcade y Volver al título desde
## el fin del arcade).
## GameOver y EndingArcadeMode se abren como los deja LevelManager.cargaEscenaFinArcade: telón cerrado
## (loadSceneFromGame), InCredits y ArcadeMode_Back.
## Uso: godot --headless --path . --fixed-fps 50 --script res://tests/test_finales.gd
## Como en test_creditos_intro: teclas como eventos reales y SceneManager.soloRegistrar para ver qué escena se pide.
extends SceneTree

const CARPETA := "finales"
const FOTOGRAMA := 0.02
var escena: Node2D
var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame # AudioManager.instance se asigna en su _ready
	AyudaPruebas.carpetaDeDatos(CARPETA)
	AyudaPruebas.preferenciasDePrueba(CARPETA)
	PlayerPrefs.DeleteKey("Language")
	idioma("es")
	AyudaPruebas.espiaFuentes(["UISource", "musicSource"])
	SceneManager.soloRegistrar = true
	GameManager.gameLicense = GameManager.GameLicense.Pay
	# El Enter de GameOver y EndingArcadeMode lo atiende el MenuItemRoll persistente que crea el título
	await abre("Title", GameManager.GameState.InTitle, GameManager.MenuItem.StartAtLevel)

	await _finalDelModoHistoria("Ending10", "Ending.IntroInputCanvas.StoryText.text")
	await _finalDelModoHistoria("Ending10Free", "EndingFree.IntroInputCanvas.StoryText.text")
	await _salirDelFinal()

	for nombre in ["GameOver", "EndingArcadeMode"]:
		await _finDelArcade(nombre, "es", 12, 30)
		await _finDelArcade(nombre, "en", 3, 7)
		await _volverDelFinDelArcade(nombre)
	idioma("es")

	await frames(70) # que termine de abrirse el último telón antes de liberar el CurtainsManager
	await AyudaPruebas.cierra(self, escena)
	SceneManager.soloRegistrar = false
	print("test_finales: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


# --- Utilidades ---

func idioma(codigo: String) -> void:
	I18n.idiomaDelSistemaForzado = codigo
	I18n.LoadLanguage()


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
		printerr("FALLO: " + msg)


func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


# --- 5.1 Finales del modo historia ---

## Imagen y texto de su versión, letra a letra desde 1 s y a 0,07 s por letra
func _finalDelModoHistoria(nombre: String, clave: String) -> void:
	await abre(nombre, GameManager.GameState.InTitle, GameManager.MenuItem.StartAtLevel, 0)
	var imagen := escena.get_node("Imagen") as Sprite2D
	comprueba(imagen != null and imagen.texture.resource_path.ends_with("Intro10_lite.png"), "%s: imagen Intro10_lite" % nombre)
	# El fondo de calaveras de los finales sobrescribe el alfa del prefab (0,4745) a 1: se ve más claro que en las intros
	var fondo := escena.get_node("Fondo") as Sprite2D
	comprueba(fondo != null and fondo.self_modulate == Color.WHITE, "%s: fondo de calaveras opaco (%s)" % [nombre, fondo.self_modulate if fondo else null])
	var texto: Label = escena.get_node("IntroInputCanvas/CanvasScaler/StoryText")
	var completo: String = I18n.Fields[clave]
	comprueba(completo.length() > 20, "%s: hay texto traducido para %s" % [nombre, clave])
	var t0 := GameManager.time
	var tiempos: Array[float] = []
	var largo := 0
	var n := 0
	while largo < 4 and n < 200:
		await process_frame
		n += 1
		if texto.text.length() > largo:
			largo = texto.text.length()
			tiempos.append(GameManager.time - t0)
		comprueba(completo.begins_with(texto.text), "%s: el texto es un principio del traducido" % nombre)
	comprueba(tiempos.size() == 4, "%s: salen las letras de una en una (%s)" % [nombre, tiempos])
	if tiempos.size() == 4:
		comprueba(tiempos[0] >= 1.07 - 0.001 and tiempos[0] <= 1.07 + 2 * FOTOGRAMA + 0.001,
			"%s: la primera letra, a 1 s + 0,07 s (%.2f)" % [nombre, tiempos[0]])
		for i in range(1, 4):
			var paso := tiempos[i] - tiempos[i - 1]
			comprueba(paso >= 0.07 - 0.001 and paso <= 0.07 + FOTOGRAMA + 0.001,
					"%s: letra %d a 0,07 s de la anterior (%.2f)" % [nombre, i + 1, paso])
	await frames(int((completo.length() * 0.08 + 0.5) / FOTOGRAMA))
	comprueba(texto.text == completo, "%s: al final se ve el texto entero" % nombre)


## Enter lleva al título a los 0,5 s, una sola vez, aunque el texto no haya terminado; Escape no hace nada
func _salirDelFinal() -> void:
	for nombre in ["Ending10", "Ending10Free"]:
		await abre(nombre, GameManager.GameState.InTitle, GameManager.MenuItem.StartAtLevel, 2)
		_evento(KEY_ESCAPE, true)
		await process_frame
		_evento(KEY_ESCAPE, false)
		await frames(40)
		comprueba(SceneManager.escenasPedidas.is_empty(), "%s: Escape no hace nada (%s)" % [nombre, SceneManager.escenasPedidas])
		GameManager.currentGameState = GameManager.GameState.InGame # el estado lo fija HistoryModeInput al cargar
		var r := await activa(KEY_ENTER)
		comprueba(r[0] == ["Title"] and absf(r[1] - 0.5) <= 0.05, "%s: Enter carga Title a los 0,5 s (%s, %.2f)" % [nombre, r[0], r[1]])
		comprueba(estado() == "InTitle", "%s: con InTitle (%s)" % [nombre, estado()])
		await tecla(KEY_ENTER)
		await frames(30)
		# Con soloRegistrar la escena no cambia y el estado ya es InTitle: el MenuItemRoll del título atiende ese Enter
		# (en el juego ya estaría en el título). Lo que se comprueba es que el final no pide el título otra vez
		comprueba(SceneManager.escenasPedidas.count("Title") == 1, "%s: un segundo Enter no carga otra vez el título (%s)" % [nombre, SceneManager.escenasPedidas])


# --- 5.2 Pantallas de fin del arcade ---

## Abre la escena como la carga LevelManager al acabar el arcade, apuntando los sonidos desde la carga
func abreFinDelArcade(nombre: String, niveles: int, daemons: int) -> void:
	if is_instance_valid(escena):
		escena.free()
	GameManager.arcadeModeLevelsCounter = niveles
	GameManager.arcadeModeDaemonsCounter = daemons
	GameManager.loadSceneFromGame = true
	GameManager.currentGameState = GameManager.GameState.InCredits
	GameManager.currentMenuItem = GameManager.MenuItem.ArcadeMode_Back
	AyudaPruebas.olvidaSonidos()
	SceneManager.escenasPedidas.clear()
	escena = load("res://scenes/%s.tscn" % nombre).instantiate()
	root.add_child(escena)
	current_scene = escena


func _texto(ruta: String) -> String:
	return (escena.get_node(ruta + "/TextMesh/Label") as Label).text


## Rótulo, contadores y opción traducidos, música propia en bucle, telón que se abre, santo y demonio animados y
## "Volver" latiendo
func _finDelArcade(nombre: String, codigo: String, niveles: int, daemons: int) -> void:
	idioma(codigo)
	await abreFinDelArcade(nombre, niveles, daemons)
	var caso := "%s (%s)" % [nombre, codigo]
	var rotulo := "GameOverText" if nombre == "GameOver" else "MessageText"
	comprueba(_texto(rotulo) == I18n.Fields["%s.%s.text" % [nombre, rotulo]], "%s: rótulo traducido (%s)" % [caso, _texto(rotulo)])
	var niv: String = I18n.Fields["GameOver.LevelsCompletedText.text"] + str(niveles)
	var dem: String = I18n.Fields["GameOver.DaemonsText.text"] + str(daemons)
	comprueba(_texto("LevelsCompletedText") == niv, "%s: «%s» (%s)" % [caso, niv, _texto("LevelsCompletedText")])
	comprueba(_texto("DaemonsText") == dem, "%s: «%s» (%s)" % [caso, dem, _texto("DaemonsText")])
	comprueba(_texto("BackText") == I18n.Fields["%s.BackText.text" % nombre], "%s: volver traducido (%s)" % [caso, _texto("BackText")])
	if codigo == "es":
		comprueba(niv == "Niveles completados: %d" % niveles and dem == "Daemons: %d" % daemons, "%s: textos en español" % caso)
	else:
		comprueba(niv == "Levels completed: %d" % niveles and _texto("BackText") == "- Back -", "%s: textos en inglés" % caso)
	# Música propia, en bucle
	var campo := "gameOverMusicClip" if nombre == "GameOver" else "arcadeModeEndingClip"
	var musica := AyudaPruebas.registroDeSonidos().filter(func(r): return r[0] == "musicSource")
	comprueba(musica.size() == 1 and musica[0][1] == _clip(campo) and musica[0][2] == "Play",
		"%s: suena %s (%s)" % [caso, _clip(campo), musica])
	comprueba(AudioManager.instance.musicSource.loop and not AudioManager.instance.isPlayingTitleMusicClip,
		"%s: la música va en bucle y no es la del título" % caso)
	# El telón: cerrado 0,5 s y luego se abre con su sonido
	await process_frame
	comprueba(not GameManager.loadSceneFromGame, "%s: OpenCourtainsOnSceneLoad atiende la carga desde la partida" % caso)
	await frames(int(0.5 / FOTOGRAMA) + 2)
	comprueba(AyudaPruebas.sonidos().has(_clip("openCurtainClip")), "%s: se abre el telón (%s)" % [caso, AyudaPruebas.sonidos()])
	# Santo y demonio animados
	for adorno in [["Saint", "SaintStand"], ["Daemon", "DemonStand"]]:
		var ap := escena.get_node(adorno[0] + "/AnimationPlayer") as AnimationPlayer
		comprueba(ap.is_playing() and ap.current_animation == adorno[1], "%s: %s animado (%s)" % [caso, adorno[0], ap.current_animation])
	# "Volver" late: su escala cambia y no pasa de 1,1 veces la inicial
	var volver := escena.get_node("BackText") as Node2D
	var escalas: Array[float] = []
	for i in 40:
		await process_frame
		escalas.append(volver.scale.x)
	comprueba(escalas.max() > escalas.min() + 0.01 and escalas.max() <= 0.3 * 1.1 + 0.01,
		"%s: «Volver» late (%.3f..%.3f)" % [caso, escalas.min(), escalas.max()])
	comprueba(SceneManager.escenasPedidas.is_empty(), "%s: sin pulsar no se va (%s)" % [caso, SceneManager.escenasPedidas])


## Enter: sonido de menú y título a los 0,25 s, una vez; Escape: título al momento. Los dos con modo arcade resaltada
func _volverDelFinDelArcade(nombre: String) -> void:
	await abreFinDelArcade(nombre, 1, 1)
	await frames(2)
	AyudaPruebas.olvidaSonidos()
	var r := await activa(KEY_ENTER)
	comprueba(r[0] == ["Title"] and absf(r[1] - 0.25) <= 0.05, "%s: Enter carga Title a los 0,25 s (%s, %.2f)" % [nombre, r[0], r[1]])
	comprueba(AyudaPruebas.sonidos().count(_clip("menuClip")) == 1, "%s: Enter suena el menú (%s)" % [nombre, AyudaPruebas.sonidos()])
	comprueba(estado() == "InTitle" and opcion() == "ArcadeMode", "%s: Enter con InTitle y ArcadeMode (%s, %s)" % [nombre, estado(), opcion()])

	await abreFinDelArcade(nombre, 1, 1)
	await frames(2)
	_evento(KEY_ESCAPE, true)
	await process_frame
	var pedidas := SceneManager.escenasPedidas.duplicate()
	_evento(KEY_ESCAPE, false)
	await process_frame
	comprueba(pedidas == ["Title"], "%s: Escape pide el título al momento (%s)" % [nombre, pedidas])
	comprueba(estado() == "InTitle" and opcion() == "ArcadeMode", "%s: Escape con InTitle y ArcadeMode (%s, %s)" % [nombre, estado(), opcion()])
	await frames(20)
	comprueba(SceneManager.escenasPedidas == ["Title"], "%s: solo se pide el título una vez (%s)" % [nombre, SceneManager.escenasPedidas])
