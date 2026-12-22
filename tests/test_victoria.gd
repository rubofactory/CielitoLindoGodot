## Victoria (elementos-de-nivel 5.1; spec level-gameplay, requisitos Contador de enemigos, Nivel completado y Nivel de
## usuario completado): killAllDaemons en el nivel 1 (castellano e inglés), un nivel de usuario, un enemigo de dos y
## el nivel 200 con el resto resueltos. El progreso se guarda en la carpeta de datos de la prueba.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_victoria.gd
extends SceneTree

const NOMBRE := "victoria"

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
	comprueba(PersistenceManager.instance.carpetaDatos.begins_with("user://tests/" + NOMBRE), "progreso en la carpeta de la prueba")

	await _nivel1("es", "¡Nivel 1 completado!")
	await _nivel1("en", "Level 1 completed!")
	await _nivelDeUsuario()
	await _unoDeDos()
	await _ultimoNivel()

	await AyudaPruebas.cierra(self, main)
	print("test_victoria: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


func cuenta(campo: String) -> int:
	return AyudaPruebas.sonidos().count(_clip(campo))


func idioma(codigo: String) -> void:
	I18n.idiomaDelSistemaForzado = codigo
	I18n.LoadLanguage()


## Espera, como mucho n fotogramas, a que se cumpla la condición
func hasta(cond: Callable, n: int) -> bool:
	for i in n:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func rotulo() -> Label:
	return LevelManager.levelCompletedTextTextMesh


func sinControl() -> bool:
	return GameManager.playerControlID == GameInputManager.PlayerControlID.NoControlForPlayer


# --- Casos ---

## Nivel 1 del juego: al eliminar a los dos demonios suena el nivel completado, sale el rótulo en el idioma activo,
## nadie tiene el control, el nivel 1 queda resuelto y, tras el telón, se carga el nivel 2 y se guarda el progreso
func _nivel1(codigo: String, texto: String) -> void:
	idioma(codigo)
	LevelManager.levelStatusArray[0] = null
	LevelManager.nivel = 1
	LevelManager.cargaYDibujaNivel()
	await AyudaPruebas.fotogramas(self, 10)
	comprueba(not LevelManager.loadFromEditor and LevelManager.demonsAlive == 2, "%s: nivel 1 con dos demonios" % codigo)
	comprueba(not rotulo().visible and LevelManager.levelInGameStatus == 0, "%s: sin rótulo al empezar" % codigo)
	AyudaPruebas.olvidaSonidos()
	LevelManager.killAllDaemons()
	comprueba(await hasta(func(): return LevelManager.demonsAlive == 0, 120), "%s: se descuentan los dos (%d)" % [codigo, LevelManager.demonsAlive])
	comprueba(LevelManager.levelInGameStatus == 1, "%s: nivel completado" % codigo)
	comprueba(cuenta("levelCompletedClip") == 1, "%s: suena el nivel completado (%s)" % [codigo, AyudaPruebas.sonidos()])
	comprueba(rotulo().visible and rotulo().text == texto, "%s: rótulo '%s' (%s)" % [codigo, texto, rotulo().text])
	comprueba(sinControl(), "%s: nadie tiene el control" % codigo)
	var s: LevelStatus = LevelManager.levelStatusArray[0]
	comprueba(s != null and s.levelState == LevelManager.LevelResolution.Resolved, "%s: nivel 1 resuelto" % codigo)
	# Tras 2 s y el telón, el nivel 2
	comprueba(await hasta(func(): return LevelManager.nivel == 2 and LevelManager.levelDTO != null, 400), "%s: se carga el nivel 2" % codigo)
	var guardado := PersistenceManager.instance.CargarProgresoDeNiveles()
	comprueba(guardado.lastLevelLoaded == 2, "%s: progreso guardado con el nivel 2 (%d)" % [codigo, guardado.lastLevelLoaded])
	var g0: LevelStatus = guardado.levelStatusArray[0]
	comprueba(g0 != null and g0.levelState == LevelManager.LevelResolution.Resolved, "%s: nivel 1 resuelto en el fichero" % codigo)
	comprueba(not rotulo().visible, "%s: el rótulo se oculta en el nivel nuevo" % codigo)
	await AyudaPruebas.fotogramas(self, 150) # el telón termina de abrirse
	idioma("es")


## Nivel de usuario 3: los tres tipos de enemigo, «¡Nivel completado!», vuelta al editor y el progreso del modo
## historia sin cambios
func _nivelDeUsuario() -> void:
	# Un demonio, un santo y una gárgola quieta (con una plataforma encima): killAllDaemons golpea a los tres
	var celdas := {Vector2i(2, 8): "PL", Vector2i(6, 8): "D", Vector2i(9, 8): "S", Vector2i(11, 8): "G", Vector2i(11, 7): "P"}
	for col in range(1, 14):
		celdas[Vector2i(col, 9)] = "P"
	await AyudaPruebas.cargaNivel(self, carpeta, 3, celdas)
	await AyudaPruebas.fotogramas(self, 5)
	var ruta := PersistenceManager.instance.carpetaDatos.path_join("levelsStatusPC.json")
	var antes := FileAccess.get_file_as_string(ruta)
	var enMemoria := LevelManager.levelStatusArray.map(func(x): return null if x == null else x.a_diccionario())
	comprueba(LevelManager.loadFromEditor and LevelManager.demonsAlive == 3, "nivel de usuario con tres enemigos")
	AyudaPruebas.olvidaSonidos()
	LevelManager.killAllDaemons()
	comprueba(await hasta(func(): return LevelManager.levelInGameStatus == 1, 120), "nivel de usuario completado")
	comprueba(cuenta("levelCompletedClip") == 1, "suena el nivel completado")
	comprueba(rotulo().visible and rotulo().text == "¡Nivel completado!", "rótulo '¡Nivel completado!' (%s)" % rotulo().text)
	comprueba(sinControl(), "nadie tiene el control")
	comprueba(await hasta(func(): return GameManager.currentGameState == GameManager.GameState.InLevelEditor, 300), "vuelve al editor")
	comprueba(FileAccess.get_file_as_string(ruta) == antes, "el fichero de progreso no cambia")
	comprueba(LevelManager.levelStatusArray.map(func(x): return null if x == null else x.a_diccionario()) == enMemoria,
			"el progreso en memoria no cambia")
	await AyudaPruebas.fotogramas(self, 150)
	GameManager.currentGameState = GameManager.GameState.InGame


## Eliminar a uno de dos enemigos: se descuenta, pero el nivel sigue en curso
func _unoDeDos() -> void:
	var celdas := {Vector2i(2, 8): "PL", Vector2i(6, 8): "D", Vector2i(9, 8): "S"}
	for col in range(1, 14):
		celdas[Vector2i(col, 9)] = "P"
	await AyudaPruebas.cargaNivel(self, carpeta, 4, celdas)
	GameManager.playerControlID = GameInputManager.PlayerControlID.MainPlayer # el nivel anterior lo dejó sin control
	var control := GameManager.playerControlID
	var d := AyudaPruebas.instanciaEn("D", 6, 8) as NPCBehaviour
	AyudaPruebas.olvidaSonidos()
	d.GoToHeavenOrHell(1)
	comprueba(await hasta(func(): return LevelManager.demonsAlive == 1, 120), "se descuenta uno (%d)" % LevelManager.demonsAlive)
	await AyudaPruebas.fotogramas(self, 30)
	comprueba(LevelManager.levelInGameStatus == 0 and not rotulo().visible, "el nivel sigue en curso")
	comprueba(cuenta("levelCompletedClip") == 0, "sin sonido de nivel completado")
	comprueba(GameManager.playerControlID == control, "el control no cambia")
	comprueba(LevelManager.demonsText.text == I18n.Fields["Main.InGameCanvas.DemonsText.text.daemons"] + "1", "texto '%s'" % LevelManager.demonsText.text)


## Último nivel con el resto resueltos: tras completarlo se pide Ending10Free en la Lite (nivel 50, solo se apunta la
## escena) y Ending10 en la de pago (nivel 200), que se abre
func _ultimoNivel() -> void:
	for licencia in [GameManager.GameLicense.Free, GameManager.GameLicense.Pay]:
		GameManager.gameLicense = licencia
		GameManager.nivelMax = GameManager.calculateNivelMax()
		var pago: bool = licencia == GameManager.GameLicense.Pay
		var ultimo := GameManager.nivelMax
		var final: String = "Ending10" if pago else "Ending10Free"
		comprueba(ultimo == (200 if pago else GameManager.nivelMaxInFreeMode), "último nivel de la versión (%d)" % ultimo)
		for n in range(1, 201):
			var s := LevelStatus.new()
			s.levelState = LevelManager.LevelResolution.Resolved
			LevelManager.levelStatusArray[n - 1] = s if n < ultimo else null
		LevelManager.nivel = ultimo
		LevelManager.cargaYDibujaNivel()
		await AyudaPruebas.fotogramas(self, 10)
		SceneManager.escenasPedidas.clear()
		SceneManager.soloRegistrar = not pago
		LevelManager.killAllDaemons()
		comprueba(await hasta(func(): return LevelManager.levelInGameStatus == 1, 150), "nivel %d completado (%d enemigos)" % [ultimo, LevelManager.demonsAlive])
		comprueba(rotulo().text == "¡Nivel %d completado!" % ultimo, "rótulo del nivel %d (%s)" % [ultimo, rotulo().text])
		comprueba(await hasta(func(): return not SceneManager.escenasPedidas.is_empty(), 300), "se pide una escena")
		comprueba(SceneManager.escenasPedidas.size() > 0 and SceneManager.escenasPedidas[0] == final, "se pide %s (%s)" % [final, SceneManager.escenasPedidas])
		SceneManager.soloRegistrar = false
	if current_scene == null or current_scene.scene_file_path != "res://scenes/Ending10.tscn":
		await scene_changed
	comprueba(current_scene != null and current_scene.scene_file_path == "res://scenes/Ending10.tscn",
		"se abre Ending10 (%s)" % (current_scene.scene_file_path if current_scene else "null"))
	main = current_scene
