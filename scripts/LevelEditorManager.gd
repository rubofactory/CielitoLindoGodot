## Port de LevelEditorManager.cs: editor de niveles de usuario de Main (estado InLevelEditor).
## De momento solo contiene la parte de ficheros (cambio formato-niveles): generar, escribir y leer U{n}.csv.
## La colocación visual (tiles, prefabs, brochas, contadores) se porta con el editor de niveles.
class_name LevelEditorManager
extends Node

## Brochas del editor; no reordenar (mismo orden que en el original)
enum Brush {
	Platform, Ladder, Rock, Terrain, Demon, Saint, Gargoyle, Player, CoPlayer, Eraser, Door
}

## Elementos colocados en la rejilla del editor, por celda (x de 0 a 10, y de 17 a 24).
## Sirve para saber si una celda ya está ocupada, para borrarla y para generar el CSV al guardar.
static var levelElements: Dictionary[Vector2i, EditorElement] = {}


## Guarda el nivel que se está editando en Application.persistentDataPath/U{n}.csv, donde n es
## GameManager.currentUserLevel. Sobrescribe el fichero si ya existe.
static func SaveCurrentUserLevel() -> void:
	var userLevelFileName := "U" + str(GameManager.currentUserLevel) + ".csv"
	MakeTextFile(userLevelFileName, generateLevelCSVString())


## Escribe content en Application.persistentDataPath/filename. Crea el fichero si no existe y lo sobrescribe
## si ya existe. Como File.WriteAllText: UTF-8 sin BOM, el texto tal cual.
static func MakeTextFile(filename: String, content: String) -> void:
	var path := PersistenceManager.instance.carpetaDatos.path_join(filename)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("LevelEditorManager: no se pudo escribir %s. %s" % [path, error_string(FileAccess.get_open_error())])
		return
	f.store_string(content)
	f.close()


## Parte de CargaCeldasDesdeCsv que no es visual (design formato-niveles D4): devuelve la brocha de cada celda
## de las líneas de un fichero U{n}.csv. El cambio del editor escribirá CargaCeldasDesdeCsv recorriendo este
## diccionario con PlaceLevelElementOnGrid.
## Se saltan la primera y la última línea (borde de P) y, en cada línea, las columnas 0 (número de nivel),
## 1 y la última (borde de P). La línea i va a la celda y = 25 - i (de 24 a 17) y la columna j a x = j - 2
## (de 0 a 10). Un fichero editado a mano con más líneas o columnas da celdas fuera de esos rangos, como en
## el original.
static func LeeCeldasDesdeCsv(dataLines: PackedStringArray) -> Dictionary[Vector2i, Brush]:
	var celdas: Dictionary[Vector2i, Brush] = {}
	for i in range(1, dataLines.size() - 1):
		var data := dataLines[i].split(",")
		for j in range(2, data.size() - 1):
			# Valor leído del CSV, sin espacios al final. Si el código no se reconoce, la celda se queda vacía.
			var brocha: Brush
			match data[j].strip_edges(false, true):
				"P": brocha = Brush.Platform
				"L": brocha = Brush.Ladder
				"T": brocha = Brush.Terrain
				"R": brocha = Brush.Rock
				"D": brocha = Brush.Demon
				"G": brocha = Brush.Gargoyle
				"S": brocha = Brush.Saint
				"PL": brocha = Brush.Player
				"CP": brocha = Brush.CoPlayer
				"DR": brocha = Brush.Door
				_: brocha = Brush.Eraser
			celdas[Vector2i(j - 2, 25 - i)] = brocha
	return celdas


## Líneas de un fichero como File.ReadAllLines: quita el BOM, parte por "\r\n", "\n" o "\r" y un salto de
## línea final no da una última línea vacía.
static func LeeLineas(path: String) -> PackedStringArray:
	var texto := FileAccess.get_file_as_string(path)
	if texto.begins_with("\uFEFF"):
		texto = texto.substr(1)
	texto = texto.replace("\r\n", "\n").replace("\r", "\n")
	var lineas := texto.split("\n")
	if texto.ends_with("\n") or texto.is_empty():
		lineas.resize(lineas.size() - 1)
	return lineas


## Genera el texto del U{n}.csv del nivel que se está editando: 10 líneas de 14 columnas con el número de
## nivel delante, borde de P y las 11 x 8 celdas del editor.
static func generateLevelCSVString() -> String:
	var levelCSVString := ""

	var sb := PackedStringArray()

	# Metemos una primera fila de P
	sb.append(str(GameManager.currentUserLevel))
	sb.append(",P,P,P,P,P,P,P,P,P,P,P,P,P\n")

	# Filas de la celda y = 24 (arriba) a y = 17 (abajo) y columnas x = 0 a 10
	for row in range(24, 16, -1):
		for col in range(0, 11):
			# En la primera columna metemos delante el número de nivel y una P de borde
			if col == 0:
				sb.append(str(GameManager.currentUserLevel))
				sb.append(",P,")

			# Si la celda está vacía no metemos nada
			var keyCelda := Vector2i(col, row)
			var editorElement: EditorElement = levelElements.get(keyCelda)
			if editorElement != null:
				# Añadimos el código de celda del elemento
				match editorElement.brush:
					Brush.Platform:
						sb.append("P")
					Brush.Ladder:
						sb.append("L")
					Brush.Eraser:
						pass # No añadimos nada en este caso
					Brush.Rock:
						sb.append("R")
					Brush.Terrain:
						sb.append("T")
					Brush.Demon:
						sb.append("D")
					Brush.Gargoyle:
						sb.append("G")
					Brush.Saint:
						sb.append("S")
					Brush.Player:
						sb.append("PL")
					Brush.CoPlayer:
						sb.append("CP")
					Brush.Door:
						sb.append("DR")
					_:
						pass

			# Ponemos una coma en todo caso
			sb.append(",")
			# En la última columna metemos una P de borde y un salto de línea
			if col == 10:
				sb.append("P\n")

	# Metemos una última fila de P
	sb.append(str(GameManager.currentUserLevel))
	sb.append(",P,P,P,P,P,P,P,P,P,P,P,P,P\n")

	levelCSVString = "".join(sb)
	return levelCSVString
