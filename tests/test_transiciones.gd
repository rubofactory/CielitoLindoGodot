## Prueba de las transiciones con telón de Main (main-escena-y-niveles 7.1): spec level-gameplay.
## Con tiempo simulado: espera de 0,5 s (o 2 s al pasar de nivel), textos y ayuda ocultos con el telón en marcha y
## visibles al abrirse, cámara y música de cada pantalla, y salida al título con Escape.
## Necesita --fixed-fps 50 (delta exacto de 0,02 s):
## godot --headless --path . --fixed-fps 50 --script res://tests/test_transiciones.gd
extends SceneTree

const PX := 16.0
const DT := 0.02
var fallos := 0
var main: Node2D
var lm: LevelManager
var espia: EspiaFuente
var fuenteOriginal: AudioSource


## Fuente de sonido de interfaz que solo apunta los one-shots (sin sonar: nada queda en el servidor de audio)
class EspiaFuente extends AudioSource:
	var clips: Array = []

	func PlayOneShot(unClip: AudioStream, _volumeScale: float = 1.0) -> void:
		clips.append(unClip)


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func cerca(a: Vector2, b: Vector2, msg: String) -> void:
	comprueba(a.distance_to(b) < 0.01, "%s: %s, se esperaba %s" % [msg, a, b])


func camara() -> Vector2:
	return main.get_node("Main Camera").global_position


## Textos de partida (InGameCanvas) visibles
func textos() -> bool:
	return main.get_node("InGameCanvas").visible


func musica() -> AudioStream:
	return AudioManager.instance.musicSource.clip


## Espera hasta que se cumpla la condición; devuelve el tiempo de juego que ha pasado
func hasta(cond: Callable, maxFrames: int = 400) -> float:
	var t0 := GameManager.time
	var n := 0
	while not cond.call() and n < maxFrames:
		await process_frame
		n += 1
	return GameManager.time - t0


## Lanza una transición de Main y comprueba la espera, lo oculto mientras corre el telón y lo que vuelve al final.
func transicion(corrutina: String, espera: float, estadoFinal: GameManager.GameState,
		ayudaFinal: GameManager.PCControlsInfo) -> void:
	var estadoInicial := GameManager.currentGameState
	var ayudaInicial := GameManager.pcControlsInfo
	comprueba(textos() and ayudaInicial != GameManager.PCControlsInfo.None or estadoInicial == GameManager.GameState.InLevelEditor,
			"%s: antes, textos y ayuda visibles" % corrutina)
	lm.enterLevelCurtains(corrutina)
	# Espera inicial: nada cambia hasta que pasan 0,5 s (2 s con nextLevelCR)
	var t := await hasta(func(): return not textos())
	comprueba(absf(t - espera) <= DT + 0.001, "%s: espera de %s s antes del telón (%s s)" % [corrutina, espera, t])
	comprueba(GameManager.pcControlsInfo == GameManager.PCControlsInfo.None, "%s: ayuda oculta con el telón" % corrutina)
	comprueba(GameManager.currentGameState == estadoInicial, "%s: el cambio llega con el telón cerrado" % corrutina)
	# Cambio de pantalla con el telón cerrado: textos y ayuda siguen ocultos
	await hasta(_hecho.bind(corrutina, estadoFinal))
	comprueba(GameManager.currentGameState == estadoFinal, "%s: pantalla final" % corrutina)
	comprueba(not textos() and GameManager.pcControlsInfo == GameManager.PCControlsInfo.None,
			"%s: textos y ayuda ocultos durante el cambio" % corrutina)
	# Al abrirse el telón vuelven textos y ayuda
	await hasta(func(): return textos())
	comprueba(textos(), "%s: textos visibles al abrirse" % corrutina)
	comprueba(GameManager.pcControlsInfo == ayudaFinal, "%s: ayuda %s (%s)" % [corrutina, ayudaFinal, GameManager.pcControlsInfo])


## El cambio de la transición ya se ha hecho: otro nivel con nextLevelCR, la pantalla final con el resto
func _hecho(corrutina: String, estadoFinal: GameManager.GameState) -> bool:
	if corrutina == "nextLevelCR":
		return LevelManager.nivel != lm.get_meta("nivelAntes", -1)
	return GameManager.currentGameState == estadoFinal and LevelManager.levelDTO != null


func _initialize() -> void:
	var carpeta := AyudaPruebas.carpetaDeDatos("transiciones")
	PlayerPrefs.Recargar("user://tests/transiciones/PlayerPrefs.cfg")
	# Nivel de usuario U3 con el formato del editor, para la vuelta del editor a la partida
	var u3 := "3,P,P,P,P,P,P,P,P,P,P,P,P,P\n"
	for fila in 8:
		u3 += "3,P,%s,,,,,,,,,,PL,P\n" % ("D" if fila == 0 else "")
	u3 += "3,P,P,P,P,P,P,P,P,P,P,P,P,P\n"
	var f := FileAccess.open(carpeta.path_join("U3.csv"), FileAccess.WRITE)
	f.store_string(u3)
	f.close()
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()
	GameManager.arcadeMode = false
	GameManager.players = 1
	GameManager.gameLicense = GameManager.GameLicense.Pay
	GameManager.nivelMax = GameManager.calculateNivelMax()
	await process_frame # AudioManager.instance se asigna en su _ready
	espia = EspiaFuente.new()
	AudioManager.instance.add_child(espia)
	fuenteOriginal = AudioManager.instance.UISource
	AudioManager.instance.UISource = espia

	# --- Al entrar en Main: el telón se abre con textos y ayuda ocultos hasta que termina ---
	GameManager.currentLevel = 5
	GameManager.currentLevelLeidoDelProgreso = true
	GameManager.currentGameState = GameManager.GameState.InGame
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	lm = LevelManager.instance
	comprueba(not textos() and GameManager.pcControlsInfo == GameManager.PCControlsInfo.None,
			"al entrar: textos y ayuda ocultos")
	cerca(camara(), Vector2(15, -12) * PX, "al entrar en partida: cámara (15, 12)")
	comprueba(musica() in AudioManager.instance.musicClip, "al entrar en partida: música de juego")
	var t := await hasta(func(): return textos())
	# 0,5 s cerrado + 25 unidades a 40 u/s
	comprueba(t > 1.0 and t < 1.3, "al entrar: el telón tarda en abrirse (%s s)" % t)
	comprueba(GameManager.pcControlsInfo == GameManager.PCControlsInfo.InGameOnePlayer, "al entrar: ayuda de partida")

	# --- Siguiente nivel tras completar uno: espera de 2 s, nivel 6, misma cámara ---
	lm.set_meta("nivelAntes", LevelManager.nivel)
	await transicion("nextLevelCR", 2.0, GameManager.GameState.InGame, GameManager.PCControlsInfo.InGameOnePlayer)
	comprueba(LevelManager.nivel == 6, "nextLevelCR: nivel 6 (%d)" % LevelManager.nivel)
	cerca(camara(), Vector2(15, -12) * PX, "nextLevelCR: cámara en la partida")
	lm.remove_meta("nivelAntes")

	# --- De la partida al editor: cámara (16, 42), música del título ---
	await transicion("enterEditorFromLevelCR", 0.5, GameManager.GameState.InLevelEditor, GameManager.PCControlsInfo.None)
	cerca(camara(), Vector2(16, -42) * PX, "al editor: cámara (16, 42)")
	comprueba(musica() == AudioManager.instance.titleMusicClip, "al editor: música del título")

	# --- Del editor a la partida con el nivel de usuario U3: cámara (15, 12), música de juego ---
	GameManager.currentUserLevel = 3
	LevelManager.levelDTO = null
	await transicion("enterLevelFromEditorCR", 0.5, GameManager.GameState.InGame, GameManager.PCControlsInfo.InGameOnePlayer)
	cerca(camara(), Vector2(15, -12) * PX, "del editor: cámara (15, 12)")
	comprueba(musica() in AudioManager.instance.musicClip, "del editor: música de juego")
	comprueba(LevelManager.levelText.text.ends_with("U3"), "del editor: nivel U3 (%s)" % LevelManager.levelText.text)

	# --- Escape en la partida: sonido de menú, música parada, título con continuar y el nivel 6 ---
	await process_frame
	var sonidos := espia.clips.count(AudioManager.instance.menuClip)
	Input.action_press("Escape")
	await process_frame
	Input.action_release("Escape")
	comprueba(espia.clips.count(AudioManager.instance.menuClip) == sonidos + 1, "Escape: sonido de menú")
	comprueba(not AudioManager.instance.musicSource.isPlaying, "Escape: música parada")
	comprueba(GameManager.currentGameState == GameManager.GameState.InTitle, "Escape: al título")
	comprueba(GameManager.currentMenuItem == GameManager.MenuItem.StartAtLevel, "Escape: opción continuar")
	GameManager.currentLevel = 1
	GameManager.loadSceneFromGame = false
	await scene_changed # se cierra el telón y se carga Title
	comprueba(SceneManager.ultimaEscenaPedida == "Title", "Escape: se pide Title (%s)" % SceneManager.ultimaEscenaPedida)
	comprueba(GameManager.currentLevel == 6, "Escape: nivel 6 para continuar (%d)" % GameManager.currentLevel)
	comprueba(GameManager.loadSceneFromGame, "Escape: loadSceneFromGame")
	comprueba(current_scene != null and current_scene.scene_file_path == "res://scenes/Title.tscn", "Escape: se llega al título")
	main = current_scene # se cierra el título como Main
	await process_frame

	AudioManager.instance.UISource = fuenteOriginal
	espia.free()
	await AyudaPruebas.cierra(self, main)
	if fallos == 0:
		print("test_transiciones: OK")
	quit(1 if fallos > 0 else 0)
