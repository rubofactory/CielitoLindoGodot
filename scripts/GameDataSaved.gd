## Port de la clase GameDataSaved (PersistenceManager.cs): lo que se guarda en levelsStatusPC.json.
## No cambiar los nombres de los campos: son las claves del JSON compartido con la versión Unity.
class_name GameDataSaved
extends RefCounted

## Avance de los niveles (índice = nivel - 1). Puede contener null: nivel sin datos.
var levelStatusArray: Array = []
## Número del último nivel cargado
var lastLevelLoaded: int = 0
## Versión del formato guardado
var version: int = 1


## Equivale a los dos constructores de C# (vacío y con datos).
func _init(levelStatusArrayArg: Array = [], lastLevelLoadedArg: int = 0) -> void:
	levelStatusArray = levelStatusArrayArg
	lastLevelLoaded = lastLevelLoadedArg


## Mismo JSON que JsonUtility.ToJson: los null se escriben como un LevelStatus por defecto.
func a_json() -> String:
	var estados: Array = []
	for s in levelStatusArray:
		estados.append((s if s != null else LevelStatus.new()).a_diccionario())
	# sort_keys = false: mismo orden de claves que JsonUtility
	return JSON.stringify({"levelStatusArray": estados, "lastLevelLoaded": lastLevelLoaded, "version": version}, "", false)


## Equivale a JsonUtility.FromJson. Devuelve null si el texto no es un objeto JSON válido.
static func desde_json(texto: String) -> GameDataSaved:
	var json := JSON.new()
	if json.parse(texto) != OK or not json.data is Dictionary:
		return null
	var d: Dictionary = json.data
	var datos := GameDataSaved.new()
	if d.get("levelStatusArray") is Array:
		for e in d["levelStatusArray"]:
			datos.levelStatusArray.append(LevelStatus.desde_diccionario(e))
	if d.get("lastLevelLoaded") is float or d.get("lastLevelLoaded") is int:
		datos.lastLevelLoaded = int(d["lastLevelLoaded"])
	if d.get("version") is float or d.get("version") is int:
		datos.version = int(d["version"])
	return datos
