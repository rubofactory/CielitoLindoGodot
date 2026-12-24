## Editor de niveles (editor-de-niveles 4.2 y 5.2, design D1-D5, D8) con clics reales: InputEventMouseButton en la
## posición de pantalla de cada brocha, celda o botón, con el cursor visible. Usa su propia carpeta de datos y sus
## propias preferencias.
## Uso: godot --headless --path . --fixed-fps 50 --script res://tests/test_editor.gd
extends SceneTree

const NOMBRE := "editor"
const FPS := 50
var _fallos := 0
var main: Node2D
var carpeta: String
var B := LevelEditorManager.Brush


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await _entrada()
	await _brochas()
	await _colocar()
	await _plataformasContiguas()
	await _limites()
	await _cargaYGuarda()
	await _reserva()
	await _botones()
	await _guardarYBorrar()
	await _cambiarDeNivel()
	await _jugarYVolver()
	await _salir()
	await _avisosEnIngles()
	await _nivelDeUnity()
	print("test_editor: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


# --- Casos ---

## El editor abre el nivel de usuario de la versión Unity si el port aún no lo tiene: lo importa como al jugarlo,
## sin modificar el original, y guardar ya no lo pisa con la rejilla vacía
func _nivelDeUnity() -> void:
	var unity := "user://tests/%s_unity" % NOMBRE
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(unity))
	var lineas := PackedStringArray()
	for fila in 10:
		match fila:
			8: lineas.append("6,,PL,,,D,,,,,,,,") # personaje en la columna 1 y demonio en la 4
			9: lineas.append("6,P,P,P,P,P,P,P,P,P,P,P,P,P")
			_: lineas.append("6,,,,,,,,,,,,,")
	var texto := "\n".join(lineas) + "\n"
	var f := FileAccess.open(unity.path_join("U6.csv"), FileAccess.WRITE)
	f.store_string(texto)
	f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(carpeta.path_join("U6.csv")))
	PersistenceManager.instance.carpetaUnity = unity
	await _abreEditor(6)
	_igual(LevelEditorManager.levelElements.size(), 2, "nivel de Unity: el personaje y el demonio (el borde no cuenta)")
	_igual(LevelEditorManager.playerCounter, 1, "nivel de Unity: con su personaje")
	_igual(FileAccess.get_file_as_string(carpeta.path_join("U6.csv")), texto, "nivel de Unity: importado al port")
	_igual(FileAccess.get_file_as_string(unity.path_join("U6.csv")), texto, "nivel de Unity: el original no cambia")
	LevelEditorManager.SaveCurrentUserLevel()
	_comprueba(FileAccess.get_file_as_string(carpeta.path_join("U6.csv")).contains("PL"), "nivel de Unity: guardar conserva el nivel")
	await _cierra()
	PersistenceManager.instance.carpetaUnity = ""
	for n in DirAccess.get_files_at(ProjectSettings.globalize_path(unity)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(unity).path_join(n))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(unity))


## Al entrar: Nivel: U1 (o el número de CurrentUserLevel que leyó el título), brocha de plataforma y selector sobre ella
func _entrada() -> void:
	LevelEditorManager.selectedBrush = B.Door # de la visita anterior
	await _abreEditor(1)
	_igual(LevelEditorManager.userLevelText.text, I18n.Fields["Main.LevelEditor.UserLevelText.text.userLevel"] + "1", "entrada: texto del nivel")
	_igual(LevelEditorManager.userLevelText.text, "Nivel: U1", "entrada: Nivel: U1 en castellano")
	_igual(LevelEditorManager.selectedBrush, B.Platform, "entrada: brocha de plataforma")
	var sel: Node2D = main.get_node("LevelEditor/SelectorEditor")
	_comprueba(sel.global_position.distance_to(_brocha("PlatformBrush").global_position) < 0.1 * 16, "entrada: selector sobre la plataforma")
	_igual(LevelEditorManager.levelElements.size(), 0, "entrada: rejilla vacía sin fichero")
	await _cierra()

	await _abreEditor(7)
	_igual(LevelEditorManager.userLevelText.text, "Nivel: U7", "entrada: el nivel de CurrentUserLevel")
	await _cierra()


## Elegir cada brocha con un clic pone la brocha y mueve el selector encima
func _brochas() -> void:
	await _abreEditor(1)
	var sel: Node2D = main.get_node("LevelEditor/SelectorEditor")
	for b in main.get_node("LevelEditor/LevelEditorBrushes").get_children():
		await _clic(b.global_position)
		_igual(LevelEditorManager.selectedBrush, (b.get_node("LevelEditorBrush") as LevelEditorBrush).brush, b.name + ": brocha elegida")
		_igual(sel.global_position, b.global_position, b.name + ": selector encima")
	_igual(LevelEditorManager.levelElements.size(), 0, "elegir brochas no coloca nada")
	await _cierra()


## Cada brocha coloca su elemento en la celda pulsada: tile, o el dibujo en el centro; lo nuevo sustituye a lo que
## hubiera (también con un clic sobre el dibujo) y el borrador lo quita
func _colocar() -> void:
	await _abreEditor(1)
	var editor: TileMapLayer = main.get_node("Grid/Editor")
	# [brocha de la paleta, brocha, tile ("" = prefab), escena del prefab]
	var casos := [["PlatformBrush", B.Platform, "PlatformsRuleTileGrey", ""], ["LadderBrush", B.Ladder, "Ladders2", ""],
		["RockBrush", B.Rock, "", "RockBrush"], ["TerrainBrush", B.Terrain, "", "TerrainBrush"],
		["DemonBrush", B.Demon, "", "DemonBrush"], ["SaintBrush", B.Saint, "", "SaintBrush"],
		["GargoyleBrush", B.Gargoyle, "", "GargoyleBrush"], ["PlayerBrush", B.Player, "", "PlayerBrush"],
		["CoPlayerBrush", B.CoPlayer, "", "CoPlayerBrush"], ["DoorBrush", B.Door, "", "DoorBrush"]]
	var x := 0
	for c in casos:
		var celda := Vector2i(x, 22)
		var fondo := RuleTile.GetTile(editor, LevelManager._celda(celda))
		await _elige(c[0])
		await _clic(_centro(celda) + Vector2(5, -3)) # cualquier punto de la celda
		var e: EditorElement = LevelEditorManager.levelElements.get(celda)
		_comprueba(e != null and e.brush == c[1], "%s: colocado en la celda pulsada" % c[0])
		if e == null:
			continue
		if c[2] != "":
			_igual(e.type, EditorElement.EditorElementType.Tile, c[0] + ": tile")
			_igual(RuleTile.GetTile(editor, LevelManager._celda(celda)), c[2], c[0] + ": tile pintado")
		else:
			_igual(e.type, EditorElement.EditorElementType.Prefab, c[0] + ": instancia")
			var inst: Node2D = e.prefabInstance
			_igual(inst.scene_file_path, "res://scenes/prefabs/LevelEditor/%s.tscn" % c[3], c[0] + ": prefab")
			_igual(inst.global_position, _centro(celda), c[0] + ": en el centro de la celda")
			_comprueba(inst.is_visible_in_tree() and inst.can_process(), c[0] + ": activa")
			_igual(RuleTile.GetTile(editor, LevelManager._celda(celda)), fondo, c[0] + ": el fondo de la rejilla sigue")
			_igual(inst.get_node("BoxCollider2D").profundidad, 1.0, c[0] + ": detrás de la rejilla (z + 1)")
		x += 1
	_igual(LevelEditorManager.levelElements.size(), casos.size(), "un elemento por celda")

	# Sustituir: un clic sobre el dibujo de la roca (también dentro de su collider) lo cambia por una plataforma
	var roca: Node2D = LevelEditorManager.levelElements[Vector2i(2, 22)].prefabInstance
	await _elige("PlatformBrush")
	await _clic(_centro(Vector2i(2, 22)))
	_igual(LevelEditorManager.levelElements[Vector2i(2, 22)].brush, B.Platform, "sustituir: la roca pasa a plataforma")
	_igual(LevelEditorManager.selectedBrush, B.Platform, "sustituir: el clic no elige la brocha del dibujo")
	_comprueba(not roca.visible and not roca.can_process(), "sustituir: la roca se desactiva")
	# Una escalera sustituye a una plataforma (tile por tile)
	await _elige("LadderBrush")
	await _clic(_centro(Vector2i(0, 22)))
	_igual(RuleTile.GetTile(editor, LevelManager._celda(Vector2i(0, 22))), "Ladders2", "sustituir: tile por tile")
	# Borrar: tile e instancia; el jugador borrado descuenta
	await _elige("EraserBrush")
	for celda in [Vector2i(0, 22), Vector2i(7, 22), Vector2i(10, 17)]:
		await _clic(_centro(celda))
		_comprueba(not LevelEditorManager.levelElements.has(celda), "borrador: celda %s vacía" % celda)
	_igual(RuleTile.GetTile(editor, LevelManager._celda(Vector2i(0, 22))), "", "borrador: quita el tile")
	_igual(LevelEditorManager.playerCounter, 0, "borrador: descuenta el jugador")
	# Fuera de la rejilla no se coloca nada
	var antes := LevelEditorManager.levelElements.size()
	await _elige("RockBrush")
	await _clic(_centro(Vector2i(12, 22)))
	await _clic(_centro(Vector2i(3, 16)))
	_igual(LevelEditorManager.levelElements.size(), antes, "fuera de la rejilla no se coloca nada")
	await _cierra()


## Plataformas contiguas: el RuleTile las une igual que en la partida (mismo sprite que en la capa Platforms)
func _plataformasContiguas() -> void:
	await _abreEditor(1)
	var editor: TileMapLayer = main.get_node("Grid/Editor")
	var plataformas: TileMapLayer = main.get_node("Grid/Platforms")
	var celdas := [Vector2i(3, 20), Vector2i(4, 20), Vector2i(5, 20), Vector2i(4, 21), Vector2i(8, 18)]
	await _elige("PlatformBrush")
	for c in celdas:
		await _clic(_centro(c))
	# La misma forma en una zona vacía de la capa Platforms (lejos de los niveles), con el mismo tile
	var desplazamiento := Vector2i(200, 200)
	for c in celdas:
		RuleTile.SetTile(plataformas, LevelManager._celda(c + desplazamiento), "PlatformsRuleTileGrey")
	var distintos := {}
	for c in celdas:
		var ed := _sprite(editor, LevelManager._celda(c))
		distintos[ed] = true
		_igual(ed, _sprite(plataformas, LevelManager._celda(c + desplazamiento)), "contiguas: sprite de %s como en la partida" % c)
	_comprueba(distintos.size() >= 3, "contiguas: sprites distintos según los vecinos (%d)" % distintos.size())
	await _cierra()


## Límites: 1 jugador, 1 co-jugador y 2 puertas, con el aviso traducido 2 s; un aviso corta al anterior; al quitar
## uno queda hueco
func _limites() -> void:
	await _abreEditor(1)
	var aviso := LevelEditorManager.cantAddElementText
	for c in [["PlayerBrush", 1, "cantAddMorePlayers"], ["CoPlayerBrush", 1, "cantAddMoreCoPlayers"], ["DoorBrush", 2, "cantAddMoreDoors"]]:
		await _elige(c[0])
		var fila := 24 - ["PlayerBrush", "CoPlayerBrush", "DoorBrush"].find(c[0])
		for i in c[1]:
			await _clic(_centro(Vector2i(i, fila)))
		_comprueba(not aviso.visible, c[0] + ": sin aviso hasta el máximo")
		var n := LevelEditorManager.levelElements.size()
		await _clic(_centro(Vector2i(5, fila)))
		_igual(LevelEditorManager.levelElements.size(), n, c[0] + ": no se pasa del máximo")
		_comprueba(not LevelEditorManager.levelElements.has(Vector2i(5, fila)), c[0] + ": la celda sigue vacía")
		_comprueba(aviso.visible, c[0] + ": aviso visible")
		_igual(aviso.text, I18n.Fields["Main.LevelEditor.CantAddElementText." + c[2]], c[0] + ": aviso traducido")
		await _espera(1.9)
		_comprueba(aviso.visible, c[0] + ": aviso visible hasta los 2 s")
		await _espera(0.2)
		_comprueba(not aviso.visible, c[0] + ": aviso oculto a los 2 s")
		# Quitar uno deja hueco para otro
		await _elige("EraserBrush")
		await _clic(_centro(Vector2i(0, fila)))
		await _elige(c[0])
		await _clic(_centro(Vector2i(5, fila)))
		_comprueba(LevelEditorManager.levelElements.has(Vector2i(5, fila)), c[0] + ": al quitar uno se puede poner otro")
		_comprueba(not aviso.visible, c[0] + ": sin aviso al poner en el hueco")
	_igual([LevelEditorManager.playerCounter, LevelEditorManager.coPlayerCounter, LevelEditorManager.doorCounter], [1, 1, 2], "contadores")
	_igual(I18n.Fields["Main.LevelEditor.CantAddElementText.cantAddMoreDoors"].contains("Puertas"), true, "aviso de puertas en castellano")

	# Un aviso nuevo corta al anterior y vuelve a contar 2 s
	await _clic(_centro(Vector2i(8, 22))) # tercera puerta
	await _espera(1.0)
	await _elige("PlayerBrush")
	await _clic(_centro(Vector2i(8, 21))) # segundo jugador
	_igual(aviso.text, I18n.Fields["Main.LevelEditor.CantAddElementText.cantAddMorePlayers"], "corte: texto del aviso nuevo")
	await _espera(1.5)
	_comprueba(aviso.visible, "corte: el aviso cortado no oculta el nuevo")
	await _espera(0.6)
	_comprueba(not aviso.visible, "corte: el nuevo se oculta a sus 2 s")
	await _cierra()


## Cargar un U{n}.csv con todos los códigos coloca cada elemento y vuelve a generar el mismo CSV
func _cargaYGuarda() -> void:
	var lineas := PackedStringArray(["3,P,P,P,P,P,P,P,P,P,P,P,P,P"])
	for f in ["P,L,T,R,D,G,S,PL,CP,DR,", "P,P,P,,,,,,,,DR", ",,,,,,,,,,", ",L,,,,,,,,,", ",L,,,R,R,,,,,", ",,,,,,,,,,",
			",,,,T,T,T,,,,", "P,P,P,P,P,P,P,P,P,P,P"]:
		lineas.append("3,P," + f + ",P")
	lineas.append("3,P,P,P,P,P,P,P,P,P,P,P,P,P")
	var texto := "\n".join(lineas) + "\n"
	await _abreEditor(3, texto)
	_igual(LevelEditorManager.generateLevelCSVString(), texto, "carga: genera el mismo CSV")
	_igual(LevelEditorManager.levelElements.size(), 32, "carga: 32 elementos")
	var editor: TileMapLayer = main.get_node("Grid/Editor")
	_igual(RuleTile.GetTile(editor, LevelManager._celda(Vector2i(1, 24))), "Ladders2", "carga: escalera pintada")
	_igual(LevelEditorManager.levelElements[Vector2i(3, 24)].prefabInstance.global_position, _centro(Vector2i(3, 24)), "carga: roca en su celda")
	_igual([LevelEditorManager.playerCounter, LevelEditorManager.coPlayerCounter, LevelEditorManager.doorCounter], [1, 1, 2], "carga: contadores")
	_igual(LevelEditorManager.selectedBrush, B.Platform, "carga: conserva la brocha")
	_igual(LevelEditorManager.userLevelText.text, "Nivel: U3", "carga: texto del nivel")
	await _cierra()

	# Un código desconocido deja la celda vacía
	await _abreEditor(4, texto.replace("3,P,P,L,T", "4,P,X,L,T").replace("3,", "4,"))
	_comprueba(not LevelEditorManager.levelElements.has(Vector2i(0, 24)), "carga: código desconocido, celda vacía")
	_igual(LevelEditorManager.levelElements.size(), 32 - 1, "carga: el resto de celdas")
	await _cierra()


## La reserva reutiliza las instancias quitadas en lugar de crear otras
func _reserva() -> void:
	await _abreEditor(1)
	var le := main.get_node("LevelEditor")
	await _elige("RockBrush")
	await _clic(_centro(Vector2i(1, 19)))
	var roca: Node2D = LevelEditorManager.levelElements[Vector2i(1, 19)].prefabInstance
	var hijos := le.get_child_count()
	await _elige("EraserBrush")
	await _clic(_centro(Vector2i(1, 19)))
	await _elige("RockBrush")
	await _clic(_centro(Vector2i(6, 23)))
	_comprueba(LevelEditorManager.levelElements[Vector2i(6, 23)].prefabInstance == roca, "reserva: reutiliza la roca")
	_igual(roca.global_position, _centro(Vector2i(6, 23)), "reserva: la mueve a la celda nueva")
	_comprueba(roca.visible and roca.can_process(), "reserva: la reactiva")
	_igual(le.get_child_count(), hijos, "reserva: no crea instancias")
	# Cada brocha tiene su reserva: un demonio no reutiliza la roca
	await _elige("EraserBrush")
	await _clic(_centro(Vector2i(6, 23)))
	await _elige("DemonBrush")
	await _clic(_centro(Vector2i(6, 23)))
	_comprueba(LevelEditorManager.levelElements[Vector2i(6, 23)].prefabInstance != roca, "reserva: por brocha")
	await _cierra()


## Cada botón activo: más pequeño y naranja mientras se pulsa, su aspecto al soltar (aunque se suelte fuera), el
## sonido de menú en cada pulsación y su espera entre acciones; borrar y salir no reciben clics (inactivos en PC)
func _botones() -> void:
	await _abreEditor(5)
	var le := main.get_node("LevelEditor")
	for c in [["editorSaveButton", 1.5], ["editorPREVUserLevel", 0.125], ["editorNEXTUserLevel", 0.125], ["editorPlayButton", 2.0]]:
		var b: Sprite2D = le.get_node(c[0])
		var escala := b.scale
		var color := b.self_modulate
		var sonidos := _sonidosMenu()
		await _pulsa(b.global_position, true)
		_comprueba(b.scale.is_equal_approx(escala * 0.95), c[0] + ": encoge al 95 %")
		_igual(b.self_modulate, Color(1, 0.6, 0, 1), c[0] + ": naranja al pulsar")
		_igual(_sonidosMenu(), sonidos + 1, c[0] + ": sonido de menú")
		await _pulsa(b.global_position + Vector2(400, 0), false) # se suelta fuera
		_igual(b.scale, escala, c[0] + ": recupera la escala al soltar")
		_igual(b.self_modulate, color, c[0] + ": recupera el color al soltar")
		if c[0] == "editorPlayButton":
			break # entra en la partida: la espera de jugar se prueba en _jugarYVolver
		# La espera: otra pulsación antes de tiempo suena pero no actúa; pasada la espera, actúa
		var eb: EditorButton = b.get_node("EditorButton")
		var hecha := eb.initialtime
		await _espera(c[1] * 0.5)
		await _clic(b.global_position)
		_igual(eb.initialtime, hecha, c[0] + ": antes de la espera no actúa")
		_igual(_sonidosMenu(), sonidos + 2, c[0] + ": antes de la espera suena")
		await _espera(c[1] * 0.6)
		await _clic(b.global_position)
		_comprueba(eb.initialtime > hecha, c[0] + ": pasada la espera actúa")
	await _cierra()

	# Borrar y salir: inactivos, un clic donde están no hace nada
	await _abreEditor(5)
	le = main.get_node("LevelEditor")
	await _elige("RockBrush")
	await _clic(_centro(Vector2i(2, 20)))
	var sonidos := _sonidosMenu()
	for nombre in ["editorDeleteButton", "editorExitButton"]:
		var b: Sprite2D = le.get_node(nombre)
		_comprueba(not b.visible and not b.can_process(), nombre + ": inactivo")
		await _clic(b.global_position)
	_igual(_sonidosMenu(), sonidos, "borrar y salir no suenan")
	_igual(LevelEditorManager.levelElements.size(), 1, "borrar inactivo no vacía la rejilla")
	_igual(GameManager.currentGameState, GameManager.GameState.InLevelEditor, "salir inactivo no sale")
	for nombre in ["PlayText", "SaveText", "DeleteText"]:
		_comprueba(not le.get_node(nombre).visible, nombre + ": rótulo inactivo")
	await _cierra()


## Guardar escribe U{n}.csv y muestra ¡Nivel guardado! 1 s; borrar (la acción del botón) vacía la rejilla sin
## tocar el fichero, y al volver a abrir el nivel sigue lo guardado
func _guardarYBorrar() -> void:
	await _abreEditor(2)
	var fichero := carpeta.path_join("U2.csv")
	_comprueba(not FileAccess.file_exists(fichero), "guardar: sin fichero al empezar")
	await _elige("DemonBrush")
	await _clic(_centro(Vector2i(4, 19)))
	await _clic(main.get_node("LevelEditor/editorSaveButton").global_position)
	_comprueba(FileAccess.file_exists(fichero), "guardar: escribe U2.csv")
	_igual(LevelEditorManager.LeeLineas(fichero), LevelEditorManager.generateLevelCSVString().split("\n", false), "guardar: el nivel de la rejilla")
	var texto: Label = main.get_node("LevelEditor/LevelSavedText/TextMesh/Label")
	_comprueba(texto.visible, "guardar: aviso visible")
	_igual(texto.text, "¡Nivel guardado!", "guardar: aviso en castellano")
	await _espera(0.9)
	_comprueba(texto.visible, "guardar: aviso visible casi 1 s")
	await _espera(0.15)
	_comprueba(not texto.visible, "guardar: aviso oculto a 1 s")

	var guardado := FileAccess.get_file_as_string(fichero)
	var borrar: EditorButton = main.get_node("LevelEditor/editorDeleteButton/EditorButton")
	borrar.OnMouseDown()
	borrar.OnMouseUp()
	_igual(LevelEditorManager.levelElements.size(), 0, "borrar: vacía la rejilla")
	_igual(FileAccess.get_file_as_string(fichero), guardado, "borrar: no toca el fichero")
	await _cierra()
	await _abreEditor(2)
	_igual(LevelEditorManager.levelElements.get(Vector2i(4, 19), EditorElement.new(0, B.Eraser, null)).brush, B.Demon, "borrar sin guardar: el demonio sigue")
	await _cierra()


## Anterior y siguiente: de 1 a 200, sin guardar el nivel que se deja, con la brocha y recordando el número
func _cambiarDeNivel() -> void:
	await _abreEditor(1)
	var le := main.get_node("LevelEditor")
	var siguiente: Vector2 = le.get_node("editorNEXTUserLevel").global_position
	var anterior: Vector2 = le.get_node("editorPREVUserLevel").global_position
	await _clic(anterior)
	_igual(GameManager.currentUserLevel, 1, "anterior: no baja de 1")
	_igual(LevelEditorManager.userLevelText.text, "Nivel: U1", "anterior: sigue U1")
	await _elige("GargoyleBrush")
	await _clic(_centro(Vector2i(1, 23)))
	await _espera(0.2)
	await _clic(siguiente)
	_igual(GameManager.currentUserLevel, 2, "siguiente: nivel 2")
	_igual(LevelEditorManager.userLevelText.text, "Nivel: U2", "siguiente: Nivel: U2")
	_comprueba(not FileAccess.file_exists(carpeta.path_join("U1.csv")), "siguiente: no guarda el nivel que deja")
	_igual(LevelEditorManager.selectedBrush, B.Gargoyle, "siguiente: mantiene la brocha")
	# El PlayerPrefs del port escribe en cada Set* (base-proyecto D5): no hay "solo en memoria" que comprobar
	_igual(PlayerPrefs.GetInt("CurrentUserLevel"), 2, "siguiente: recuerda el número")
	# El nivel 2 tiene fichero (de _guardarYBorrar): se muestra su contenido
	_igual(LevelEditorManager.levelElements.get(Vector2i(4, 19), EditorElement.new(0, B.Eraser, null)).brush, B.Demon, "siguiente: muestra el fichero del nivel 2")
	await _espera(0.2)
	await _clic(anterior)
	_igual(LevelEditorManager.levelElements.size(), 0, "anterior: el nivel 1 sin fichero está vacío")
	await _cierra()
	_igual(PlayerPrefs.GetInt("CurrentUserLevel"), 1, "al salir de la escena: último número")
	_comprueba(FileAccess.get_file_as_string("user://tests/%s/PlayerPrefs.cfg" % NOMBRE).contains("CurrentUserLevel=1"), "al salir de la escena: guardado en disco")

	await _abreEditor(200)
	await _clic(main.get_node("LevelEditor/editorNEXTUserLevel").global_position)
	_igual(GameManager.currentUserLevel, 200, "siguiente: no pasa de 200")
	await _cierra()


## Jugar guarda, muestra ¡A jugar! 0,75 s y entra en la partida con Nivel: U<n>; completar el nivel vuelve al
## editor con el mismo nivel y sin tocar el progreso del modo historia
func _jugarYVolver() -> void:
	await _abreEditor(6)
	var progreso := FileAccess.get_file_as_string(carpeta.path_join(PersistenceManager.ArchivoJson))
	await _elige("PlayerBrush")
	await _clic(_centro(Vector2i(0, 17)))
	await _elige("DoorBrush")
	await _clic(_centro(Vector2i(10, 17)))
	await _elige("DemonBrush")
	await _clic(_centro(Vector2i(5, 17)))
	var jugar: Vector2 = main.get_node("LevelEditor/editorPlayButton").global_position
	await _clic(jugar)
	_comprueba(FileAccess.file_exists(carpeta.path_join("U6.csv")), "jugar: guarda el nivel")
	var texto: Label = main.get_node("LevelEditor/PlayLevelText/TextMesh/Label")
	_comprueba(texto.visible, "jugar: aviso visible")
	_igual(texto.text, I18n.Fields["Main.LevelEditor.PlayLevelText.text"], "jugar: aviso traducido")
	await _clic(jugar) # segunda pulsación dentro de los 2 s: no vuelve a entrar
	await _espera(0.6) # con los fotogramas de los dos clics, unos 0,68 s
	_comprueba(texto.visible, "jugar: aviso visible casi 0,75 s")
	_igual(GameManager.currentGameState, GameManager.GameState.InLevelEditor, "jugar: aún en el editor")
	await _espera(0.1)
	_comprueba(not texto.visible, "jugar: aviso oculto a 0,75 s")
	# Hacia los 1,5 s, otra pulsación aún dentro de la espera de 2 s: no vuelve a guardar ni a mostrar el aviso
	var eb: EditorButton = main.get_node("LevelEditor/editorPlayButton/EditorButton")
	var hecha := eb.initialtime
	await _espera(0.6)
	await _clic(jugar)
	_igual(eb.initialtime, hecha, "jugar: a 1,5 s aún no actúa")
	_comprueba(not texto.visible, "jugar: a 1,5 s no vuelve el aviso")
	var n := 0
	while GameManager.currentGameState != GameManager.GameState.InGame and n < 15 * FPS:
		await process_frame
		n += 1
	_igual(GameManager.currentGameState, GameManager.GameState.InGame, "jugar: entra en la partida")
	await _espera(1.0)
	_igual(LevelManager.levelText.text, "Nivel: U6", "jugar: Nivel: U6")
	_igual(LevelManager.loadFromEditor, true, "jugar: nivel de usuario")
	_igual(LevelManager.demonsAlive, 1, "jugar: el nivel guardado")

	# Completar el nivel (el último demonio cae) vuelve al editor
	LevelManager.restaUnDemonYEvaluaEstado()
	n = 0
	while GameManager.currentGameState != GameManager.GameState.InLevelEditor and n < 15 * FPS:
		await process_frame
		n += 1
	_igual(GameManager.currentGameState, GameManager.GameState.InLevelEditor, "completar: vuelve al editor")
	_igual(GameManager.currentUserLevel, 6, "completar: el mismo nivel de usuario")
	_igual(LevelEditorManager.userLevelText.text, "Nivel: U6", "completar: Nivel: U6 en el editor")
	_igual(LevelEditorManager.levelElements.size(), 3, "completar: la rejilla sigue")
	_framesAbierto = Engine.get_process_frames() # el telón vuelve a abrirse
	_igual(FileAccess.get_file_as_string(carpeta.path_join(PersistenceManager.ArchivoJson)), progreso, "completar: no toca el progreso")
	await _cierra()


## Salir con Q y con Escape (y la acción del botón de salir) lleva al título con la opción del editor
func _salir() -> void:
	for como in ["Q", "Escape", "boton"]:
		await _abreEditor(1)
		await _espera(1.6) # las esperas de LevelManager y EscapeGotoTitle cuentan desde el arranque
		GameManager.currentMenuItem = GameManager.MenuItem.StartAtLevel
		if como == "boton":
			main.get_node("LevelEditor/editorExitButton/EditorButton").OnMouseDown()
		else:
			Input.action_press(como)
			await process_frame
			Input.action_release(como)
		_igual(GameManager.currentGameState, GameManager.GameState.InTitle, como + ": pasa al título")
		_igual(GameManager.currentMenuItem, GameManager.MenuItem.LevelEditor, como + ": opción del editor")
		await scene_changed
		_comprueba(current_scene != null and current_scene.scene_file_path == "res://scenes/Title.tscn", como + ": se llega al título")
		main = current_scene
		_framesAbierto = Engine.get_process_frames()
		await process_frame
		_igual(GameManager.currentMenuItem, GameManager.MenuItem.LevelEditor, como + ": el título resalta el editor")
		await _cierra()


## Los avisos y rótulos del editor en inglés
func _avisosEnIngles() -> void:
	await _abreEditor(1, "", "en")
	_igual(LevelEditorManager.userLevelText.text, I18n.Fields["Main.LevelEditor.UserLevelText.text.userLevel"] + "1", "inglés: nivel")
	_comprueba(not LevelEditorManager.userLevelText.text.begins_with("Nivel"), "inglés: no en castellano (%s)" % LevelEditorManager.userLevelText.text)
	await _elige("DoorBrush")
	for x in 3:
		await _clic(_centro(Vector2i(x, 20)))
	_igual(LevelEditorManager.cantAddElementText.text, I18n.Fields["Main.LevelEditor.CantAddElementText.cantAddMoreDoors"], "inglés: aviso de límite")
	_comprueba(not LevelEditorManager.cantAddElementText.text.contains("Puertas"), "inglés: aviso no en castellano")
	await _clic(main.get_node("LevelEditor/editorSaveButton").global_position)
	var guardado: Label = main.get_node("LevelEditor/LevelSavedText/TextMesh/Label")
	_igual(guardado.text, I18n.Fields["Main.LevelEditor.LevelSavedText.text"], "inglés: nivel guardado")
	_comprueba(guardado.text != "¡Nivel guardado!", "inglés: nivel guardado no en castellano")
	await _espera(1.2)
	await _cierra()


# --- Ayudas ---

## Abre Main en el editor con el nivel de usuario n y, si se da, su U{n}.csv en la carpeta de la prueba
func _abreEditor(n: int, csv := "", idioma := "es") -> void:
	if not _carpetaPreparada:
		carpeta = AyudaPruebas.carpetaDeDatos(NOMBRE) # la vacía: solo la primera vez, los casos encadenan ficheros
		_carpetaPreparada = true
	AyudaPruebas.preferenciasDePrueba(NOMBRE)
	PlayerPrefs.DeleteKey("Language")
	I18n.idiomaDelSistemaForzado = idioma
	I18n.LoadLanguage()
	if csv != "":
		var f := FileAccess.open(carpeta.path_join("U%d.csv" % n), FileAccess.WRITE)
		f.store_string(csv)
		f.close()
	GameManager.currentUserLevel = n
	GameManager.currentGameState = GameManager.GameState.InLevelEditor
	await process_frame
	AyudaPruebas.espiaFuentes(["UISource"])
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_framesAbierto = Engine.get_process_frames()
	await process_frame
	await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


var _carpetaPreparada := false


func _sonidosMenu() -> int:
	return AyudaPruebas.sonidos().count(AudioManager.instance.menuClip.resource_path.get_file().get_basename())


## Fotograma en que se abrió Main o empezó a abrirse el telón: se cierra cuando ya está abierto (0,5 s de espera y
## 25 unidades a 40 u/s), para que su corrutina no siga sin escena
var _framesAbierto := 0


func _cierra() -> void:
	while Engine.get_process_frames() - _framesAbierto < 1.3 * FPS:
		await process_frame
	await AyudaPruebas.cierra(self, main)
	await process_frame


func _brocha(nombre: String) -> Node2D:
	return main.get_node("LevelEditor/LevelEditorBrushes/" + nombre)


func _elige(nombre: String) -> void:
	await _clic(_brocha(nombre).global_position)


## Centro (global) de una celda de Unity de la rejilla del editor
func _centro(celda: Vector2i) -> Vector2:
	var esquina := LevelManager.CellToWorld(main.get_node("Grid/Editor"), celda)
	return esquina + Vector2(16, -16)


## Sprite de una celda: textura del atlas y región
func _sprite(capa: TileMapLayer, celda: Vector2i) -> String:
	var src := capa.get_cell_source_id(celda)
	if src < 0:
		return ""
	var atlas := capa.tile_set.get_source(src) as TileSetAtlasSource
	return "%s %s" % [atlas.texture.resource_path, atlas.get_tile_texture_region(capa.get_cell_atlas_coords(celda))]


## Pulsa y suelta el botón izquierdo en un punto del mundo
func _clic(mundo: Vector2) -> void:
	await _pulsa(mundo, true)
	await _pulsa(mundo, false)


## Pulsa o suelta el botón izquierdo en un punto del mundo
func _pulsa(mundo: Vector2, pulsado: bool) -> void:
	var pantalla := root.get_final_transform() * (root.get_canvas_transform() * mundo)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pulsado
	e.position = pantalla
	e.global_position = pantalla
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame


func _espera(segundos: float) -> void:
	for i in roundi(segundos * FPS):
		await process_frame


func _igual(a, b, que: String) -> void:
	if a != b:
		_fallos += 1
		printerr("FALLO %s: %s, se esperaba %s" % [que, a, b])


func _comprueba(cond: bool, que: String) -> void:
	if not cond:
		_fallos += 1
		printerr("FALLO " + que)
