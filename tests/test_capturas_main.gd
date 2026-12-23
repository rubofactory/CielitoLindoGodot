## Capturas de Main para compararlas a ojo con la versión Unity (main-escena-y-niveles 8.2).
## Necesita ventana real (NO usar --headless):
##   godot --path . --script res://tests/test_capturas_main.gd
## Guarda en user://capturas_main/: los niveles 1, 2, 100 y 200, el selector en el nivel 1 y en el 50 (con los
## niveles 1, 2 y 5 resueltos, para ver el fondo verde) y el panel de teclas en partida y en el selector.
## Y, de elementos-de-nivel, la explosión del terreno, el salpicón de lava, un santo subiendo con la luz celestial y
## una gárgola semitransparente, en niveles de usuario hechos a medida; mide además el tiempo por fotograma en el
## nivel 200.
## Y, de modo-arcade-y-finales, el GodGoku en mitad del cruce con la luz global a 1, 1,5 y 0,5 (D3): comprueba
## que un CanvasModulate por encima de 1 aclara el mundo y por debajo lo oscurece, y que no toca a GodGoku.
## Y, de editor-de-niveles (6.1), el editor vacío, con un elemento de cada brocha y plataformas contiguas (el
## U1.csv de NIVEL_EDITOR, el mismo que se copia al original para comparar), con el aviso de límite y con
## ¡Nivel guardado!.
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

	await _tiempoNivel200()
	await _elementos()
	await _godGoku()
	await _editor()

	await AyudaPruebas.cierra(self, main)
	if fallos == 0:
		print("test_capturas_main: OK")
	quit(1 if fallos > 0 else 0)


## Nivel de usuario 1 de las capturas del editor: una fila con cada código, plataformas y escaleras contiguas y el
## suelo entero
const NIVEL_EDITOR := """1,P,P,P,P,P,P,P,P,P,P,P,P,P
1,P,P,L,T,R,D,G,S,PL,CP,DR,,P
1,P,,,,,,,,,,,,P
1,P,P,P,P,,L,,,,,,,P
1,P,,,P,,L,,,,,,,P
1,P,,,,,,,,,,,,P
1,P,,,,,,,,,,,,P
1,P,,,,,,,,,,,,P
1,P,P,P,P,P,P,P,P,P,P,P,P,P
1,P,P,P,P,P,P,P,P,P,P,P,P,P
"""


## Editor de niveles: vacío (nivel de usuario 2, sin fichero), con NIVEL_EDITOR, con el aviso de límite (un segundo
## jugador) y con ¡Nivel guardado! (la acción del botón de guardar)
func _editor() -> void:
	var carpeta := AyudaPruebas.carpetaDeDatos("capturas_main")
	GameManager.currentUserLevel = 2
	await abre_main(1, GameManager.GameState.InLevelEditor)
	await _hasta(func(): return false, 100) # 2 s: el telón ya está abierto (0,5 s + 25 u a 40 u/s)
	await captura("editor_vacio")

	var f := FileAccess.open(carpeta.path_join("U1.csv"), FileAccess.WRITE)
	f.store_string(NIVEL_EDITOR)
	f.close()
	GameManager.currentUserLevel = 1
	await abre_main(1, GameManager.GameState.InLevelEditor)
	await _hasta(func(): return false, 100) # 2 s: el telón ya está abierto (0,5 s + 25 u a 40 u/s)
	await captura("editor_elementos")
	LevelEditorManager.selectedBrush = LevelEditorManager.Brush.Player
	LevelEditorManager.PlaceLevelElementOnGrid(Vector2i(5, 20))
	await captura("editor_aviso_limite")
	await _hasta(func(): return not LevelEditorManager.cantAddElementText.visible, 200)
	(main.get_node("LevelEditor/editorSaveButton/EditorButton") as EditorButton).ShowTextAndSave()
	await captura("editor_nivel_guardado")
	await _hasta(func(): return not main.get_node("LevelEditor/LevelSavedText/TextMesh/Label").visible, 100)


## Tiempo medio por fotograma en el nivel 200, con todos sus elementos, medido con el reloj (el monitor TIME_PROCESS
## no se refresca en cada fotograma). Con ventana incluye el dibujado y la espera de la sincronía vertical
func _tiempoNivel200() -> void:
	await abre_main(200, GameManager.GameState.InGame)
	var n := 100
	await process_frame
	var t0 := Time.get_ticks_usec()
	for i in n:
		await process_frame
	print("nivel 200: %.2f ms por fotograma (media de %d, con dibujado)" % [(Time.get_ticks_usec() - t0) / float(n) / 1000.0, n])


## Nivel de usuario con suelo en la fila 9 y las celdas dadas
func _nivel(celdas: Dictionary) -> void:
	var todas := celdas.duplicate()
	for col in range(1, 14):
		if not todas.has(Vector2i(col, 9)):
			todas[Vector2i(col, 9)] = "P"
	await AyudaPruebas.cargaNivel(self, "user://tests/capturas_main", 9, todas)
	await AyudaPruebas.fotogramas(self, 20)


func _golpeDerecha() -> void:
	Input.action_press("RightArrow")
	await process_frame
	Input.action_release("RightArrow")


func _hasta(cond: Callable, n: int) -> void:
	for i in n:
		if cond.call():
			return
		await process_frame


func _elementos() -> void:
	await abre_main(1, GameManager.GameState.InGame)
	# Explosión del terreno, a los 0,4 s del golpe (las partículas crecen con la vida: al nacer miden 0)
	await _nivel({Vector2i(4, 8): "PL", Vector2i(5, 8): "T", Vector2i(10, 8): "D"})
	await _golpeDerecha()
	await AyudaPruebas.fotogramas(self, 20)
	await captura("terreno_explosion")
	# La explosión no es del nivel (como en el original): sigue hasta que muere su última partícula
	await _hasta(func(): return not main.get_children().any(func(n): return n is ParticulasUnity), 200)
	# Salpicón de lava, 0,5 s después de que el demonio baje de y = 2,5
	await _nivel({Vector2i(4, 8): "PL", Vector2i(5, 8): "D", Vector2i(10, 8): "D"})
	await _golpeDerecha()
	await _hasta(func(): return main.get_children().any(func(n): return n is ParticulasUnity and n.name.begins_with("SalpiconLava")), 200)
	await AyudaPruebas.fotogramas(self, 25)
	await captura("salpicon_lava")
	# Santo subiendo con la luz celestial, 0,2 s después de que aparezca la luz
	await _nivel({Vector2i(4, 8): "PL", Vector2i(5, 8): "S", Vector2i(10, 8): "D"})
	await _golpeDerecha()
	await _hasta(func(): return main.get_children().any(func(n): return n is PointLight2D and n.name.begins_with("LuzAscensoCono")), 200)
	await AyudaPruebas.fotogramas(self, 10)
	await captura("santo_luz_celestial")
	# Gárgola semitransparente, esperando para subir tras romper el terreno de encima (y otra opaca al lado)
	await _nivel({Vector2i(5, 8): "G", Vector2i(5, 7): "T", Vector2i(7, 8): "G", Vector2i(7, 7): "P", Vector2i(12, 8): "PL"})
	AyudaPruebas.instanciaEn("T", 5, 7).call("Dissolve")
	await AyudaPruebas.fotogramas(self, 15)
	await captura("gargola_semitransparente")


## Brillo medio (media de r, g y b) de un rectángulo de la imagen
func _brillo(img: Image, r: Rect2i) -> float:
	var suma := 0.0
	for y in range(r.position.y, r.end.y, 4):
		for x in range(r.position.x, r.end.x, 4):
			var c := img.get_pixel(x, y)
			suma += c.r + c.g + c.b
	return suma / (3.0 * ceili(r.size.x / 4.0) * ceili(r.size.y / 4.0))


func _imagen() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## GodGoku en mitad del cruce (sin parpadeo, para fijar la luz), con la luz global a 1, 1,5 y 0,5
func _godGoku() -> void:
	await abre_main(1, GameManager.GameState.InGame)
	var lm := LevelManager.instance
	var camX := LevelManager._aUnity(lm.MainCamera.global_position).x
	lm.moveGodGoku(16.0, false)
	await _hasta(func(): return LevelManager._aUnity(lm.godGoku.global_position).x <= camX + 4, 200)
	var brillos := {}
	var godGokuBrillo := {}
	var tam := root.get_texture().get_size()
	for v in [1.0, 1.5, 0.5]:
		lm.globalLight.color = Color(v, v, v)
		var img: Image = await _imagen()
		var pos := lm.godGoku.get_global_transform_with_canvas().origin
		var gg := Rect2i(Vector2i(pos) + Vector2i(-6, -6), Vector2i(12, 12)).intersection(Rect2i(Vector2i.ZERO, tam))
		brillos[v] = _brillo(img, Rect2i(0, int(tam.y * 0.2), int(tam.x * 0.25), int(tam.y * 0.6)))
		godGokuBrillo[v] = _brillo(img, gg)
		var ruta := CARPETA.path_join("godgoku_luz_%s.png" % str(v).replace(".", "_"))
		if img.save_png(ruta) != OK:
			fallos += 1
			printerr("FALLO: no se pudo guardar ", ruta)
		else:
			print("captura: ", ProjectSettings.globalize_path(ruta))
	print("brillo del mundo con la luz a 1 / 1,5 / 0,5: %.3f / %.3f / %.3f; GodGoku: %.3f / %.3f / %.3f" % [
			brillos[1.0], brillos[1.5], brillos[0.5], godGokuBrillo[1.0], godGokuBrillo[1.5], godGokuBrillo[0.5]])
	if not (brillos[1.5] > brillos[1.0] * 1.2 and brillos[0.5] < brillos[1.0] * 0.8):
		fallos += 1
		printerr("FALLO: el CanvasModulate no aclara por encima de 1 o no oscurece por debajo")
	if absf(godGokuBrillo[1.5] - godGokuBrillo[1.0]) > 0.05 or absf(godGokuBrillo[0.5] - godGokuBrillo[1.0]) > 0.05:
		fallos += 1
		printerr("FALLO: la luz global cambia a GodGoku (tiene material Unlit)")
	lm.globalLight.color = Color.WHITE
	await AyudaPruebas.fotogramas(self, 120)
