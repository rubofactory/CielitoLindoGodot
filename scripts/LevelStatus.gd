## Port de la clase LevelStatus (PersistenceManager.cs): estado guardado de un nivel.
## No cambiar los nombres de los campos: son las claves del JSON compartido con la versión Unity.
class_name LevelStatus
extends RefCounted

var resolutionTime: float = -1.0 # en segundos; negativo significa que no se ha cronometrado
var levelRanking: LevelManager.LevelRanking = LevelManager.LevelRanking.NotRanked # sin ranking por defecto
var levelState: LevelManager.LevelResolution = LevelManager.LevelResolution.NotPlayed # por defecto no jugado


## Mismo objeto que escribe JsonUtility (enums como enteros, en el mismo orden de claves).
func a_diccionario() -> Dictionary:
	return {"resolutionTime": float(resolutionTime), "levelRanking": int(levelRanking), "levelState": int(levelState)}


## Lee un estado del JSON. Como JsonUtility, las claves que falten conservan su valor por defecto.
## JSON.parse_string devuelve los números como float: se convierten con int().
static func desde_diccionario(d: Variant) -> LevelStatus:
	var s := LevelStatus.new()
	if d is Dictionary:
		if d.get("resolutionTime") is float or d.get("resolutionTime") is int:
			s.resolutionTime = float(d["resolutionTime"])
		if d.get("levelRanking") is float or d.get("levelRanking") is int:
			s.levelRanking = int(d["levelRanking"]) as LevelManager.LevelRanking
		if d.get("levelState") is float or d.get("levelState") is int:
			s.levelState = int(d["levelState"]) as LevelManager.LevelResolution
	return s
