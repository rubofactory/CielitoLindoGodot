## Sustituto de PlayerPrefs de Unity (design D5): mismos métodos y valores por defecto, guardado en
## user://PlayerPrefs.cfg. Escribe en cada Set* (Unity guarda al salir o con Save).
## Claves del original: "Language", "CurrentUserLevel", "ResolutionScaleIndex".
class_name PlayerPrefs
extends RefCounted

const SECCION: String = "PlayerPrefs"

static var ruta: String = "user://PlayerPrefs.cfg"
static var _cfg: ConfigFile


static func _datos() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		var err := _cfg.load(ruta)
		if err != OK and err != ERR_FILE_NOT_FOUND:
			push_warning("PlayerPrefs: no se pudo leer %s (%s); se empieza vacío" % [ruta, error_string(err)])
	return _cfg


## Vuelve a leer el fichero (y permite cambiar la ruta en las pruebas).
static func Recargar(nueva_ruta: String = "") -> void:
	if nueva_ruta != "":
		ruta = nueva_ruta
	_cfg = null


static func HasKey(clave: String) -> bool:
	return _datos().has_section_key(SECCION, clave)


static func GetInt(clave: String, defecto: int = 0) -> int:
	var v: Variant = _datos().get_value(SECCION, clave, defecto)
	return int(v) if v is int or v is float else defecto


static func SetInt(clave: String, valor: int) -> void:
	_datos().set_value(SECCION, clave, valor)
	Save()


static func GetFloat(clave: String, defecto: float = 0.0) -> float:
	var v: Variant = _datos().get_value(SECCION, clave, defecto)
	return float(v) if v is int or v is float else defecto


static func SetFloat(clave: String, valor: float) -> void:
	_datos().set_value(SECCION, clave, valor)
	Save()


static func GetString(clave: String, defecto: String = "") -> String:
	var v: Variant = _datos().get_value(SECCION, clave, defecto)
	return v if v is String else defecto


static func SetString(clave: String, valor: String) -> void:
	_datos().set_value(SECCION, clave, valor)
	Save()


static func DeleteKey(clave: String) -> void:
	if HasKey(clave):
		_datos().erase_section_key(SECCION, clave)
		Save()


static func Save() -> void:
	var err := _datos().save(ruta)
	if err != OK:
		push_warning("PlayerPrefs: no se pudo guardar %s (%s)" % [ruta, error_string(err)])
