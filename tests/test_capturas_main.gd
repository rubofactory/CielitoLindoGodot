## Capturas de Main para compararlas a ojo con la versión Unity (main-escena-y-niveles 8.2).
## Necesita ventana real (NO usar --headless):
##   godot --path . --script res://tests/test_capturas_main.gd
## Guarda en user://capturas_main/: los niveles 1, 2, 100 y 200, el selector en el nivel 1 y en el 50 (con los
## niveles 1, 2 y 5 resueltos, para ver el fondo verde) y el panel de teclas en partida y en el selector.
## Usa su propia carpeta de datos: no toca el progreso del jugador.
extends SceneTree

const CARPETA := "user://capturas_main"
var main: Node2D
var fallos := 0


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
	# Espera a que se abra el telón (vuelven los textos de partida)
	var n := 0
	while not main.get_node("InGameCanvas").visible and n < 600:
		await process_frame
		n += 1


func captura(nombre: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var ruta := CARPETA.path_join(nombre + ".png")
	if img == null or img.save_png(ruta) != OK:
		fallos += 1
		printerr("FALLO: no se pudo guardar ", ruta)
	else:
		print("captura: ", ProjectSettings.globalize_path(ruta))


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	AyudaPruebas.carpetaDeDatos("capturas_main")
	PlayerPrefs.Recargar("user://tests/capturas_main/PlayerPrefs.cfg")
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()
	GameManager.arcadeMode = false
	GameManager.players = 1
	GameManager.gameLicense = GameManager.GameLicense.Pay
	GameManager.nivelMax = GameManager.calculateNivelMax()
	GameManager.showPCControls = false
	var arr: Array = []
	arr.resize(300)
	for n in [1, 2, 5]:
		var s := LevelStatus.new()
		s.levelState = LevelManager.LevelResolution.Resolved
		arr[n - 1] = s
	PersistenceManager.instance.GuardarProgresoDeNiveles(arr, 1)

	for nivel in [1, 2, 100, 200]:
		await abre_main(nivel, GameManager.GameState.InGame)
		await captura("nivel_%d" % nivel)
	await abre_main(1, GameManager.GameState.InLevelSelector)
	await captura("selector_1")
	GameManager.showPCControls = true
	await captura("selector_panel_teclas")
	GameManager.showPCControls = false
	await abre_main(50, GameManager.GameState.InLevelSelector)
	await captura("selector_50")
	await abre_main(1, GameManager.GameState.InGame)
	GameManager.showPCControls = true
	await captura("partida_panel_teclas")
	GameManager.showPCControls = false

	await AyudaPruebas.cierra(self, main)
	if fallos == 0:
		print("test_capturas_main: OK")
	quit(1 if fallos > 0 else 0)
