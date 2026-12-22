## Opciones, resolución, idioma y borrar progreso (tareas 4.1 a 4.4 de menus; spec menus-navigation y display;
## design D3 y D5).
## Uso: godot --headless --path . --fixed-fps 50 --script res://tests/test_menu_opciones.gd
## Las teclas se simulan como eventos de teclado reales. SceneManager.soloRegistrar evita los cambios de escena: se
## comprueba qué escena se pide y cuándo, con la escena abierta a mano como si se llegara a ella.
extends SceneTree

const CARPETA := "menu_opciones"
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
	# MenuItemRoll se crea en el título: se abre uno y se deja su MenuItemRoll persistente
	await abre("Title", GameManager.GameState.InTitle, GameManager.MenuItem.StartAtLevel)

	await _opciones()
	await _resolucion()
	await _idioma()
	await _borrarProgreso()

	await AyudaPruebas.cierra(self, escena)
	ResolutionSettings.nativaForzada = Vector2i.ZERO
	SceneManager.soloRegistrar = false
	print("test_menu_opciones: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


# --- Utilidades ---

## Abre una escena de menú como si se llegara a ella con el estado y la opción dados
func abre(nombre: String, estado: GameManager.GameState, opcion_: GameManager.MenuItem) -> void:
	if is_instance_valid(escena):
		escena.free()
	GameManager.currentGameState = estado
	GameManager.currentMenuItem = opcion_
	escena = load("res://scenes/%s.tscn" % nombre).instantiate()
	root.add_child(escena)
	current_scene = escena
	await frames(20)
	AyudaPruebas.olvidaSonidos()
	SceneManager.escenasPedidas.clear()


func frames(n: int) -> void:
	for i in n:
		await process_frame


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


func pulsaYEspera(codigo: Key) -> void:
	await tecla(codigo)
	await frames(14)


## Pulsa la tecla y espera a que se pida una escena; devuelve [escenas pedidas, segundos]
func activa(codigo: Key) -> Array:
	var t0 := GameManager.time
	await tecla(codigo)
	var n := 0
	while SceneManager.escenasPedidas.is_empty() and n < 100:
		await process_frame
		n += 1
	return [SceneManager.escenasPedidas.duplicate(), GameManager.time - t0]


func menus() -> int:
	return AyudaPruebas.sonidos().count(AudioManager.instance.menuClip.resource_path.get_file().get_basename())


func opcion() -> String:
	return GameManager.MenuItem.keys()[GameManager.currentMenuItem]


func estado() -> String:
	return GameManager.GameState.keys()[GameManager.currentGameState]


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		printerr("FALLA: " + msg)


## Recorre con una tecla y comprueba cada opción a la que llega
func recorre(codigo: Key, esperadas: Array, nombre: String) -> void:
	for e in esperadas:
		await pulsaYEspera(codigo)
		comprueba(opcion() == e, "%s: %s (%s)" % [nombre, e, opcion()])


# --- 4.1 Opciones ---

func _opciones() -> void:
	await abre("Options", GameManager.GameState.InOptions, GameManager.MenuItem.Options_Language)
	await recorre(KEY_DOWN, ["Options_Resolution", "Options_DeleteProgress", "Options_Back", "Options_Language"], "opciones abajo")
	await recorre(KEY_UP, ["Options_Back", "Options_DeleteProgress", "Options_Resolution", "Options_Language"], "opciones arriba")
	comprueba(menus() == 8, "opciones: un sonido por movimiento (%d)" % menus())
	# [opción, escena, estado, opción después]
	for c in [["Options_Language", "Language", "InLanguageSelection", "Options_Language_Castellano"],
			["Options_DeleteProgress", "DeleteProgress", "InOptions", "Options_DeleteProgress_NO"],
			["Options_Back", "Title", "InTitle", "Options"]]:
		await abre("Options", GameManager.GameState.InOptions, GameManager.MenuItem[c[0]])
		var r := await activa(KEY_ENTER)
		comprueba(r[0] == [c[1]], "%s: pide %s (%s)" % [c[0], c[1], r[0]])
		comprueba(absf(r[1] - 0.25) <= 0.05, "%s: 0,25 s (%.2f)" % [c[0], r[1]])
		comprueba(estado() == c[2] and opcion() == c[3], "%s: %s y %s (%s, %s)" % [c[0], c[2], c[3], estado(), opcion()])
		await frames(10)
	await _escape("Options", GameManager.GameState.InOptions, GameManager.MenuItem.Options_Resolution,
		"Title", "InTitle", "Options")


## Escape: la escena destino se pide en el mismo fotograma, con la opción y el estado indicados
func _escape(nombre: String, estado_: GameManager.GameState, opcion_: GameManager.MenuItem, destino: String,
		estadoDestino: String, opcionDestino: String) -> void:
	await abre(nombre, estado_, opcion_)
	_evento(KEY_ESCAPE, true)
	await process_frame
	var pedidas := SceneManager.escenasPedidas.duplicate()
	_evento(KEY_ESCAPE, false)
	await process_frame
	comprueba(pedidas == [destino], "Escape en %s: pide %s al momento (%s)" % [nombre, destino, pedidas])
	comprueba(estado() == estadoDestino and opcion() == opcionDestino,
		"Escape en %s: %s y %s (%s, %s)" % [nombre, estadoDestino, opcionDestino, estado(), opcion()])
	comprueba(menus() == 0, "Escape en %s: sin sonido" % nombre)


# --- 4.2 Resolución ---

func _resolucion() -> void:
	ResolutionSettings.nativaForzada = Vector2i(1920, 1080)
	ResolutionSettings.IndiceActual = 0
	ResolutionSettings.Aplicar()
	var esperadas := [Vector2i(1440, 810), Vector2i(960, 540), Vector2i(720, 404), Vector2i(1920, 1080)]
	for i in esperadas.size():
		ResolutionSettings.Cambiar(1)
		var r := Vector2i(ResolutionSettings.Ancho(), ResolutionSettings.Alto())
		comprueba(r == esperadas[i], "escala %d: %s (%s)" % [ResolutionSettings.IndiceActual, esperadas[i], r])
		comprueba(PlayerPrefs.GetInt("ResolutionScaleIndex", -1) == ResolutionSettings.IndiceActual, "se guarda la escala")
	ResolutionSettings.Cambiar(-1)
	comprueba(ResolutionSettings.IndiceActual == 3, "hacia atrás desde la completa: 0,375")
	# Tamaño impar: 1366 x 768 -> 0,75: 1024,5 y 576 -> 1024 x 576; 0,375: 512,25 y 288 -> 512 x 288
	ResolutionSettings.nativaForzada = Vector2i(1366, 768)
	ResolutionSettings.IndiceActual = 1
	comprueba(Vector2i(ResolutionSettings.Ancho(), ResolutionSettings.Alto()) == Vector2i(1024, 576), "1366x768 a 0,75: 1024x576")
	ResolutionSettings.IndiceActual = 3
	comprueba(Vector2i(ResolutionSettings.Ancho(), ResolutionSettings.Alto()) == Vector2i(512, 288), "1366x768 a 0,375: 512x288")
	ResolutionSettings.nativaForzada = Vector2i(1920, 1080)
	# Viewport: a 0,5 se dibuja de verdad a 960x519 (1.85:1 dentro de 960x540); la cámara compensa el zoom para ver
	# lo mismo y el lienzo su escala
	ResolutionSettings.IndiceActual = 0
	ResolutionSettings.Aplicar()
	await abre("Options", GameManager.GameState.InOptions, GameManager.MenuItem.Options_Resolution)
	var cam: Camera2D = escena.get_node("Main Camera")
	var zoomCompleto := cam.zoom
	var capa := CanvasLayer.new()
	var lienzo := CanvasScaler.new() # ScaleWithScreenSize, 800x600 de referencia, como los lienzos de Main
	capa.add_child(lienzo)
	escena.add_child(capa)
	var escalaLienzo := lienzo.scale
	ResolutionSettings.IndiceActual = 2
	ResolutionSettings.Aplicar()
	await frames(2)
	comprueba(root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT and root.content_scale_size == Vector2i(960, 519)
		and root.content_scale_factor == 1.0, "a 0,5 se dibuja a 960x519 (%s, %s)" % [root.content_scale_size, root.content_scale_factor])
	comprueba(Vector2i(root.get_visible_rect().size) == Vector2i(960, 519), "área visible 960x519 (%s)" % root.get_visible_rect().size)
	comprueba(cam.zoom.is_equal_approx(zoomCompleto * 519.0 / 720.0), "zoom compensado (%s, %s)" % [cam.zoom, zoomCompleto])
	comprueba(lienzo.scale.is_equal_approx(escalaLienzo * 960.0 / 1332.0) and lienzo.size.is_equal_approx(Vector2(800, 432.5)),
		"el lienzo ocupa lo mismo (%s, %s, %s)" % [lienzo.scale, escalaLienzo, lienzo.size])
	var izq := cam.get_canvas_transform().affine_inverse() * Vector2.ZERO
	var der := cam.get_canvas_transform().affine_inverse() * root.get_visible_rect().size
	ResolutionSettings.IndiceActual = 0
	ResolutionSettings.Aplicar()
	await frames(2)
	var izq0 := cam.get_canvas_transform().affine_inverse() * Vector2.ZERO
	var der0 := cam.get_canvas_transform().affine_inverse() * root.get_visible_rect().size
	comprueba(izq.distance_to(izq0) < 1.0 and der.distance_to(der0) < 1.0, "se ve el mismo trozo de mundo (%s-%s, %s-%s)" % [izq, der, izq0, der0])
	comprueba(cam.zoom.is_equal_approx(zoomCompleto), "a escala completa, el zoom de siempre")
	ResolutionSettings.IndiceActual = 0
	ResolutionSettings.Aplicar()
	comprueba(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and root.content_scale_factor == 1.0,
		"a escala completa, como siempre")
	# Preferencias al arrancar: fuera de rango se ajusta; sin preferencia, la completa
	PlayerPrefs.SetInt("ResolutionScaleIndex", 7)
	ResolutionSettings.AplicarAlArrancar()
	comprueba(ResolutionSettings.IndiceActual == 3, "preferencia 7: escala 0,375 (%d)" % ResolutionSettings.IndiceActual)
	PlayerPrefs.SetInt("ResolutionScaleIndex", -1)
	ResolutionSettings.AplicarAlArrancar()
	comprueba(ResolutionSettings.IndiceActual == 0, "preferencia -1: escala completa (%d)" % ResolutionSettings.IndiceActual)
	PlayerPrefs.SetInt("ResolutionScaleIndex", 2)
	ResolutionSettings.AplicarAlArrancar()
	comprueba(ResolutionSettings.IndiceActual == 2, "preferencia 2: escala 0,5")
	PlayerPrefs.DeleteKey("ResolutionScaleIndex")
	ResolutionSettings.AplicarAlArrancar()
	comprueba(ResolutionSettings.IndiceActual == 0, "sin preferencia: escala completa")
	# En la pantalla de opciones: texto, Enter y flechas
	ResolutionSettings.IndiceActual = 0
	ResolutionSettings.Aplicar()
	await abre("Options", GameManager.GameState.InOptions, GameManager.MenuItem.Options_Resolution)
	var texto := func() -> String: return escena.get_node("ResolutionText/TextMesh/Label").text
	comprueba(texto.call() == "- Resolución: 1920x1080 -", "texto de la resolución (%s)" % texto.call())
	await pulsaYEspera(KEY_ENTER)
	comprueba(texto.call() == "- Resolución: 1440x810 -", "Enter baja la resolución (%s)" % texto.call())
	await pulsaYEspera(KEY_RIGHT)
	comprueba(texto.call() == "- Resolución: 960x540 -", "derecha baja la resolución (%s)" % texto.call())
	await pulsaYEspera(KEY_LEFT)
	comprueba(texto.call() == "- Resolución: 1440x810 -", "izquierda la sube (%s)" % texto.call())
	comprueba(menus() == 3, "un sonido por cambio (%d)" % menus())
	comprueba(SceneManager.escenasPedidas.is_empty(), "cambiar la resolución no carga escenas")
	ResolutionSettings.IndiceActual = 0
	ResolutionSettings.Aplicar()
	PlayerPrefs.DeleteKey("ResolutionScaleIndex")


# --- 4.3 Idioma ---

func _idioma() -> void:
	var castellano := GameManager.MenuItem.Options_Language_Castellano
	await abre("Language", GameManager.GameState.InLanguageSelection, castellano)
	await recorre(KEY_DOWN, ["Options_Language_Portugues", "Options_Language_Francais", "Options_Language_Back",
		"Options_Language_Castellano"], "idioma abajo")
	await recorre(KEY_UP, ["Options_Language_Back", "Options_Language_Francais", "Options_Language_Portugues",
		"Options_Language_Castellano"], "idioma arriba")
	# Columna derecha y lados
	GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Portugues
	await recorre(KEY_RIGHT, ["Options_Language_Italiano"], "portugués derecha")
	await recorre(KEY_DOWN, ["Options_Language_English", "Options_Language_Back"], "italiano abajo")
	GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_English
	await recorre(KEY_UP, ["Options_Language_Italiano", "Options_Language_Castellano"], "inglés arriba")
	GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Italiano
	await recorre(KEY_LEFT, ["Options_Language_Portugues"], "italiano izquierda")
	GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Francais
	await recorre(KEY_RIGHT, ["Options_Language_English"], "francés derecha")
	await recorre(KEY_LEFT, ["Options_Language_Francais"], "inglés izquierda")
	AyudaPruebas.olvidaSonidos()
	for o in ["Options_Language_Castellano", "Options_Language_Back"]:
		GameManager.currentMenuItem = GameManager.MenuItem[o]
		await recorre(KEY_RIGHT, [o], "%s no responde a los lados" % o)
	comprueba(menus() == 0, "sin movimiento no suena (%d)" % menus())
	# Elegir cada idioma
	for c in [["Options_Language_Francais", "FR", "Options"], ["Options_Language_Italiano", "IT", "Opzioni"],
			["Options_Language_Portugues", "PT", "Opções"], ["Options_Language_English", "EN", "Options"],
			["Options_Language_Castellano", "ES", "Opciones"]]:
		await abre("Language", GameManager.GameState.InLanguageSelection, GameManager.MenuItem[c[0]])
		var r := await activa(KEY_ENTER)
		comprueba(PlayerPrefs.GetString("Language") == c[1], "%s: se guarda %s (%s)" % [c[0], c[1], PlayerPrefs.GetString("Language")])
		comprueba(I18n.Fields["Options.OptionsText.text.options"] == c[2], "%s: textos recargados (%s)" % [c[0], I18n.Fields["Options.OptionsText.text.options"]])
		comprueba(r[0] == ["Title"] and absf(r[1] - 0.25) <= 0.05, "%s: título a los 0,25 s (%s, %.2f)" % [c[0], r[0], r[1]])
		comprueba(estado() == "InTitle" and opcion() == "StartAtLevel", "%s: InTitle y empezar (%s, %s)" % [c[0], estado(), opcion()])
	# El idioma se recuerda: otra carga lo lee de la preferencia
	PlayerPrefs.SetString("Language", "IT")
	PlayerPrefs.Recargar("user://tests/%s/PlayerPrefs.cfg" % CARPETA)
	I18n.LoadLanguage()
	comprueba(I18n.Fields["Options.OptionsText.text.options"] == "Opzioni", "el idioma guardado se recuerda")
	PlayerPrefs.SetString("Language", "ES")
	I18n.LoadLanguage()
	# Volver y Escape no cambian el idioma
	await abre("Language", GameManager.GameState.InLanguageSelection, GameManager.MenuItem.Options_Language_Back)
	var r := await activa(KEY_ENTER)
	comprueba(r[0] == ["Options"] and absf(r[1] - 0.25) <= 0.05, "volver: opciones a los 0,25 s (%s)" % [r[0]])
	comprueba(estado() == "InOptions" and opcion() == "Options_Language", "volver: InOptions con idioma (%s, %s)" % [estado(), opcion()])
	comprueba(PlayerPrefs.GetString("Language") == "ES", "volver no cambia el idioma")
	await _escape("Language", GameManager.GameState.InLanguageSelection, GameManager.MenuItem.Options_Language_Italiano,
		"Options", "InOptions", "Options_Language")
	comprueba(PlayerPrefs.GetString("Language") == "ES", "Escape no cambia el idioma")


# --- 4.4 Borrar progreso ---

func _borrarProgreso() -> void:
	await abre("DeleteProgress", GameManager.GameState.InOptions, GameManager.MenuItem.Options_DeleteProgress_NO)
	await recorre(KEY_RIGHT, ["Options_DeleteProgress_YES"], "no derecha")
	await recorre(KEY_LEFT, ["Options_DeleteProgress_NO"], "sí izquierda")
	AyudaPruebas.olvidaSonidos()
	await recorre(KEY_DOWN, ["Options_DeleteProgress_NO"], "abajo no hace nada")
	await recorre(KEY_UP, ["Options_DeleteProgress_NO"], "arriba no hace nada")
	comprueba(menus() == 0, "arriba y abajo no suenan")
	# No: vuelve a opciones con el progreso intacto
	_ponProgreso()
	await abre("DeleteProgress", GameManager.GameState.InOptions, GameManager.MenuItem.Options_DeleteProgress_NO)
	var r := await activa(KEY_ENTER)
	comprueba(r[0] == ["Options"] and absf(r[1] - 0.25) <= 0.05, "no: opciones a los 0,25 s (%s, %.2f)" % [r[0], r[1]])
	comprueba(estado() == "InOptions" and opcion() == "Options_DeleteProgress", "no: InOptions con borrar progreso (%s, %s)" % [estado(), opcion()])
	comprueba(PersistenceManager.instance.numeroDeNivelesCompletados() == 12, "no: el progreso sigue")
	# Sí: borra a los 0,5 s, conserva los niveles de usuario y va al título
	await abre("DeleteProgress", GameManager.GameState.InOptions, GameManager.MenuItem.Options_DeleteProgress_YES)
	var t0 := GameManager.time
	await tecla(KEY_ENTER)
	var borradoA := -1.0
	var n := 0
	while SceneManager.escenasPedidas.is_empty() and n < 100:
		if borradoA < 0 and PersistenceManager.instance.numeroDeNivelesCompletados() == 0:
			borradoA = GameManager.time - t0
		await process_frame
		n += 1
	if borradoA < 0 and PersistenceManager.instance.numeroDeNivelesCompletados() == 0:
		borradoA = GameManager.time - t0
	var espera := GameManager.time - t0
	comprueba(SceneManager.escenasPedidas == ["Title"] and absf(espera - 0.5) <= 0.05, "sí: título a los 0,5 s (%s, %.2f)" % [SceneManager.escenasPedidas, espera])
	comprueba(borradoA >= 0 and absf(borradoA - 0.5) <= 0.05, "sí: el progreso se borra a los 0,5 s (%.2f)" % borradoA)
	comprueba(PersistenceManager.instance.ultimoNivelCargado() == 1, "sí: el último nivel cargado es el 1")
	comprueba(FileAccess.file_exists(PersistenceManager.instance.RutaNivelDeUsuario(1)), "sí: los niveles de usuario siguen")
	comprueba(estado() == "InTitle" and opcion() == "StartAtLevel", "sí: InTitle con empezar (%s, %s)" % [estado(), opcion()])
	await _escape("DeleteProgress", GameManager.GameState.InOptions, GameManager.MenuItem.Options_DeleteProgress_YES,
		"Options", "InOptions", "Options_DeleteProgress")


## 12 niveles resueltos, el 20 como último cargado y un nivel de usuario U1.csv
func _ponProgreso() -> void:
	var arr: Array = []
	arr.resize(300)
	for i in 12:
		var s := LevelStatus.new()
		s.levelState = LevelManager.LevelResolution.Resolved
		arr[i] = s
	PersistenceManager.instance.GuardarProgresoDeNiveles(arr, 20)
	var f := FileAccess.open(PersistenceManager.instance.RutaNivelDeUsuario(1), FileAccess.WRITE)
	f.store_string("nivel de usuario de prueba\n")
	f.close()
