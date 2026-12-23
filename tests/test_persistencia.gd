## Progreso del modo historia (spec progress-persistence, design D3 y D7).
## Uso: godot --headless --path . --script res://tests/test_persistencia.gd [-- <levelsStatusPC.json de Unity>]
## Con el argumento, comprueba además que un progreso real de la versión Unity se importa y se lee igual.
## El fichero indicado solo se lee.
extends SceneTree

const CARPETA := "user://tests/persistencia"
const CARPETA_UNITY := "user://tests/persistencia/unity"
const JSON_UNITY := '{"levelStatusArray":[{"resolutionTime":12.5,"levelRanking":0,"levelState":0},{"resolutionTime":-1.0,"levelRanking":3,"levelState":2}],"lastLevelLoaded":3,"version":1}'

var _fallos := 0
var pm: PersistenceManager


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	pm = PersistenceManager.instance
	_comprobar(pm != null and pm.get_parent() == root, "autoload PersistenceManagerSingleton con instance")
	_limpiar()

	# Carpeta de la versión Unity de cada versión: la Lite tiene la suya (productName CielitoLindo Lite)
	var licencia := GameManager.gameLicense
	GameManager.gameLicense = GameManager.GameLicense.Pay
	var completa := PersistenceManager.CarpetaDeUnity()
	GameManager.gameLicense = GameManager.GameLicense.Free
	var lite := PersistenceManager.CarpetaDeUnity()
	GameManager.gameLicense = licencia
	var perfil := OS.get_environment("USERPROFILE")
	_igual(completa, perfil.path_join("AppData/LocalLow/RuboFactory/CielitoLindo"), "carpeta Unity de la completa")
	_igual(lite, perfil.path_join("AppData/LocalLow/RuboFactory/CielitoLindo Lite"), "carpeta Unity de la Lite")

	# Sin fichero propio ni de Unity: progreso vacío
	pm.ConfigurarCarpetas(CARPETA, CARPETA_UNITY)
	var d := pm.CargarProgresoDeNiveles()
	_igual(d.levelStatusArray.size(), PersistenceManager.NumeroDeSlots, "vacío: 300 posiciones")
	_igual(d.levelStatusArray[0], null, "vacío: niveles sin datos")
	_igual(d.lastLevelLoaded, 1, "vacío: último nivel 1")
	_igual(FileAccess.file_exists(pm.rutaJson), false, "cargar no crea el fichero")

	# Importación del progreso de Unity (se copia tal cual y el original no se toca)
	_escribir(CARPETA_UNITY.path_join("levelsStatusPC.json"), JSON_UNITY)
	d = pm.CargarProgresoDeNiveles()
	_igual(FileAccess.get_file_as_string(pm.rutaJson), JSON_UNITY, "importado byte a byte")
	_igual(FileAccess.get_file_as_string(CARPETA_UNITY.path_join("levelsStatusPC.json")), JSON_UNITY, "original de Unity intacto")
	_igual(d.lastLevelLoaded, 3, "importado: último nivel")
	_igual(d.levelStatusArray.size(), 300, "importado: normalizado a 300")
	_igual(d.levelStatusArray[0].resolutionTime, 12.5, "importado: tiempo")
	_igual(d.levelStatusArray[0].levelRanking, LevelManager.LevelRanking.Gold, "importado: ranking")
	_igual(d.levelStatusArray[0].levelState, LevelManager.LevelResolution.Resolved, "importado: estado")
	_igual(d.levelStatusArray[1].levelState, LevelManager.LevelResolution.NotPlayed, "importado: nivel 2")
	# Con fichero propio ya no se vuelve a importar
	_escribir(CARPETA_UNITY.path_join("levelsStatusPC.json"), '{"lastLevelLoaded":9}')
	_igual(pm.CargarProgresoDeNiveles().lastLevelLoaded, 3, "solo se importa la primera vez")

	# Guardar y cargar: mismo formato que JsonUtility
	var estados: Array = []
	estados.resize(300)
	var s := LevelStatus.new()
	s.resolutionTime = 33.25
	s.levelRanking = LevelManager.LevelRanking.Silver
	s.levelState = LevelManager.LevelResolution.Resolved
	estados[0] = s
	estados[2] = s
	pm.GuardarProgresoDeNiveles(estados, 5)
	var texto := FileAccess.get_file_as_string(pm.rutaJson)
	_comprobar(texto.begins_with('{"levelStatusArray":[{"resolutionTime":33.25,"levelRanking":1,"levelState":0},{"resolutionTime":-1.0,"levelRanking":3,"levelState":2},'), "formato JsonUtility (null como estado por defecto): " + texto.left(160))
	_comprobar(texto.ends_with('],"lastLevelLoaded":5,"version":1}'), "claves finales en orden: " + texto.right(60))
	_igual(texto.count("\"resolutionTime\""), 300, "el fichero escrito tiene 300 estados")
	_igual(FileAccess.file_exists(pm.rutaJsonTemporal), false, "no queda el fichero temporal")
	d = pm.CargarProgresoDeNiveles()
	_igual(d.lastLevelLoaded, 5, "recargado: último nivel")
	_igual(d.levelStatusArray[2].resolutionTime, 33.25, "recargado: tiempo")
	_comprobar(typeof(d.levelStatusArray[2].levelRanking) == TYPE_INT, "recargado: enums como enteros")

	# Consultas del progreso
	var nivel_max_real := GameManager.nivelMax
	GameManager.nivelMax = 4
	_igual(pm.primerNivelNoCompletado(), 2, "primer nivel no completado")
	_igual(pm.numeroDeNivelesCompletados(), 2, "niveles completados")
	_igual(pm.ultimoNivelCargado(), 5, "último nivel cargado")
	var todos: Array = []
	for i in 4:
		todos.append(s)
	pm.GuardarProgresoDeNiveles(todos, 4)
	_igual(pm.primerNivelNoCompletado(), -1, "todos completados")
	GameManager.nivelMax = nivel_max_real

	# Borrar el progreso
	pm.BorraProgresoDeNiveles()
	d = pm.CargarProgresoDeNiveles()
	_igual(d.levelStatusArray[0].levelState, LevelManager.LevelResolution.NotPlayed, "borrado: nivel 1 sin jugar")
	_igual(d.lastLevelLoaded, 1, "borrado: último nivel 1")

	# Fichero dañado o incompleto
	_escribir(pm.rutaJson, "{esto no es json")
	d = pm.CargarProgresoDeNiveles()
	_igual(d.levelStatusArray.size(), 300, "dañado: progreso vacío")
	_igual(d.lastLevelLoaded, 1, "dañado: último nivel 1")
	_escribir(pm.rutaJson, '{"lastLevelLoaded":0}')
	d = pm.CargarProgresoDeNiveles()
	_igual(d.levelStatusArray.size(), 300, "sin array: 300 posiciones")
	_igual(d.lastLevelLoaded, 1, "lastLevelLoaded 0 pasa a 1")

	# Progreso real de la versión Unity (opcional)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_probar_real(args[0])

	_limpiar()
	print("test_persistencia: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func _probar_real(ruta: String) -> void:
	var original := FileAccess.get_file_as_bytes(ruta)
	_comprobar(not original.is_empty(), "se puede leer " + ruta)
	if original.is_empty():
		return
	var real := GameDataSaved.desde_json(original.get_string_from_utf8())
	_comprobar(real != null, "el progreso real se interpreta")
	if real == null:
		return
	_limpiar()
	var f := FileAccess.open(CARPETA_UNITY.path_join("levelsStatusPC.json"), FileAccess.WRITE)
	f.store_buffer(original)
	f.close()
	var d := pm.CargarProgresoDeNiveles()
	_igual(d.lastLevelLoaded, maxi(real.lastLevelLoaded, 1), "real: último nivel")
	var resueltos := 0
	for e in real.levelStatusArray:
		if e.levelState == LevelManager.LevelResolution.Resolved:
			resueltos += 1
	var resueltos_cargados := 0
	for e in d.levelStatusArray:
		if e != null and e.levelState == LevelManager.LevelResolution.Resolved:
			resueltos_cargados += 1
	_igual(resueltos_cargados, resueltos, "real: niveles resueltos")
	# Volver a guardarlo da el mismo JSON que escribió Unity
	pm.GuardarProgresoDeNiveles(d.levelStatusArray.slice(0, real.levelStatusArray.size()), d.lastLevelLoaded)
	var regrabado := FileAccess.get_file_as_string(pm.rutaJson)
	_igual(regrabado == original.get_string_from_utf8(), true, "real: al guardarlo de nuevo sale el mismo JSON")
	print("progreso real: %d niveles, %d resueltos, último %d" % [real.levelStatusArray.size(), resueltos, real.lastLevelLoaded])
	_igual(FileAccess.get_file_as_bytes(ruta) == original, true, "real: el fichero de Unity no ha cambiado")


func _escribir(ruta: String, texto: String) -> void:
	DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(texto)
	f.close()


func _limpiar() -> void:
	for carpeta in [CARPETA_UNITY, CARPETA]:
		if not DirAccess.dir_exists_absolute(carpeta):
			continue
		for nombre in DirAccess.get_files_at(carpeta):
			DirAccess.remove_absolute(carpeta.path_join(nombre))
	DirAccess.make_dir_recursive_absolute(CARPETA_UNITY)


func _igual(valor: Variant, esperado: Variant, texto: String) -> void:
	_comprobar(valor == esperado, "%s = %s (esperado %s)" % [texto, valor, esperado])


func _comprobar(ok: bool, texto: String) -> void:
	if not ok:
		_fallos += 1
		printerr("FALLO ", texto)
