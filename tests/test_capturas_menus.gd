## Capturas de las escenas de menú para compararlas a ojo con la versión Unity (menus 3.2 y 6.2; modo-arcade-y-finales 5.4).
## Necesita ventana real (NO usar --headless):
##   godot --path . --script res://tests/test_capturas_menus.gd [-- en]
## Guarda en user://capturas_menus/ cada pantalla portada, en castellano (o en el idioma pasado tras --), con la
## opción de menú con la que se llega a ella. El título también en la versión Lite. GameOver y EndingArcadeMode, con
## 12 niveles y 30 daemons. Las escenas que aún no existen se saltan.
## Usa su propia carpeta de datos: no toca el progreso ni las preferencias del jugador.
extends SceneTree

const CARPETA := "user://capturas_menus"
var escena: Node
var fallos := 0
var idioma := "es"


## Abre una escena de menú como si se llegara a ella con el estado y la opción dados y espera los segundos dados
## (por tiempo y no por fotogramas, para comparar con capturas de Unity tomadas a los mismos segundos)
func abre(nombre: String, estado: GameManager.GameState, opcion: GameManager.MenuItem, segundos := 0.6) -> bool:
	if not ResourceLoader.exists("res://scenes/%s.tscn" % nombre):
		print("sin portar: ", nombre)
		return false
	if is_instance_valid(escena):
		await AyudaPruebas.cierra(self, escena)
	GameManager.currentGameState = estado
	GameManager.currentMenuItem = opcion
	escena = load("res://scenes/%s.tscn" % nombre).instantiate()
	root.add_child(escena)
	current_scene = escena
	var inicio := Time.get_ticks_msec()
	while Time.get_ticks_msec() - inicio < segundos * 1000.0:
		await process_frame
	return true


func captura(nombre: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var ruta := CARPETA.path_join("%s_%s.png" % [nombre, idioma])
	if img == null or img.save_png(ruta) != OK:
		fallos += 1
		printerr("FALLO: no se pudo guardar ", ruta)
	else:
		print("captura: ", ProjectSettings.globalize_path(ruta))


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		idioma = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	AyudaPruebas.carpetaDeDatos("capturas_menus")
	PlayerPrefs.Recargar("user://tests/capturas_menus/PlayerPrefs.cfg")
	I18n.idiomaDelSistemaForzado = idioma
	I18n.LoadLanguage()
	GameManager.gameLicense = GameManager.GameLicense.Pay
	SceneManager.soloRegistrar = true # que ninguna escena cambie a otra mientras se captura

	if await abre("Logo", GameManager.GameState.InTitle, GameManager.MenuItem.StartAtLevel, 1.5):
		await captura("logo_1_5s")
	if await abre("Title", GameManager.GameState.InTitle, GameManager.MenuItem.StartAtLevel):
		await captura("titulo")
	GameManager.gameLicense = GameManager.GameLicense.Free
	if await abre("Title", GameManager.GameState.InTitle, GameManager.MenuItem.ArcadeMode):
		await captura("titulo_lite")
	GameManager.gameLicense = GameManager.GameLicense.Pay
	if await abre("Options", GameManager.GameState.InOptions, GameManager.MenuItem.Options_Language):
		await captura("opciones")
	if await abre("Language", GameManager.GameState.InLanguageSelection, GameManager.MenuItem.Options_Language_Castellano):
		await captura("idioma")
	if await abre("DeleteProgress", GameManager.GameState.InOptions, GameManager.MenuItem.Options_DeleteProgress_NO):
		await captura("borrar_progreso")
	if await abre("InfoScrolled", GameManager.GameState.InCredits, GameManager.MenuItem.Info_Back, 5.0):
		await captura("creditos_5s")
	for n in ["Intro10", "Intro20", "Intro30"]:
		if await abre(n, GameManager.GameState.InIntro, GameManager.MenuItem.StartAtLevel, 8.0):
			await captura(n.to_lower() + "_8s")
	# Finales del modo historia, con el texto ya escrito en buena parte, como las intros
	for n in ["Ending10", "Ending10Free"]:
		if await abre(n, GameManager.GameState.InTitle, GameManager.MenuItem.StartAtLevel, 8.0):
			await captura(n.to_lower() + "_8s")
	# Fin del arcade con los contadores fijados, abiertas como desde el editor de Unity (sin venir de la partida,
	# así que sin telón), con «Volver» resaltada
	GameManager.arcadeModeLevelsCounter = 12
	GameManager.arcadeModeDaemonsCounter = 30
	GameManager.loadSceneFromGame = false
	for n in ["GameOver", "EndingArcadeMode"]:
		if await abre(n, GameManager.GameState.InCredits, GameManager.MenuItem.ArcadeMode_Back, 2.0):
			await captura(n.to_lower() + "_2s")

	if is_instance_valid(escena):
		await AyudaPruebas.cierra(self, escena)
	SceneManager.soloRegistrar = false
	print("test_capturas_menus: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos else 0)
