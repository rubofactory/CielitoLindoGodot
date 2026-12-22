## Capturas de Main (partida, con el panel de teclas) y Options a las cuatro escalas de resolución (menus 4.5).
## Necesita ventana real a pantalla completa (NO usar --headless):
##   godot --path . --script res://tests/test_capturas_escalas.gd
## Guarda en user://capturas_escalas/ la imagen del viewport por escena y escala: lo que dibuja el juego, a la
## resolución reducida (Godot la amplía a la pantalla). No se captura la pantalla: saldría lo que hubiera en ella
## (escritorio, pantalla de bloqueo) si la ventana no estuviera delante.
## Comprueba además que la imagen del viewport mide lo esperado y que la ventana sigue a pantalla completa.
## Usa su propia carpeta de datos: no toca el progreso ni las preferencias del jugador.
extends SceneTree

const CARPETA := "user://capturas_escalas"
var escena: Node
var fallos := 0


func abre(nombre: String, estado: GameManager.GameState, opcion: GameManager.MenuItem) -> void:
	if is_instance_valid(escena):
		await AyudaPruebas.cierra(self, escena)
	GameManager.currentGameState = estado
	GameManager.currentMenuItem = opcion
	GameManager.currentLevel = 1
	GameManager.currentLevelLeidoDelProgreso = true
	escena = load("res://scenes/%s.tscn" % nombre).instantiate()
	root.add_child(escena)
	current_scene = escena
	for i in 150: # que se abra el telón y vuelvan los textos
		await process_frame


func captura(nombre: String, esperado: Vector2i) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if absi(img.get_size().x - esperado.x) > 1 or absi(img.get_size().y - esperado.y) > 1: # Godot trunca el área 1.85:1
		fallos += 1
		printerr("FALLA: %s mide %s y se esperaba %s" % [nombre, img.get_size(), esperado])
	img.save_png(CARPETA.path_join(nombre + ".png"))
	print("captura: %s viewport %s ventana %s" % [nombre, img.get_size(), root.size])


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	AyudaPruebas.carpetaDeDatos("capturas_escalas")
	PlayerPrefs.Recargar("user://tests/capturas_escalas/PlayerPrefs.cfg")
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()
	GameManager.gameLicense = GameManager.GameLicense.Pay
	GameManager.debugMode = false
	SceneManager.soloRegistrar = true
	# En las ejecuciones de depuración VentanaDesarrollo pone la ventana a 1332x720 en su _ready: después se pasa a
	# pantalla completa, como arrancan las exportaciones
	for i in 5:
		await process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	for i in 30:
		await process_frame
	var pantallaCompleta := root.size == DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	if not pantallaCompleta:
		fallos += 1
		printerr("FALLA: la ventana no llegó a pantalla completa (%s)" % root.size)
	print("pantalla nativa: %dx%d, ventana %s" % [ResolutionSettings.AnchoNativo(), ResolutionSettings.AltoNativo(), root.size])

	for indice in ResolutionSettings.escalas.size():
		ResolutionSettings.IndiceActual = indice
		ResolutionSettings.Aplicar()
		var esperado := ResolutionSettings.TamanoDeImagen(root.size, 1332.0 / 720.0) if indice == 0 else root.content_scale_size
		for c in [["Main", GameManager.GameState.InGame, GameManager.MenuItem.StartAtLevel],
				["Options", GameManager.GameState.InOptions, GameManager.MenuItem.Options_Resolution]]:
			await abre(c[0], c[1], c[2])
			await captura("%s_%d_%dx%d" % [c[0].to_lower(), indice, ResolutionSettings.Ancho(), ResolutionSettings.Alto()], esperado)
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN \
				and DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			fallos += 1
			printerr("FALLA: la ventana dejó la pantalla completa a la escala %d" % indice)

	ResolutionSettings.IndiceActual = 0
	ResolutionSettings.Aplicar()
	if is_instance_valid(escena):
		await AyudaPruebas.cierra(self, escena)
	SceneManager.soloRegistrar = false
	print("test_capturas_escalas: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos else 0)
