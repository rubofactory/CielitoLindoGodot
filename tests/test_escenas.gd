## Prueba de SceneManager y Arranque (main-escena-y-niveles 4.1).
## godot --headless --path . --script res://tests/test_escenas.gd
extends SceneTree

var fallos := 0


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


const CARPETA := "user://tests/escenas"


func _initialize() -> void:
	# Carpetas de datos propias: Arranque lee el progreso y no debe tocar el del jugador
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	PersistenceManager.instance.ConfigurarCarpetas(CARPETA, CARPETA + "/unity")
	# PantallaPedida
	comprueba(Arranque.PantallaPedida(PackedStringArray()) == GameManager.GameState.InGame, "sin argumento -> InGame")
	comprueba(Arranque.PantallaPedida(PackedStringArray(["--pantalla=selector"])) == GameManager.GameState.InLevelSelector, "selector")
	comprueba(Arranque.PantallaPedida(PackedStringArray(["--otro", "--pantalla=editor"])) == GameManager.GameState.InLevelEditor, "editor")
	comprueba(Arranque.PantallaPedida(PackedStringArray(["--pantalla=partida"])) == GameManager.GameState.InGame, "partida")
	comprueba(Arranque.PantallaPedida(PackedStringArray(["--pantalla=xyz"])) == GameManager.GameState.InGame, "desconocida -> InGame")
	# Rutas y desvío
	comprueba(SceneManager.RutaDeEscena("Main") == "res://scenes/Main.tscn", "ruta de Main")
	comprueba(not ResourceLoader.exists(SceneManager.RutaDeEscena("Title")), "Title aún no portada")
	SceneManager.LoadScene("Title")
	comprueba(SceneManager.ultimaEscenaPedida == "Title", "registra la escena pedida")
	await scene_changed
	comprueba(current_scene != null and current_scene.scene_file_path == "res://scenes/Arranque.tscn",
		"Title se desvía a Arranque (%s)" % (current_scene.scene_file_path if current_scene else "null"))
	comprueba(GameManager.currentGameState == GameManager.GameState.InGame, "Arranque pone InGame sin argumento")
	if fallos == 0:
		print("test_escenas: OK")
	quit(1 if fallos > 0 else 0)
