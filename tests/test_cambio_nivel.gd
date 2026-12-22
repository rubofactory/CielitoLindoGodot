## Teclas de nivel del personaje (movimiento-jugador 6.2; delta level-gameplay): R reinicia el nivel (del juego o de
## usuario) con 0,5 s de bloqueo, Q sale al título con 1,5 s de bloqueo, X y Z saltan de nivel solo en depuración;
## solo atiende el personaje que tiene el control, así cada tecla actúa una sola vez con dos personajes.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_cambio_nivel.gd
extends SceneTree

const NOMBRE := "cambio_nivel"

var fallos := 0
var main: Node2D
var carpeta: String


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func _initialize() -> void:
	main = await AyudaPruebas.abreMain(self, NOMBRE)
	carpeta = "user://tests/" + NOMBRE

	await _reinicio()
	await _dosRSeguidas()
	await _nivelDeUsuario()
	await _soloConElControl()
	await _saltos()
	await _sinDepuracion()
	await _salidaConQ() # la última: cambia de escena

	await AyudaPruebas.cierra(self, main)
	print("test_cambio_nivel: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

func frames(n: int) -> void:
	for i in n:
		await process_frame


## Pulsa una tecla durante un fotograma (GetKeyDown)
func pulsa(accion: String) -> void:
	Input.action_press(accion)
	await process_frame
	Input.action_release(accion)
	await process_frame


func cargaNivel(n: int) -> void:
	LevelManager.nivel = n
	LevelManager.cargaYDibujaNivel()
	await frames(30) # más de medio segundo: se acaba el bloqueo de R que quedara


func menus() -> int:
	var clip := (AudioManager.instance.menuClip as AudioStream).resource_path.get_file().get_basename()
	return AyudaPruebas.sonidos().count(clip)


func rocas() -> Array[Node]:
	return LevelManager.levelDTO.rocksInstancesList


func demonios() -> int:
	return LevelManager.levelDTO.demonsInstancesList.size()


# --- Casos ---

## Atascado: una roca fuera de su sitio y el jugador a mitad de camino; R vuelve al estado inicial
func _reinicio() -> void:
	await cargaNivel(1)
	var pl: PlayerMovementCR = main.get_node("Player")
	var posJugador := pl.global_position
	var posRocas := rocas().map(func(r): return r.global_position)
	var nDemonios := demonios()
	comprueba(rocas().size() > 0 and nDemonios > 0, "nivel 1: tiene rocas y demonios")
	var roca: Node2D = rocas()[0]
	roca.global_position += Vector2(32, -64)
	pl.global_position += Vector2(48, 0)
	var dto := LevelManager.levelDTO
	AyudaPruebas.olvidaSonidos()
	await pulsa("R")
	comprueba(LevelManager.levelDTO != dto, "R: se vuelve a cargar el nivel")
	comprueba(LevelManager.nivel == 1 and not LevelManager.loadFromEditor, "R: el mismo nivel del juego")
	comprueba(rocas().map(func(r): return r.global_position) == posRocas, "R: las rocas en su sitio")
	comprueba(demonios() == nDemonios, "R: los mismos demonios (%d)" % demonios())
	comprueba(pl.global_position == posJugador, "R: el jugador en su celda inicial")
	comprueba(menus() == 1, "R: sonido de menú (%d)" % menus())


## Dos R en menos de 0,5 s cargan el nivel una vez; pasado el bloqueo, otra R vuelve a cargarlo
func _dosRSeguidas() -> void:
	await cargaNivel(1)
	AyudaPruebas.olvidaSonidos()
	await pulsa("R")
	var dto := LevelManager.levelDTO
	await frames(18) # 0,4 s después de la primera
	await pulsa("R")
	comprueba(LevelManager.levelDTO == dto, "segunda R antes de 0,5 s: no recarga")
	comprueba(menus() == 1, "segunda R antes de 0,5 s: sin sonido (%d)" % menus())
	await frames(5) # ya ha pasado medio segundo
	await pulsa("R")
	comprueba(LevelManager.levelDTO != dto, "R pasado el bloqueo: recarga")


## Probando el nivel de usuario 3 desde el editor, R vuelve a cargar el nivel de usuario 3
func _nivelDeUsuario() -> void:
	await AyudaPruebas.cargaNivel(self, carpeta, 3, {Vector2i(2, 8): "PL", Vector2i(6, 8): "R", Vector2i(9, 8): "D"})
	await frames(30)
	LevelManager.nivel = 5 # el nivel del juego no debe cargarse
	var dto := LevelManager.levelDTO
	await pulsa("R")
	comprueba(LevelManager.levelDTO != dto, "U3: R recarga")
	comprueba(LevelManager.loadFromEditor, "U3: sigue siendo un nivel de usuario")
	comprueba(LevelManager.levelText.text.ends_with("U3"), "U3: texto del nivel (%s)" % LevelManager.levelText.text)
	comprueba(rocas().size() == 1 and demonios() == 1, "U3: sus elementos (%d rocas, %d demonios)" % [rocas().size(), demonios()])


## Con dos personajes, cada tecla actúa una vez, la atienda el jugador o el co-jugador; sin control, nadie
func _soloConElControl() -> void:
	await cargaNivel(200)
	comprueba(LevelManager.levelHasCoPlayer(), "nivel 200: con co-jugador")
	for quien in [GameInputManager.PlayerControlID.MainPlayer, GameInputManager.PlayerControlID.CoPlayer]:
		GameManager.playerControlID = quien
		AyudaPruebas.olvidaSonidos()
		await pulsa("X")
		comprueba(LevelManager.nivel == GameManager.nivelMin, "X con el control %d: un solo salto (%d)" % [quien, LevelManager.nivel])
		comprueba(menus() == 1, "X con el control %d: un sonido (%d)" % [quien, menus()])
		await cargaNivel(200)
		GameManager.playerControlID = quien
		AyudaPruebas.olvidaSonidos()
		await pulsa("R")
		comprueba(menus() == 1, "R con el control %d: una sola recarga (%d sonidos)" % [quien, menus()])
		await cargaNivel(200)
	GameManager.playerControlID = GameInputManager.PlayerControlID.NoControlForPlayer
	var dto := LevelManager.levelDTO
	AyudaPruebas.olvidaSonidos()
	await pulsa("R")
	await pulsa("X")
	comprueba(LevelManager.levelDTO == dto and LevelManager.nivel == 200 and menus() == 0, "sin control: R y X no hacen nada")


## Depuración: X en el 3 carga el 4 y Z en el 1 (versión de pago) carga el 200
func _saltos() -> void:
	comprueba(GameManager.debugMode and GameManager.gameLicense == GameManager.GameLicense.Pay, "depuración y versión de pago")
	await cargaNivel(3)
	AyudaPruebas.olvidaSonidos()
	await pulsa("X")
	comprueba(LevelManager.nivel == 4, "X en el 3: nivel 4 (%d)" % LevelManager.nivel)
	comprueba(LevelManager.levelText.text.ends_with("4"), "X en el 3: texto del nivel 4 (%s)" % LevelManager.levelText.text)
	comprueba(menus() == 1, "X: sonido de menú")
	await pulsa("Z")
	comprueba(LevelManager.nivel == 3, "Z en el 4: nivel 3 (%d)" % LevelManager.nivel)
	await cargaNivel(1)
	await pulsa("Z")
	comprueba(LevelManager.nivel == 200, "Z en el 1: nivel 200 (%d)" % LevelManager.nivel)


## Sin depuración, X y Z no hacen nada
func _sinDepuracion() -> void:
	await cargaNivel(3)
	GameManager.debugMode = false
	var dto := LevelManager.levelDTO
	AyudaPruebas.olvidaSonidos()
	await pulsa("X")
	await pulsa("Z")
	comprueba(LevelManager.nivel == 3 and LevelManager.levelDTO == dto and menus() == 0, "sin depuración: X y Z no hacen nada")
	GameManager.debugMode = true


## Q en el nivel 8: sonido, música parada, título con continuar en el nivel 8; otra Q durante la salida no hace nada
func _salidaConQ() -> void:
	await cargaNivel(8)
	await frames(80) # la primera Q necesita 1,5 s de partida (initialtime empieza en 0)
	comprueba(AudioManager.instance.musicSource.isPlaying, "nivel 8: suena la música")
	GameManager.currentLevel = 1
	GameManager.loadSceneFromGame = false
	AyudaPruebas.olvidaSonidos()
	await pulsa("Q")
	comprueba(menus() == 1, "Q: sonido de menú (%d)" % menus())
	comprueba(not AudioManager.instance.musicSource.isPlaying, "Q: música parada")
	comprueba(GameManager.currentGameState == GameManager.GameState.InTitle, "Q: al título")
	comprueba(GameManager.currentMenuItem == GameManager.MenuItem.StartAtLevel, "Q: opción continuar")
	# Otra Q mientras se cierra el telón no sale otra vez. Se vuelve un momento a InGame para que la Q llegue a
	# GameInputManager; aun así no la atiende nadie, porque el telón quita el control a los dos personajes, y el
	# bloqueo de 1,5 s (initialtime) no llega a notarse: quitarlo es una mutación equivalente
	await frames(20)
	GameManager.currentGameState = GameManager.GameState.InGame
	await pulsa("Q")
	GameManager.currentGameState = GameManager.GameState.InTitle
	comprueba(menus() == 1, "otra Q durante la salida: se ignora (%d sonidos)" % menus())
	await scene_changed # se cierra el telón y se carga Title
	comprueba(SceneManager.ultimaEscenaPedida == "Title", "Q: se pide Title (%s)" % SceneManager.ultimaEscenaPedida)
	comprueba(GameManager.currentLevel == 8, "Q: continuar ofrece el nivel 8 (%d)" % GameManager.currentLevel)
	comprueba(GameManager.loadSceneFromGame, "Q: loadSceneFromGame")
	comprueba(current_scene != null and current_scene.scene_file_path == "res://scenes/Title.tscn", "Q: se llega al título")
	main = current_scene # se cierra el título como Main
	await process_frame
