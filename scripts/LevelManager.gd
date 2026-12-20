## Port de LevelManager.cs.
## De momento contiene los enums globales que usa el progreso guardado (design base-proyecto D4) y la lectura
## de niveles del CSV (cambio formato-niveles). El resto del script se porta con la jugabilidad de Main.
class_name LevelManager
extends Node

## Se guardan como enteros en levelsStatusPC.json: no reordenar
enum LevelRanking {
	Gold, Silver, Copper, NotRanked
}

## Se guardan como enteros en levelsStatusPC.json: no reordenar
enum LevelResolution {
	Resolved, Pending, NotPlayed
}

const RUTA_NIVELES_PC: String = "res://assets/Resources/NivelesPC.csv"

## datos del nivel cargado por cargaNivelDesdeCsv
static var levelDTO: LevelDTO
## NivelesPC.csv partido en líneas; se lee una vez por sesión
static var lineasNivelesPC: PackedStringArray = PackedStringArray()
## demonios y santos vivos en la pantalla; util para determinar si se ha completado el nivel.
## Lo pone a 0 clearLevel (se porta con la jugabilidad), no la carga.
static var demonsAlive: int = 0


## Con este metodo vamos a crear objetos de nivel, cargando los datos de un csv
## nivelACargar: número de nivel a cargar del csv. isUserLevel: si es un nivel de usuario U{n}.csv.
static func cargaNivelDesdeCsv(nivelACargar: int, isUserLevel: bool) -> void:
	#Valor leido de csv
	var valueFromCsv: String

	var dataLines: PackedStringArray
	if isUserLevel:
		var path := PersistenceManager.instance.RutaNivelDeUsuario(nivelACargar)
		if FileAccess.file_exists(path):
			dataLines = _quitaBOM(FileAccess.get_file_as_string(path)).split("\n")
		else:
			#sin fichero se carga un nivel vacío en lugar de lanzar una excepción
			push_error("LevelManager: no existe el nivel de usuario " + path)
			dataLines = PackedStringArray()
	else:
		#NivelesPC.csv se parte en líneas una sola vez por sesión
		if lineasNivelesPC.is_empty():
			lineasNivelesPC = _quitaBOM(FileAccess.get_file_as_string(RUTA_NIVELES_PC)).split("\n")
		dataLines = lineasNivelesPC

	var numeroDeNivel := -1

	#construimos el objeto de carga
	levelDTO = LevelDTO.new()

	var lineaDentroDeNivel := 0 # fila del nivel que se está leyendo; es la fila r del DTO (celda y = 10 - r)

	#vamos recorriendo el fichero y vamos leyendo los datos de linea
	for i in dataLines.size():
		var data := dataLines[i].split(",")
		#si la columna 0 no es un número se mantiene el número de nivel de la línea anterior
		#(por eso la línea separadora ",,,," que hay tras cada nivel cuenta como su fila 10)
		var numeroLeido: Variant = _tryParseInt(data[0])
		if numeroLeido != null:
			numeroDeNivel = numeroLeido
		if numeroDeNivel == nivelACargar:
			levelDTO.number = numeroDeNivel
		#leemos 15 columnas máximo del csv: la de índice 14 (vacía en NivelesPC.csv) también es fondo
		var dataLength := data.size()
		if dataLength > 15:
			dataLength = 15
		if numeroDeNivel == nivelACargar:
			for j in range(1, dataLength):
				#Pintamos el fondo
				levelDTO.backgroundList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
				#quitamos espacios en blanco del final de la cadena (TrimEnd)
				valueFromCsv = data[j].strip_edges(false, true)
				match valueFromCsv:
					"P":
						levelDTO.platformsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"L":
						levelDTO.laddersList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"T":
						levelDTO.terrainsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"R":
						levelDTO.rocksList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"DR":
						levelDTO.doorsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"CD":
						levelDTO.candlesList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"M1":
						levelDTO.mark1List.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"SPWL":
						levelDTO.spiderWebLeftList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"SPWR":
						levelDTO.spiderWebRightList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"POBB":
						levelDTO.pileOfBonesBigList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"POBS":
						levelDTO.pileOfBonesSmallList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"POBL":
						levelDTO.pileOfBonesLeftList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"POBR":
						levelDTO.pileOfBonesRightList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
					"D":
						levelDTO.demonsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
						demonsAlive += 1
					"S":
						levelDTO.saintsList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
						demonsAlive += 1
					"G":
						levelDTO.gargoylesList.append(LevelElementDTO.new(lineaDentroDeNivel, j))
						demonsAlive += 1
					"PL":
						levelDTO.player = LevelElementDTO.new(lineaDentroDeNivel, j)
					"CP":
						levelDTO.coPlayer = LevelElementDTO.new(lineaDentroDeNivel, j)
					_:
						pass # texto no parseado: la celda queda solo como fondo
			lineaDentroDeNivel += 1
	#fin del for
	# Pendiente del cambio de jugabilidad (design formato-niveles D2): el original termina aquí guardando el
	# último nivel cargado (PersistenceManager.instance.GuardarProgresoDeNiveles(levelStatusArray, nivelACargar)
	# si no es nivel de usuario ni modo arcade) y llamando a actualizaTextoDemons(). Sin levelStatusArray
	# cargado, guardar borraría el progreso.


## int.TryParse con el estilo por defecto de .NET (NumberStyles.Integer): espacios delante y detrás, signo
## opcional y dígitos, dentro del rango de Int32. Devuelve el número o null si no es válido.
static func _tryParseInt(s: String) -> Variant:
	var blancos := " \t\n\v\f\r"
	var ini := 0
	var fin := s.length()
	while ini < fin and blancos.contains(s[ini]):
		ini += 1
	while fin > ini and blancos.contains(s[fin - 1]):
		fin -= 1
	var negativo := false
	if ini < fin and (s[ini] == "+" or s[ini] == "-"):
		negativo = s[ini] == "-"
		ini += 1
	if ini >= fin:
		return null
	var valor := 0
	for k in range(ini, fin):
		var c := s.unicode_at(k)
		if c < 48 or c > 57:
			return null
		valor = valor * 10 + (c - 48)
		if valor > 2147483648:
			return null
	if negativo:
		valor = -valor
	if valor > 2147483647 or valor < -2147483648:
		return null
	return valor


## Quita la marca BOM inicial, como TextAsset.text y File.ReadAllText.
static func _quitaBOM(texto: String) -> String:
	return texto.substr(1) if texto.begins_with("\uFEFF") else texto
