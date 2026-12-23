## Port de PersistenceManager.cs (design D3 y D7): progreso del modo historia en JSON
## (levelsStatusPC.json), con el mismo formato que la versión Unity.
## Autoload "PersistenceManagerSingleton"; el resto del juego lo usa como en C#:
##   PersistenceManager.instance.CargarProgresoDeNiveles()
## No se porta la migración del fichero antiguo levelsStatus.dat (BinaryFormatter). En su lugar, la primera
## vez que no hay progreso propio se importa el levelsStatusPC.json de la versión Unity si existe.
class_name PersistenceManager
extends Node

## número de posiciones del array de progreso (índice = nivel - 1); el juego tiene siempre menos niveles
const NumeroDeSlots: int = 300

## nombre del fichero de progreso dentro de la carpeta de datos (el mismo que usa la versión Unity de PC)
const ArchivoJson: String = "levelsStatusPC.json"

## Esta clase es un singleton y el resto de scripts acceden a su funcionalidad por instance.
static var instance: PersistenceManager

## carpeta de datos del port (Application.persistentDataPath): progreso y niveles de usuario U{n}.csv
var carpetaDatos: String
## rutas completas, calculadas en _init (Awake)
var rutaJson: String
var rutaJsonTemporal: String
## carpeta del progreso de la versión Unity en este ordenador ("" si no se conoce)
var carpetaUnity: String


## Awake
func _init() -> void:
	ConfigurarCarpetas("user://", CarpetaDeUnity())
	if instance != null and instance != self:
		queue_free()
		return
	instance = self


## Carpeta de Application.persistentDataPath de la versión Unity de esta misma versión del juego: la compañía es
## RuboFactory y el producto, CielitoLindo o, en la Lite, CielitoLindo Lite (productName de BuildWindows.cs).
static func CarpetaDeUnity() -> String:
	var producto := NombreDeProducto()
	if OS.has_feature("windows"):
		var perfil := OS.get_environment("USERPROFILE")
		return perfil.path_join("AppData/LocalLow/RuboFactory").path_join(producto) if perfil != "" else ""
	if OS.has_feature("linux"):
		var casa := OS.get_environment("HOME")
		return casa.path_join(".config/unity3d/RuboFactory").path_join(producto) if casa != "" else ""
	return ""


## Nombre de producto de la versión: CielitoLindo o, con la licencia Free (Lite), CielitoLindo Lite.
static func NombreDeProducto() -> String:
	return "CielitoLindo Lite" if GameManager.gameLicense == GameManager.GameLicense.Free else "CielitoLindo"


## Fija las carpetas de trabajo (las pruebas usan carpetas propias).
func ConfigurarCarpetas(carpeta: String, carpetaDeUnity: String) -> void:
	carpetaDatos = carpeta
	rutaJson = carpeta.path_join(ArchivoJson)
	rutaJsonTemporal = rutaJson + ".tmp"
	carpetaUnity = carpetaDeUnity


## Guarda los datos de avance. Escribe primero un fichero temporal y luego lo pone en lugar del definitivo,
## para que un cierre a mitad de guardado no deje el progreso a medias. Si no se puede guardar, avisa en el
## log y sigue: un fallo al guardar no debe romper la carga del nivel.
func GuardarProgresoDeNiveles(levelStatusArray: Array, lastLevelLoaded: int) -> void:
	var datos := GameDataSaved.new(levelStatusArray, lastLevelLoaded)
	_escribirAtomico(datos.a_json().to_utf8_buffer())


## Escribe contenido en ruta (por defecto, el progreso) a través de ruta + ".tmp".
func _escribirAtomico(contenido: PackedByteArray, ruta: String = "") -> bool:
	if ruta == "":
		ruta = rutaJson
	var rutaTemporal := ruta + ".tmp"
	var f := FileAccess.open(rutaTemporal, FileAccess.WRITE)
	if f == null:
		push_warning("PersistenceManager: no se pudo guardar %s. %s" % [ruta.get_file(), error_string(FileAccess.get_open_error())])
		return false
	f.store_buffer(contenido)
	f.close()

	var final := ProjectSettings.globalize_path(ruta)
	var temporal := ProjectSettings.globalize_path(rutaTemporal)
	if not FileAccess.file_exists(ruta):
		var err := DirAccess.rename_absolute(temporal, final)
		if err != OK:
			push_warning("PersistenceManager: no se pudo guardar %s. %s" % [ruta.get_file(), error_string(err)])
			return false
		return true

	var err_sustituir := DirAccess.rename_absolute(temporal, final)
	if err_sustituir != OK:
		# si sustituir falla, sustituimos a mano (no atómico, pero funciona)
		push_warning("PersistenceManager: no se pudo sustituir el fichero, se sustituye a mano. %s" % error_string(err_sustituir))
		DirAccess.remove_absolute(final)
		var err := DirAccess.rename_absolute(temporal, final)
		if err != OK:
			push_warning("PersistenceManager: no se pudo guardar %s. %s" % [ruta.get_file(), error_string(err)])
			return false
	return true


## Borra el progreso de niveles guardando un array vacío, con el primer nivel como último cargado.
func BorraProgresoDeNiveles() -> void:
	var vacio: Array = []
	vacio.resize(NumeroDeSlots)
	GuardarProgresoDeNiveles(vacio, 1)


## Carga los datos de progreso. Usa levelsStatusPC.json si existe; si no, importa el de la versión Unity si
## lo hay; si no, devuelve el progreso vacío. El array devuelto tiene siempre NumeroDeSlots posiciones.
func CargarProgresoDeNiveles() -> GameDataSaved:
	var data: GameDataSaved = null

	if not FileAccess.file_exists(rutaJson):
		ImportarProgresoDeUnity()

	if FileAccess.file_exists(rutaJson):
		data = GameDataSaved.desde_json(FileAccess.get_file_as_string(rutaJson))
		if data == null:
			push_warning("PersistenceManager: no se pudo leer %s, se empieza con el progreso vacío." % ArchivoJson)

	if data == null:
		var vacio: Array = []
		vacio.resize(NumeroDeSlots)
		data = GameDataSaved.new(vacio, 1)
	return Normalizar(data)


## Si existe el levelsStatusPC.json de la versión Unity, lo copia como progreso propio (sin modificarlo).
## Devuelve true si se ha importado.
func ImportarProgresoDeUnity() -> bool:
	if carpetaUnity == "":
		return false
	var origen := carpetaUnity.path_join(ArchivoJson)
	if not FileAccess.file_exists(origen):
		return false
	var bytes := FileAccess.get_file_as_bytes(origen)
	if bytes.is_empty():
		push_warning("PersistenceManager: no se pudo leer el progreso de la versión Unity en %s" % origen)
		return false
	if _escribirAtomico(bytes):
		print("PersistenceManager: progreso importado de la versión Unity (%s)" % origen)
		return true
	return false


## Deja los datos cargados en un estado usable: array de NumeroDeSlots posiciones (rellenando con null si
## es más corto) y último nivel cargado como mínimo 1.
static func Normalizar(data: GameDataSaved) -> GameDataSaved:
	if data.levelStatusArray == null or data.levelStatusArray.size() < NumeroDeSlots:
		var completo: Array = []
		completo.resize(NumeroDeSlots)
		if data.levelStatusArray != null:
			for i in data.levelStatusArray.size():
				completo[i] = data.levelStatusArray[i]
		data.levelStatusArray = completo
	if data.lastLevelLoaded < 1:
		data.lastLevelLoaded = 1
	return data


## Número del primer nivel que aún no ha sido completado (-1 si están todos completados).
func primerNivelNoCompletado() -> int:
	var levelStatusArray: Array = CargarProgresoDeNiveles().levelStatusArray
	var nivel := -1 # valor de control de nivel no encontrado
	for i in GameManager.nivelMax:
		# en el array el nivel 1 está en el índice 0; un nivel sin entrada (null) o con un estado distinto de
		# Resolved no está completado
		if levelStatusArray[i] == null or levelStatusArray[i].levelState != LevelManager.LevelResolution.Resolved:
			nivel = i + 1
			break
	return nivel


func numeroDeNivelesCompletados() -> int:
	var numeroNivelesCompletados := 0
	var levelStatusArray: Array = CargarProgresoDeNiveles().levelStatusArray
	for i in GameManager.nivelMax:
		if levelStatusArray[i] != null and levelStatusArray[i].levelState == LevelManager.LevelResolution.Resolved:
			numeroNivelesCompletados += 1
	return numeroNivelesCompletados


## Ruta del nivel de usuario U{n}.csv en la carpeta de datos del port (design formato-niveles D5).
## Si el port no lo tiene y la carpeta de la versión Unity sí, antes lo copia (sin modificar el original),
## también si está vacío: en Unity un U{n}.csv vacío existe y se abre como nivel vacío sin error.
## El guardado no la necesita para importar: usa la ruta y sobrescribe.
func RutaNivelDeUsuario(n: int) -> String:
	var ruta := carpetaDatos.path_join("U%d.csv" % n)
	if not FileAccess.file_exists(ruta):
		ImportarNivelDeUsuarioDeUnity(n)
	return ruta


## Si existe el U{n}.csv de la versión Unity, lo copia a la carpeta del port. Devuelve true si se ha importado.
func ImportarNivelDeUsuarioDeUnity(n: int) -> bool:
	if carpetaUnity == "":
		return false
	var nombre := "U%d.csv" % n
	var origen := carpetaUnity.path_join(nombre)
	if not FileAccess.file_exists(origen):
		return false
	var bytes := FileAccess.get_file_as_bytes(origen)
	if bytes.is_empty() and FileAccess.get_open_error() != OK:
		push_warning("PersistenceManager: no se pudo leer el nivel de usuario de la versión Unity en %s" % origen)
		return false
	if _escribirAtomico(bytes, carpetaDatos.path_join(nombre)):
		print("PersistenceManager: nivel de usuario importado de la versión Unity (%s)" % origen)
		return true
	return false


## Último nivel cargado según el fichero de progreso.
func ultimoNivelCargado() -> int:
	return CargarProgresoDeNiveles().lastLevelLoaded
