## Prueba de SceneManager y de la escena principal (main-escena-y-niveles 4.1; menus 2.3; modo-arcade-y-finales 5.3, design D6).
## godot --headless --path . --script res://tests/test_escenas.gd
extends SceneTree

var fallos := 0


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


const CARPETA := "user://tests/escenas"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	PersistenceManager.instance.ConfigurarCarpetas(CARPETA, CARPETA + "/unity")
	comprueba(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/Logo.tscn",
		"la escena principal es Logo, la primera del build de Unity")
	comprueba(not ResourceLoader.exists("res://scenes/Arranque.tscn"), "ya no existe la escena provisional Arranque")
	# Rutas
	comprueba(SceneManager.RutaDeEscena("Main") == "res://scenes/Main.tscn", "ruta de Main")
	# Ya están todas las escenas que carga el juego: Ending10 se abre (modo-arcade-y-finales D6)
	for nombre in ["Ending10", "Ending10Free", "GameOver", "EndingArcadeMode"]:
		comprueba(ResourceLoader.exists(SceneManager.RutaDeEscena(nombre)), "%s portada" % nombre)
	GameManager.currentGameState = GameManager.GameState.InGame
	SceneManager.LoadScene("Ending10")
	comprueba(SceneManager.ultimaEscenaPedida == "Ending10", "registra la escena pedida")
	comprueba(current_scene == null or current_scene.scene_file_path != "res://scenes/Ending10.tscn",
		"el cambio de escena es diferido, como en Unity")
	await scene_changed
	comprueba(current_scene != null and current_scene.scene_file_path == "res://scenes/Ending10.tscn",
		"se abre Ending10 (%s)" % (current_scene.scene_file_path if current_scene else "null"))
	comprueba(GameManager.currentGameState == GameManager.GameState.InGame, "LoadScene no cambia el estado")
	# soloRegistrar apunta sin cambiar de escena
	var antes := current_scene
	SceneManager.soloRegistrar = true
	SceneManager.LoadScene("Options")
	await process_frame
	await process_frame
	comprueba(current_scene == antes and SceneManager.ultimaEscenaPedida == "Options", "soloRegistrar no cambia de escena")
	SceneManager.soloRegistrar = false
	if fallos == 0:
		print("test_escenas: OK")
	quit(1 if fallos > 0 else 0)
