## Modo arcade (modo-arcade-y-finales 2.3 y 3.1; spec arcade-mode): arranque, temporizador, tiempo por nivel
## completado, penalización al reiniciar, aviso de poco tiempo, progreso del modo historia intacto, truenos, fin del
## arcade y game over. Las escenas que se piden no se cargan (SceneManager.soloRegistrar).
## godot --headless --path . --fixed-fps 50 --script res://tests/test_arcade.gd
## Con --fixed-fps 50 cada fotograma dura 0,02 s: el temporizador baja un segundo cada 50 fotogramas.
extends SceneTree

const NOMBRE := "arcade"

var fallos := 0
var main: Node2D
var lm: LevelManager
var _tiempoPrevio: int # tiempo del temporizador en el último fotograma antes de completar el nivel


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func _initialize() -> void:
	await _modoHistoria()
	main = await AyudaPruebas.abreMain(self, NOMBRE, true)
	lm = LevelManager.instance
	AyudaPruebas.espiaFuentes(["UISource", "musicSource"])
	await _arranque()
	await _tic()
	await _formato()
	await _penalizacion()
	await _corteDelRotulo()
	await _avisoDePocoTiempo()
	await _nivelCompletado()
	await _progresoIntacto()
	await _trueno()
	await _finDelArcade()
	await _gameOver()

	SceneManager.soloRegistrar = false
	await AyudaPruebas.cierra(self, main)
	print("test_arcade: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


func cuenta(campo: String) -> int:
	return AyudaPruebas.sonidos().count(_clip(campo))


## Espera, como mucho n fotogramas, a que se cumpla la condición. Devuelve los fotogramas esperados o -1
func hasta(cond: Callable, n: int) -> int:
	for i in n:
		if cond.call():
			return i
		await process_frame
	return n if cond.call() else -1


func rotulo() -> Label:
	return LevelManager.addedTimeText


func colorRotulo() -> Color:
	return rotulo().get_theme_color("font_color")


func pitch() -> float:
	return AudioManager.instance.musicSource.pitch


## Fija el tiempo y vuelve a arrancar el temporizador, que muestra el tiempo y cuenta desde ahí
func ponTiempo(segundos: int) -> void:
	lm.currentTimeInSeconds = segundos
	lm.startTimer()


# --- Casos ---

## Modo historia: la interfaz del arcade no se ve
func _modoHistoria() -> void:
	var historia := await AyudaPruebas.abreMain(self, NOMBRE)
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(not LevelManager.timerText.visible and not LevelManager.thunderImage.visible
			and not LevelManager.numberOfThundersText.visible and not LevelManager.addedTimeText.visible,
			"modo historia: sin temporizador ni truenos")
	await AyudaPruebas.cierra(self, historia)


## Arcade: nivel 1, 0:30, la interfaz visible y los contadores a cero
func _arranque() -> void:
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(GameManager.arcadeMode, "sigue en modo arcade (la interfaz del arcade está en Main)")
	comprueba(LevelManager.nivel == 1, "empieza en el nivel 1 (%d)" % LevelManager.nivel)
	comprueba(LevelManager.timerText.text == "0:30", "temporizador a 0:30 (%s)" % LevelManager.timerText.text)
	comprueba(LevelManager.timerText.visible and LevelManager.thunderImage.visible and LevelManager.numberOfThundersText.visible,
			"temporizador y truenos visibles")
	comprueba(not LevelManager.addedTimeText.visible, "sin rótulo de tiempo al empezar")
	comprueba(GameManager.arcadeModeLevelsCounter == 0 and GameManager.arcadeModeDaemonsCounter == 0,
			"contadores a cero")
	comprueba(GameManager.arcadeModeThundersAvailable == 3, "3 truenos (%d)" % GameManager.arcadeModeThundersAvailable)
	comprueba(LevelManager.numberOfThundersText.text == "x3", "se ve x3 (%s)" % LevelManager.numberOfThundersText.text)


## Un segundo cada 50 fotogramas
func _tic() -> void:
	ponTiempo(30)
	var f := await hasta(func(): return LevelManager.timerText.text == "0:29", 60)
	comprueba(f >= 48 and f <= 51, "baja a 0:29 en 1 s (%d fotogramas)" % f)
	await AyudaPruebas.fotogramas(self, 200)
	comprueba(LevelManager.timerText.text == "0:25" and lm.currentTimeInSeconds == 25,
			"0:25 tras 5 s (%s)" % LevelManager.timerText.text)


## m:ss
func _formato() -> void:
	lm.stopTimer()
	for c in [[75, "1:15"], [5, "0:05"], [600, "10:00"], [0, "0:00"], [6000, "99:59"]]:
		lm.writeTimer(c[0])
		comprueba(LevelManager.timerText.text == c[1], "%d s se ve %s (%s)" % [c[0], c[1], LevelManager.timerText.text])


## Reiniciar: −9 s sin bajar de 0, «- 10» en rojo que se desvanece en 2 s y el aviso de penalización
func _penalizacion() -> void:
	ponTiempo(20)
	AyudaPruebas.olvidaSonidos()
	LevelManager.penaltyInReloadTime()
	comprueba(lm.currentTimeInSeconds == 11, "20 - 9 = 11 (%d)" % lm.currentTimeInSeconds)
	comprueba(rotulo().visible and rotulo().text == "- 10", "rótulo «- 10» (%s)" % rotulo().text)
	var c := colorRotulo()
	comprueba(c.r == 1.0 and c.g == 0.0 and c.b == 0.0 and c.a > 0.95, "rótulo rojo y opaco (%s)" % c)
	comprueba(cuenta("penaltyOnTimeClip") == 1, "suena la penalización (%s)" % [AyudaPruebas.sonidos()])
	await AyudaPruebas.fotogramas(self, 50)
	comprueba(rotulo().visible and absf(colorRotulo().a - 0.49) < 0.03, "a mitad del fundido (%s)" % colorRotulo())
	var f := await hasta(func(): return not rotulo().visible, 80)
	comprueba(f >= 45 and f <= 55, "se oculta a los 2 s (%d fotogramas más)" % f)
	# Con 5 s se queda en 0 (el temporizador no llega a dar un tic)
	ponTiempo(5)
	LevelManager.penaltyInReloadTime()
	comprueba(lm.currentTimeInSeconds == 0, "con 5 s se queda en 0 (%d)" % lm.currentTimeInSeconds)
	lm.stopTimer()
	await AyudaPruebas.fotogramas(self, 110)
	# Con la tecla R: una sola penalización por pulsación
	ponTiempo(40)
	await AyudaPruebas.fotogramas(self, 2)
	AyudaPruebas.olvidaSonidos()
	Input.action_press("R")
	await AyudaPruebas.fotogramas(self, 3)
	Input.action_release("R")
	await AyudaPruebas.fotogramas(self, 3)
	comprueba(lm.currentTimeInSeconds == 31, "R resta 9 s una vez (%d)" % lm.currentTimeInSeconds)
	comprueba(cuenta("penaltyOnTimeClip") == 1, "R: una penalización (%s)" % [AyudaPruebas.sonidos()])
	await AyudaPruebas.fotogramas(self, 110)


## Un rótulo nuevo corta al anterior: el fundido del primero no oculta al segundo
func _corteDelRotulo() -> void:
	ponTiempo(60)
	LevelManager.penaltyInReloadTime()
	await AyudaPruebas.fotogramas(self, 60)
	lm.extendTime()
	comprueba(rotulo().text == "+ 30" and colorRotulo().g == 1.0 and colorRotulo().r == 0.0 and colorRotulo().a > 0.95,
			"«+ 30» verde y opaco (%s)" % colorRotulo())
	await AyudaPruebas.fotogramas(self, 60) # el primero ya habría terminado (100 fotogramas)
	comprueba(rotulo().visible and rotulo().text == "+ 30", "el segundo sigue visible")
	var c := colorRotulo()
	comprueba(c.r == 0.0 and c.g == 1.0 and absf(c.a - 0.52) < 0.03,
			"el fundido del primero no toca al segundo: verde y alfa 0,52 (%s)" % c)
	var f := await hasta(func(): return not rotulo().visible, 100)
	comprueba(f >= 58 and f <= 70, "«+ 30» se oculta a los 2,5 s (%d fotogramas más)" % f)


## Con 10 s o menos, tono 1,1 y el temporizador late; por encima, tono 1 y sin latido
func _avisoDePocoTiempo() -> void:
	ponTiempo(11)
	comprueba(is_equal_approx(pitch(), 1.0) and not LevelManager.timerTextAnimator.active, "con 11 s, sin aviso")
	await hasta(func(): return lm.currentTimeInSeconds == 10, 60)
	comprueba(is_equal_approx(pitch(), 1.1), "con 10 s, tono 1,1 (%s)" % pitch())
	comprueba(LevelManager.timerTextAnimator.active, "con 10 s, el temporizador late")
	ponTiempo(16)
	await hasta(func(): return lm.currentTimeInSeconds == 15, 60)
	comprueba(is_equal_approx(pitch(), 1.0) and not LevelManager.timerTextAnimator.active and LevelManager.timerText.scale == Vector2.ONE,
			"con 15 s, tono 1 y sin latido")


## Completar el nivel con unos 8 s: +31, «+ 30», subida de nivel, sin aviso, temporizador parado en la transición
## y en marcha en el nivel 2
func _nivelCompletado() -> void:
	ponTiempo(9)
	await hasta(func(): return lm.currentTimeInSeconds == 8, 60)
	comprueba(is_equal_approx(pitch(), 1.1), "con 8 s, en aviso")
	AyudaPruebas.olvidaSonidos()
	LevelManager.killAllDaemons()
	# Los demonios tardan en salir de la pantalla: puede caer otro tic antes de completar el nivel
	comprueba(await hasta(func():
		if LevelManager.levelInGameStatus == 0:
			_tiempoPrevio = lm.currentTimeInSeconds
		return LevelManager.levelInGameStatus == 1, 120) >= 0, "nivel completado")
	var esperado := _tiempoPrevio + 31
	comprueba(_tiempoPrevio <= 8 and _tiempoPrevio >= 6 and lm.currentTimeInSeconds == esperado,
			"%d + 31 = %d (%d)" % [_tiempoPrevio, esperado, lm.currentTimeInSeconds])
	comprueba(rotulo().visible and rotulo().text == "+ 30", "rótulo «+ 30»")
	comprueba(cuenta("levelUpClip") == 1 and cuenta("levelCompletedClip") == 0,
			"suena la subida de nivel y no el nivel completado (%s)" % [AyudaPruebas.sonidos()])
	comprueba(is_equal_approx(pitch(), 1.0) and not LevelManager.timerTextAnimator.active, "sale del aviso al completar")
	comprueba(GameManager.arcadeModeLevelsCounter == 1, "un nivel completado (%d)" % GameManager.arcadeModeLevelsCounter)
	comprueba(LevelManager.levelStatusArray[0] == null, "el nivel 1 no se marca resuelto en el progreso")
	await AyudaPruebas.fotogramas(self, 100)
	comprueba(lm.currentTimeInSeconds == esperado, "parado durante la transición (%d)" % lm.currentTimeInSeconds)
	comprueba(await hasta(func(): return LevelManager.nivel == 2 and LevelManager.levelDTO != null, 400) >= 0,
			"se carga el nivel 2")
	comprueba(LevelManager.timerText.text == "0:%02d" % esperado, "el nivel 2 empieza con %d s (%s)" % [esperado, LevelManager.timerText.text])
	await hasta(func(): return lm.currentTimeInSeconds == esperado - 1, 60)
	comprueba(lm.currentTimeInSeconds == esperado - 1, "y sigue contando (%d)" % lm.currentTimeInSeconds)
	await AyudaPruebas.fotogramas(self, 150) # el telón termina de abrirse


## El arcade no guarda progreso ni cambia el nivel del modo historia
func _progresoIntacto() -> void:
	var ruta := PersistenceManager.instance.carpetaDatos.path_join("levelsStatusPC.json")
	comprueba(not FileAccess.file_exists(ruta), "el arcade no escribe el fichero de progreso")
	comprueba(GameManager.currentLevel == 1, "el nivel del modo historia sigue en 1 (%d)" % GameManager.currentLevel)


## Cada 10 niveles, un trueno: 0,75 s después el contador pasa a x4 en verde, late 2 s y vuelve a su color
func _trueno() -> void:
	GameManager.playerControlID = GameInputManager.PlayerControlID.MainPlayer
	GameManager.arcadeModeLevelsCounter = 9
	ponTiempo(60)
	var color0 := LevelManager.numberOfThundersText.get_theme_color("font_color")
	AyudaPruebas.olvidaSonidos()
	LevelManager.killAllDaemons()
	comprueba(await hasta(func(): return LevelManager.levelInGameStatus == 1, 120) >= 0, "trueno: nivel completado")
	comprueba(GameManager.arcadeModeLevelsCounter == 10 and GameManager.arcadeModeThundersAvailable == 4,
			"décimo nivel: 4 truenos (%d)" % GameManager.arcadeModeThundersAvailable)
	comprueba(LevelManager.numberOfThundersText.text == "x3", "el contador aún no cambia")
	var f := await hasta(func(): return LevelManager.numberOfThundersText.text == "x4", 60)
	comprueba(f >= 35 and f <= 39, "x4 a los 0,75 s (%d fotogramas)" % f)
	var c := LevelManager.numberOfThundersText.get_theme_color("font_color")
	comprueba(c == Color.GREEN and LevelManager.numberOfThundersTextAnimator.active, "x4 en verde y latiendo (%s)" % c)
	comprueba(cuenta("levelUpClip") == 2, "dos subidas de nivel: la del nivel y la del trueno (%s)" % [AyudaPruebas.sonidos()])
	await AyudaPruebas.fotogramas(self, 95)
	comprueba(LevelManager.numberOfThundersTextAnimator.active, "sigue latiendo antes de 2 s")
	f = await hasta(func(): return not LevelManager.numberOfThundersTextAnimator.active, 20)
	comprueba(f >= 0 and f <= 8, "deja de latir a los 2 s (%d)" % f)
	comprueba(LevelManager.numberOfThundersText.get_theme_color("font_color") == color0
			and LevelManager.numberOfThundersText.scale == Vector2.ONE, "vuelve a su color y tamaño")
	await hasta(func(): return LevelManager.levelInGameStatus == 0 and LevelManager.levelDTO != null, 400)
	await AyudaPruebas.fotogramas(self, 150)


## Pasar del último nivel de la versión abre EndingArcadeMode; los demás, el siguiente nivel
func _finDelArcade() -> void:
	SceneManager.soloRegistrar = true
	for licencia in [GameManager.GameLicense.Pay, GameManager.GameLicense.Free]:
		GameManager.gameLicense = licencia
		GameManager.nivelMax = GameManager.calculateNivelMax()
		var nombre := "pago" if licencia == GameManager.GameLicense.Pay else "Lite"
		SceneManager.escenasPedidas.clear()
		LevelManager.nivel = GameManager.nivelMax - 1
		LevelManager.siguienteNivel()
		comprueba(SceneManager.escenasPedidas.is_empty() and LevelManager.nivel == GameManager.nivelMax,
				"%s: del penúltimo se pasa al último (%d)" % [nombre, LevelManager.nivel])
		LevelManager.siguienteNivel()
		comprueba(SceneManager.escenasPedidas == ["EndingArcadeMode"], "%s: del último, EndingArcadeMode (%s)" % [nombre, SceneManager.escenasPedidas])
		comprueba(LevelManager.nivel == GameManager.nivelMax, "%s: no se carga otro nivel" % nombre)
		comprueba(GameManager.currentGameState == GameManager.GameState.InCredits
				and GameManager.currentMenuItem == GameManager.MenuItem.ArcadeMode_Back and GameManager.loadSceneFromGame,
				"%s: InCredits, ArcadeMode_Back y loadSceneFromGame" % nombre)
		GameManager.currentGameState = GameManager.GameState.InGame
		GameManager.loadSceneFromGame = false
	comprueba(GameManager.nivelMax == GameManager.nivelMaxInFreeMode, "la Lite termina en nivelMaxInFreeMode")
	GameManager.gameLicense = GameManager.GameLicense.Pay
	GameManager.nivelMax = GameManager.calculateNivelMax()
	LevelManager.nivel = 1
	LevelManager.cargaYDibujaNivel()
	await AyudaPruebas.fotogramas(self, 10)


## A los 0 s: sin control, tono 1, fin de partida y, 2 s después, el telón y GameOver. Un demonio que cae
## después no cuenta
func _gameOver() -> void:
	SceneManager.escenasPedidas.clear()
	GameManager.playerControlID = GameInputManager.PlayerControlID.MainPlayer
	var niveles := GameManager.arcadeModeLevelsCounter
	ponTiempo(3)
	await hasta(func(): return lm.currentTimeInSeconds == 1, 120)
	comprueba(is_equal_approx(pitch(), 1.1), "en aviso antes del game over")
	AyudaPruebas.olvidaSonidos()
	await hasta(func(): return lm.currentTimeInSeconds == 0, 60)
	var fotogramaGameOver := Engine.get_process_frames()
	comprueba(LevelManager.timerText.text == "0:00", "0:00 (%s)" % LevelManager.timerText.text)
	comprueba(GameManager.gameOver, "gameOver activo")
	comprueba(GameManager.playerControlID == GameInputManager.PlayerControlID.NoControlForPlayer, "el jugador pierde el control")
	comprueba(is_equal_approx(pitch(), 1.0) and not LevelManager.timerTextAnimator.active, "música y temporizador normales")
	comprueba(cuenta("gameOverClip") == 1, "suena el fin de partida (%s)" % [AyudaPruebas.sonidos()])
	# Demonio tras el game over
	LevelManager.killAllDaemons()
	await hasta(func(): return LevelManager.demonsAlive == 0, 120)
	comprueba(LevelManager.levelInGameStatus == 0 and lm.currentTimeInSeconds == 0
			and GameManager.arcadeModeLevelsCounter == niveles and cuenta("levelUpClip") == 0,
			"el nivel no cuenta tras el game over")
	# 2 s y el telón (el demonio ha tardado un poco: se cuenta desde el game over)
	comprueba(await hasta(func(): return cuenta("closeCurtainClip") == 1, 200) >= 0, "se cierra el telón")
	var cierre := Engine.get_process_frames() - fotogramaGameOver
	comprueba(cierre >= 99 and cierre <= 103, "el telón empieza a cerrarse a los 2 s (%d fotogramas)" % cierre)
	comprueba(SceneManager.escenasPedidas.is_empty(), "GameOver espera al telón")
	comprueba(await hasta(func(): return not SceneManager.escenasPedidas.is_empty(), 100) >= 0, "se pide una escena")
	var total := Engine.get_process_frames() - fotogramaGameOver
	comprueba(SceneManager.escenasPedidas == ["GameOver"], "se pide GameOver (%s)" % [SceneManager.escenasPedidas])
	comprueba(total >= 128 and total <= 140, "GameOver tras 2 s y el telón (%d fotogramas)" % total)
	comprueba(GameManager.currentGameState == GameManager.GameState.InCredits
			and GameManager.currentMenuItem == GameManager.MenuItem.ArcadeMode_Back and GameManager.loadSceneFromGame,
			"InCredits, ArcadeMode_Back y loadSceneFromGame")
