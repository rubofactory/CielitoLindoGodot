## Formato de los niveles (spec level-format, design formato-niveles).
## Uso: godot --headless --path . --script res://tests/test_formato_niveles.gd
## Los valores esperados salen del CSV y del C# del original leídos a mano, no del código portado.
extends SceneTree

const CARPETA := "user://tests/formato_niveles"
const CARPETA_UNITY := "user://tests/formato_niveles/unity"
const LIMITE := "res://tests/datos/niveles_limite.csv"

var _fallos := 0
var pm: PersistenceManager


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	pm = PersistenceManager.instance
	_limpiar()
	pm.ConfigurarCarpetas(CARPETA, CARPETA_UNITY)

	_probar_niveles_del_juego()
	_probar_recuento_de_todos()
	_probar_casos_limite()
	_limpiar()
	_probar_importacion()
	_limpiar()
	_probar_escritura()
	_probar_niveles_reales_de_unity()

	_limpiar()

	print("test_formato_niveles: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


# --- NivelesPC.csv ---

func _probar_niveles_del_juego() -> void:
	LevelManager.lineasNivelesPC = PackedStringArray()

	# Nivel 1: 10 filas y la línea separadora detrás (fila 10, sin elementos)
	var d := _cargar(1)
	_igual(d.number, 1, "nivel 1: número")
	_igual(d.backgroundList.size(), 154, "nivel 1: 14 celdas de fondo en 11 filas")
	_igual(_celdas(d.backgroundList.slice(0, 2)), ["0,1", "0,2"], "nivel 1: fondo empieza en la columna 1")
	_igual(_celdas(d.backgroundList.slice(152)), ["10,13", "10,14"], "nivel 1: la separadora es la fila 10")
	_igual(d.platformsList.size(), 111, "nivel 1: plataformas")
	_igual(_celdas(d.candlesList), ["4,5", "4,9"], "nivel 1: velas")
	_igual(_celda(d.player), "5,4", "nivel 1: jugador")
	_igual(d.coPlayer, null, "nivel 1: sin segundo jugador")
	_igual(_celdas(d.demonsList), ["5,6", "5,11"], "nivel 1: demonios")
	_igual(_celdas(d.rocksList), ["5,8"], "nivel 1: roca")
	_igual(_celdas(d.mark1List), ["5,10"], "nivel 1: marca")
	_igual(_celdas(d.pileOfBonesSmallList), ["6,9"], "nivel 1: huesos pequeños")
	_igual(LevelManager.demonsAlive, 2, "nivel 1: enemigos (las velas no cuentan)")
	_igual(d.laddersList.size() + d.terrainsList.size() + d.doorsList.size() + d.saintsList.size() + d.gargoylesList.size(), 0, "nivel 1: sin escaleras, terreno, puertas, santos ni gárgolas")
	_comprobar(LevelManager.lineasNivelesPC.size() > 0, "nivel 1: líneas en caché")

	# Nivel 2: escaleras y decoraciones
	d = _cargar(2)
	_igual(d.number, 2, "nivel 2: número")
	_igual(d.backgroundList.size(), 154, "nivel 2: fondo")
	_igual(_celdas(d.backgroundList.slice(0, 1)), ["0,1"], "nivel 2: sus filas empiezan en 0")
	_igual(d.platformsList.size(), 99, "nivel 2: plataformas")
	_igual(_celdas(d.laddersList), ["4,4", "5,4", "6,4", "7,4"], "nivel 2: escaleras")
	_igual(_celdas(d.rocksList), ["4,8", "5,8"], "nivel 2: rocas")
	_igual(_celdas(d.demonsList), ["5,10"], "nivel 2: demonio")
	_igual(_celdas(d.spiderWebLeftList), ["2,4"], "nivel 2: telaraña izquierda")
	_igual(_celdas(d.candlesList), ["2,7"], "nivel 2: vela")
	_igual(_celdas(d.pileOfBonesSmallList), ["7,9"], "nivel 2: huesos")
	_igual(_celda(d.player), "7,7", "nivel 2: jugador")
	_igual(LevelManager.demonsAlive, 1, "nivel 2: enemigos")

	# Nivel 200: el último, sin separadora; la línea vacía del final cuenta como fila 10 sin celdas
	d = _cargar(200)
	_igual(d.number, 200, "nivel 200: número")
	_igual(d.backgroundList.size(), 140, "nivel 200: fondo de 10 filas")
	_igual(_celda(d.coPlayer), "1,7", "nivel 200: segundo jugador")
	_igual(_celda(d.player), "8,2", "nivel 200: jugador")
	_igual(d.demonsList.size(), 53, "nivel 200: demonios")
	_igual(LevelManager.demonsAlive, 53, "nivel 200: enemigos")

	# Nivel que no está en el fichero
	d = _cargar(500)
	_igual(d.number, 0, "nivel 500: número 0")
	_igual(d.backgroundList.size(), 0, "nivel 500: sin celdas")
	_igual(d.player, null, "nivel 500: sin jugador")
	_igual(LevelManager.demonsAlive, 0, "nivel 500: sin enemigos")

	# El contador suma, no se pone a cero al cargar
	LevelManager.demonsAlive = 3
	LevelManager.cargaNivelDesdeCsv(1, false)
	_igual(LevelManager.demonsAlive, 5, "cargar suma al contador")

	# Las siguientes cargas usan las líneas en caché, no el fichero
	LevelManager.lineasNivelesPC = PackedStringArray(["7,P,D,,", "7,,PL"])
	d = _cargar(7)
	_igual(_celdas(d.demonsList), ["0,2"], "caché: se leen las líneas guardadas")
	_igual(_celda(d.player), "1,2", "caché: segunda línea")
	LevelManager.lineasNivelesPC = PackedStringArray()


# --- Los 200 niveles frente al recuento independiente de tests/datos/recuento_NivelesPC.ps1 ---

func _probar_recuento_de_todos() -> void:
	var lineas := FileAccess.get_file_as_string("res://tests/datos/recuento_NivelesPC.txt").strip_edges().split("\n")
	var columnas := lineas[0].split(",")
	_igual(lineas.size() - 1, 200, "recuento: 200 niveles")
	_igual(GameManager.nivelMax, 200, "recuento: coincide con el nivel máximo del juego")
	var distintos := 0
	for k in range(1, lineas.size()):
		var esperado := lineas[k].split(",")
		var nivel := int(esperado[0])
		var d := _cargar(nivel)
		var obtenido := {
			"fondo": d.backgroundList.size(), "P": d.platformsList.size(), "L": d.laddersList.size(),
			"T": d.terrainsList.size(), "R": d.rocksList.size(), "DR": d.doorsList.size(), "D": d.demonsList.size(),
			"S": d.saintsList.size(), "G": d.gargoylesList.size(), "CD": d.candlesList.size(), "M1": d.mark1List.size(),
			"SPWL": d.spiderWebLeftList.size(), "SPWR": d.spiderWebRightList.size(),
			"POBB": d.pileOfBonesBigList.size(), "POBS": d.pileOfBonesSmallList.size(),
			"POBL": d.pileOfBonesLeftList.size(), "POBR": d.pileOfBonesRightList.size(),
			"PL": 0 if d.player == null else 1, "CP": 0 if d.coPlayer == null else 1,
		}
		var enemigos := int(esperado[columnas.find("D")]) + int(esperado[columnas.find("S")]) + int(esperado[columnas.find("G")])
		var ok := d.number == nivel and LevelManager.demonsAlive == enemigos
		for c in range(1, columnas.size()):
			var n := int(esperado[c])
			# con varios PL o CP el DTO guarda solo el último
			if columnas[c] in ["PL", "CP"]:
				n = mini(n, 1)
			ok = ok and obtenido[columnas[c]] == n
		if not ok:
			distintos += 1
			printerr("FALLO recuento nivel %d: esperado %s, obtenido %s, enemigos %d" % [nivel, lineas[k], obtenido, LevelManager.demonsAlive])
	_igual(distintos, 0, "recuento: niveles distintos")


# --- Casos límite (tests/datos/niveles_limite.csv: BOM delante del primer número, \r\n, número fuera de Int32, espacios, signo,
# minúsculas, notas en la columna 18, dos PL, fila sin número, nivel repetido más abajo) ---

func _probar_casos_limite() -> void:
	var bytes := FileAccess.get_file_as_bytes(LIMITE)
	_igual(bytes.slice(0, 3), PackedByteArray([0xEF, 0xBB, 0xBF]), "límite: el fichero empieza por BOM")
	_copiar(bytes, pm.RutaNivelDeUsuario(5))
	_copiar(bytes, pm.RutaNivelDeUsuario(6))

	var d := _cargar(5, true)
	_igual(d.number, 5, "límite: '  5 ' y '+5' cuentan como el nivel 5")
	_igual(d.backgroundList.size(), 27, "límite: fondo 14 + 3 + 4 + 1 + 5 + 0 (máximo 15 columnas, línea vacía final)")
	_igual(_celdas(d.demonsList), ["0,1"], "límite: 'D  ' es demonio y 'd' no")
	_igual(_celda(d.player), "1,1", "límite: con dos PL vale el último; el PL de la columna 18 no cuenta")
	_igual(_celdas(d.saintsList), ["1,2"], "límite: santo")
	_igual(_celdas(d.gargoylesList), ["1,3"], "límite: 'G\\r' al final de la línea es gárgola")
	_igual(_celda(d.coPlayer), "2,1", "límite: segundo jugador")
	_igual(_celdas(d.doorsList), ["2,2"], "límite: puerta")
	_igual(_celdas(d.terrainsList), ["2,3"], "límite: terreno")
	_igual(_celdas(d.laddersList), ["2,4"], "límite: 'L\\r' es escalera")
	_igual(_celdas(d.rocksList), ["3,1"], "límite: la fila 'nota' cuenta como del nivel 5")
	_igual(_celdas(d.pileOfBonesBigList + d.pileOfBonesLeftList + d.pileOfBonesRightList + d.spiderWebRightList + d.mark1List),
		["4,1", "4,2", "4,3", "4,4", "4,5"], "límite: el nivel 5 repetido tras el 6 sigue en la fila 4")
	_igual(LevelManager.demonsAlive, 3, "límite: enemigos D, S y G")

	d = _cargar(6, true)
	_igual(d.number, 6, "límite: nivel 6")
	_igual(_celdas(d.backgroundList), ["0,1", "1,1"], "límite: '99999999999' no cabe en Int32 y cuenta como fila del 6, que termina donde vuelve el 5")
	_igual(LevelManager.demonsAlive, 2, "límite: nivel 6, dos demonios")
	# Sin quitar el BOM, la primera línea no empezaría por número y el nivel 5 perdería su fila 0
	_igual(LevelManager._quitaBOM("\uFEFF  5 ,D"), "  5 ,D", "se quita el BOM")

	# _tryParseInt frente a int.TryParse (NumberStyles.Integer)
	for caso: Array in [["7", 7], [" 7 ", 7], ["\t-3", -3], ["+0", 0], ["", null], ["LEVEL", null], ["1 2", null],
			["1.0", null], ["2147483647", 2147483647], ["-2147483648", -2147483648], ["2147483648", null], ["+", null], ["٣", null]]:
		_igual(LevelManager._tryParseInt(caso[0]), caso[1], "TryParse('%s')" % caso[0])


# --- Carpeta e importación de los niveles de usuario (design D5) ---

func _probar_importacion() -> void:
	var de_unity := "4,P,P,P,P,P,P,P,P,P,P,P,P,P\n4,P,D,,,,,,,,,,,P\n".to_utf8_buffer()
	var en_unity := CARPETA_UNITY.path_join("U4.csv")
	_copiar(de_unity, en_unity)
	var fecha := FileAccess.get_modified_time(en_unity)

	var ruta := pm.RutaNivelDeUsuario(4)
	_igual(ruta, CARPETA.path_join("U4.csv"), "U4: ruta en la carpeta del port")
	_igual(FileAccess.get_file_as_bytes(ruta), de_unity, "U4: importado byte a byte")
	_igual(FileAccess.get_file_as_bytes(en_unity), de_unity, "U4: el de Unity no cambia")
	_igual(FileAccess.get_modified_time(en_unity), fecha, "U4: fecha del de Unity sin cambios")
	_igual(FileAccess.file_exists(ruta + ".tmp"), false, "U4: no queda temporal")

	# Con copia propia, no se vuelve a importar ni se sobrescribe
	var propio := "4,P,P\n".to_utf8_buffer()
	_copiar(propio, ruta)
	pm.RutaNivelDeUsuario(4)
	_igual(FileAccess.get_file_as_bytes(ruta), propio, "U4: la copia del port no se sobrescribe")

	# Un fichero vacío de Unity se copia vacío
	_copiar(PackedByteArray(), CARPETA_UNITY.path_join("U8.csv"))
	ruta = pm.RutaNivelDeUsuario(8)
	_igual(FileAccess.file_exists(ruta), true, "U8 vacío: se copia")
	_igual(FileAccess.get_file_as_bytes(ruta).size(), 0, "U8 vacío: sigue vacío")

	# Sin fichero en ninguna carpeta: devuelve la ruta y no crea nada
	ruta = pm.RutaNivelDeUsuario(9)
	_igual(FileAccess.file_exists(ruta), false, "U9: no existe en ninguna carpeta")

	# Carga para jugar de un U{n}.csv con el formato que escribe el editor (importado de Unity)
	var u3 := "3,P,P,P,P,P,P,P,P,P,P,P,P,P\n"
	for fila in 8:
		u3 += "3,P,%s,,,,,,,,,,PL,P\n" % ("D" if fila == 0 else "")
	u3 += "3,P,P,P,P,P,P,P,P,P,P,P,P,P\n"
	_copiar(u3.to_utf8_buffer(), CARPETA_UNITY.path_join("U3.csv"))
	var d := _cargar(3, true)
	_igual(d.number, 3, "U3 para jugar: número")
	_igual(d.backgroundList.size(), 130, "U3 para jugar: 13 columnas en 10 filas (la línea vacía final no tiene celdas)")
	_igual(_celdas(d.demonsList), ["1,2"], "U3 para jugar: el demonio está dentro del borde")
	_igual(_celda(d.player), "8,12", "U3 para jugar: vale el último PL")
	_igual(d.platformsList.size(), 13 * 2 + 8 * 2, "U3 para jugar: borde de P")
	_igual(LevelManager.demonsAlive, 1, "U3 para jugar: enemigos")

	# U8 vacío importado: nivel vacío (sin error); U9 sin fichero: nivel vacío (con error en el log)
	d = _cargar(8, true)
	_igual(d.number, 0, "U8 vacío para jugar: nivel vacío")
	_igual(d.backgroundList.size(), 0, "U8 vacío para jugar: sin celdas")
	print("(se espera a continuación un error de nivel de usuario U9 inexistente)")
	d = _cargar(9, true)
	_igual(d.number + d.backgroundList.size(), 0, "U9 inexistente para jugar: nivel vacío")
	_igual(d.player, null, "U9 inexistente para jugar: sin jugador")

	# Sin carpeta de Unity conocida no se importa
	pm.ConfigurarCarpetas(CARPETA, "")
	_copiar(de_unity, CARPETA_UNITY.path_join("U5.csv"))
	_igual(FileAccess.file_exists(pm.RutaNivelDeUsuario(5)), false, "sin carpeta de Unity no se importa")
	pm.ConfigurarCarpetas(CARPETA, CARPETA_UNITY)


# --- Escritura de U{n}.csv (design D6) ---

const BORDE_3 := "3,P,P,P,P,P,P,P,P,P,P,P,P,P\n"
const VACIA_3 := "3,P,,,,,,,,,,,,P\n"

func _probar_escritura() -> void:
	_igual(VACIA_3.strip_edges().split(",").size(), 14, "la fila vacía esperada tiene 14 columnas")
	var nivel_real := GameManager.currentUserLevel

	# Escenario de la spec: demonio en la esquina superior izquierda del área editable
	GameManager.currentUserLevel = 3
	_editor({Vector2i(0, 24): LevelEditorManager.Brush.Demon})
	var esperado := BORDE_3 + "3,P,D,,,,,,,,,,,P\n"
	for i in 7:
		esperado += VACIA_3
	esperado += BORDE_3
	_igual(LevelEditorManager.generateLevelCSVString(), esperado, "U3: texto de la spec")

	LevelEditorManager.SaveCurrentUserLevel()
	var ruta := CARPETA.path_join("U3.csv")
	_igual(FileAccess.get_file_as_bytes(ruta), esperado.to_utf8_buffer(), "U3: fichero UTF-8 sin BOM, fin \\n")
	# Guardar otra vez sobrescribe
	_editor({})
	LevelEditorManager.SaveCurrentUserLevel()
	_igual(FileAccess.get_file_as_string(ruta).count("D"), 0, "U3: guardar sobrescribe")

	# Todas las brochas en la fila de arriba (y = 24), una por columna; Eraser no escribe nada
	GameManager.currentUserLevel = 7
	var B := LevelEditorManager.Brush
	var orden := [B.Platform, B.Ladder, B.Rock, B.Terrain, B.Demon, B.Saint, B.Gargoyle, B.Player, B.CoPlayer, B.Eraser, B.Door]
	var celdas := {}
	for x in orden.size():
		celdas[Vector2i(x, 24)] = orden[x]
	# y dos elementos en la última fila (y = 17), primera y última columna
	celdas[Vector2i(0, 17)] = B.Rock
	celdas[Vector2i(10, 17)] = B.Door
	_editor(celdas)
	var lineas := LevelEditorManager.generateLevelCSVString().split("\n")
	_igual(lineas.size(), 11, "U7: 10 líneas y fin \\n")
	_igual(lineas[1], "7,P,P,L,R,T,D,S,G,PL,CP,,DR,P", "U7: códigos de todas las brochas")
	_igual(lineas[2], "7,P,,,,,,,,,,,,P", "U7: fila vacía")
	_igual(lineas[8], "7,P,R,,,,,,,,,,DR,P", "U7: última fila del área editable")
	_igual(lineas[9], "7,P,P,P,P,P,P,P,P,P,P,P,P,P", "U7: borde inferior")
	_igual(lineas[10], "", "U7: termina en \\n")

	# Ida y vuelta: guardar y volver a abrir en el editor da las mismas brochas en las 88 celdas
	LevelEditorManager.SaveCurrentUserLevel()
	var leidas := LevelEditorManager.LeeCeldasDesdeCsv(LevelEditorManager.LeeLineas(pm.RutaNivelDeUsuario(7)))
	_igual(leidas.size(), 88, "ida y vuelta: 11 x 8 celdas")
	var distintas := 0
	for x in 11:
		for y in range(17, 25):
			var antes: int = celdas.get(Vector2i(x, y), B.Eraser)
			if leidas.get(Vector2i(x, y)) != antes:
				distintas += 1
	_igual(distintas, 0, "ida y vuelta: celdas distintas")

	# Decoración en un fichero de usuario: se abre vacía
	var con_vela := lineas.duplicate()
	con_vela[3] = "7,P,CD,,,,,,,,,,,P"
	leidas = LevelEditorManager.LeeCeldasDesdeCsv(con_vela)
	_igual(leidas[Vector2i(0, 22)], B.Eraser, "CD se abre como celda vacía")

	# Lectura de líneas como File.ReadAllLines: sin \n final, con \r\n y con BOM dan lo mismo
	var texto := "\n".join(lineas.slice(0, 10))
	var esperadas := lineas.slice(0, 10)
	for variante: Array in [["sin \\n final", texto], ["con \\n final", texto + "\n"], ["\\r\\n", texto.replace("\n", "\r\n") + "\r\n"],
			["BOM", "\uFEFF" + texto + "\n"], ["\\r", texto.replace("\n", "\r") + "\r"]]:
		_copiar(variante[1].to_utf8_buffer(), CARPETA.path_join("U20.csv"))
		_igual(LevelEditorManager.LeeLineas(CARPETA.path_join("U20.csv")), esperadas, "ReadAllLines " + variante[0])
	_copiar(PackedByteArray(), CARPETA.path_join("U20.csv"))
	_igual(LevelEditorManager.LeeLineas(CARPETA.path_join("U20.csv")).size(), 0, "ReadAllLines de un fichero vacío")
	_igual(LevelEditorManager.LeeCeldasDesdeCsv(PackedStringArray()).size(), 0, "fichero vacío: ninguna celda")
	# Sin \n final, el editor abre igual las 8 filas interiores
	_copiar(texto.to_utf8_buffer(), CARPETA.path_join("U20.csv"))
	_igual(LevelEditorManager.LeeCeldasDesdeCsv(LevelEditorManager.LeeLineas(CARPETA.path_join("U20.csv"))).size(), 88, "sin \\n final: 88 celdas")

	LevelEditorManager.levelElements = {}
	GameManager.currentUserLevel = nivel_real


# --- U{n}.csv reales escritos por la versión Unity (solo lectura; no se copian ni se añaden al repositorio) ---

func _probar_niveles_reales_de_unity() -> void:
	var carpeta := PersistenceManager.CarpetaDeUnity()
	if carpeta == "" or not DirAccess.dir_exists_absolute(carpeta):
		print("AVISO: no hay carpeta de datos de la versión Unity; se salta la comparación con niveles reales")
		return
	var nivel_real := GameManager.currentUserLevel
	var comparados := 0
	for n in range(1, GameManager.userLevelMax + 1):
		var ruta := carpeta.path_join("U%d.csv" % n)
		if not FileAccess.file_exists(ruta):
			continue
		var fecha := FileAccess.get_modified_time(ruta)
		var original := FileAccess.get_file_as_bytes(ruta)
		if original.is_empty():
			continue
		# Abrirlo en el editor (el borrador no deja nada en levelElements) y volver a guardarlo
		var celdas := LevelEditorManager.LeeCeldasDesdeCsv(LevelEditorManager.LeeLineas(ruta))
		var elementos := {}
		for c: Vector2i in celdas:
			if celdas[c] != LevelEditorManager.Brush.Eraser:
				elementos[c] = celdas[c]
		_editor(elementos)
		GameManager.currentUserLevel = n
		_igual(LevelEditorManager.generateLevelCSVString().to_utf8_buffer() == original, true, "real U%d.csv: se regenera byte a byte" % n)
		_igual(FileAccess.get_modified_time(ruta), fecha, "real U%d.csv: fecha sin cambios" % n)
		comparados += 1
	print("niveles de usuario reales de la versión Unity comparados: %d" % comparados)
	LevelEditorManager.levelElements = {}
	GameManager.currentUserLevel = nivel_real


## Llena levelElements como lo deja el editor (las celdas del borrador no se guardan en el diccionario).
func _editor(celdas: Dictionary) -> void:
	LevelEditorManager.levelElements = {}
	for c: Vector2i in celdas:
		var brocha: LevelEditorManager.Brush = celdas[c]
		var tipo := EditorElement.EditorElementType.Tile if brocha in [LevelEditorManager.Brush.Platform, LevelEditorManager.Brush.Ladder] else EditorElement.EditorElementType.Prefab
		LevelEditorManager.levelElements[c] = EditorElement.new(tipo, brocha, null)


# --- Auxiliares ---

func _copiar(bytes: PackedByteArray, ruta: String) -> void:
	DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _limpiar() -> void:
	for carpeta in [CARPETA_UNITY, CARPETA]:
		if not DirAccess.dir_exists_absolute(carpeta):
			continue
		for nombre in DirAccess.get_files_at(carpeta):
			DirAccess.remove_absolute(carpeta.path_join(nombre))
	DirAccess.make_dir_recursive_absolute(CARPETA_UNITY)


## Carga un nivel del juego con el contador de enemigos a cero.
func _cargar(nivel: int, isUserLevel := false) -> LevelDTO:
	LevelManager.demonsAlive = 0
	LevelManager.cargaNivelDesdeCsv(nivel, isUserLevel)
	return LevelManager.levelDTO


func _celda(e: LevelElementDTO) -> Variant:
	return null if e == null else "%d,%d" % [e.row, e.col]


func _celdas(lista: Array) -> Array:
	var r: Array = []
	for e: LevelElementDTO in lista:
		r.append(_celda(e))
	return r


func _igual(valor: Variant, esperado: Variant, texto: String) -> void:
	_comprobar(valor == esperado, "%s = %s (esperado %s)" % [texto, valor, esperado])


func _comprobar(ok: bool, texto: String) -> void:
	if not ok:
		_fallos += 1
		printerr("FALLO ", texto)
