## Textos (spec localization).
## Uso: godot --headless --path . --script res://tests/test_i18n.gd
extends SceneTree

const IDIOMAS := ["en", "es", "fr", "it", "pt"]
const CARPETA_TEST := "user://tests/i18n"
const PREFS_TEST := "user://tests/i18n/PlayerPrefs.cfg"
var _fallos := 0


func _init() -> void:
	var carpeta_real := I18n.carpeta
	DirAccess.make_dir_recursive_absolute(CARPETA_TEST)
	DirAccess.remove_absolute(PREFS_TEST)
	PlayerPrefs.Recargar(PREFS_TEST)

	# Formato (fichero de prueba con BOM, CRLF, comentario, "=" en el valor, espacios y \n)
	_escribir(CARPETA_TEST.path_join("en.txt"), "\ufeffA.b.Text.uno=Uno\r\n# A.b.Text.comentado=no\r\nlinea sin igual\r\nMain.Ayuda.Text.formula=a=b\r\nA.b.Text.varias=Pulsa Enter\\npara continuar\nA.b.Text.espacios= con espacios \r\nA.b.Text.vacio=\n")
	_escribir(CARPETA_TEST.path_join("es.txt"), "A.b.Text.uno=Uno es\n")
	_escribir(CARPETA_TEST.path_join("fr.txt"), "A.b.Text.uno=Un\n")
	I18n.carpeta = CARPETA_TEST
	I18n.idiomaDelSistemaForzado = "en"
	I18n.LoadLanguage()
	_igual(I18n.Fields.get("A.b.Text.uno"), "Uno", "BOM no forma parte de la primera clave")
	_igual(I18n.Fields.has("# A.b.Text.comentado"), false, "comentario ignorado")
	_igual(I18n.Fields.get("Main.Ayuda.Text.formula"), "a=b", "separa en el primer =")
	_igual(I18n.Fields.get("A.b.Text.varias"), "Pulsa Enter\npara continuar", "\\n es salto de línea")
	_igual(I18n.Fields.get("A.b.Text.espacios"), " con espacios ", "sin recortar espacios")
	_igual(I18n.Fields.get("A.b.Text.vacio"), "", "valor vacío")
	_igual(I18n.Fields.size(), 5, "número de textos (CRLF y LF)")
	_comprobar(not I18n.Fields.get("A.b.Text.espacios", "").contains("\r"), "sin \\r al final")

	# Elección del idioma
	I18n.idiomaDelSistemaForzado = "de"
	I18n.LoadLanguage()
	_igual(I18n.Fields.get("A.b.Text.uno"), "Uno", "sistema en alemán: inglés")
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()
	_igual(I18n.Fields.get("A.b.Text.uno"), "Uno es", "sistema en castellano")
	_igual(I18n.Fields.size(), 1, "recargar sustituye todos los textos")
	_igual(I18n.GetLanguage(), "es", "GetLanguage")
	PlayerPrefs.SetString("Language", "fr")
	I18n.LoadLanguage()
	_igual(I18n.Fields.get("A.b.Text.uno"), "Un", "preferencia guardada sobre el sistema")
	PlayerPrefs.SetString("Language", "xx")
	I18n.LoadLanguage()
	_igual(I18n.Fields.get("A.b.Text.uno"), "Uno", "preferencia sin fichero: inglés")
	PlayerPrefs.DeleteKey("Language")
	for par in [["be", "BY"], ["he", "IW"], ["id", "IN"], ["sr", "SH"], ["nb", "NO"], ["zh", "ZH"], ["eo", "EN"]]:
		I18n.idiomaDelSistemaForzado = par[0]
		_igual(I18n.Get2LetterISOCodeFromSystemLanguage(), par[1], "código de " + par[0])

	# Ficheros reales: mismas claves en los cinco y ninguna repetida
	I18n.carpeta = carpeta_real
	I18n.idiomaDelSistemaForzado = ""
	var claves_en: Array = []
	for idioma in IDIOMAS:
		var claves := _claves(carpeta_real.path_join(idioma + ".txt"))
		var repetidas := {}
		var vistas := {}
		for c in claves:
			if vistas.has(c):
				repetidas[c] = true
			vistas[c] = true
		_comprobar(repetidas.is_empty(), "%s.txt sin claves repetidas: %s" % [idioma, repetidas.keys()])
		if idioma == "en":
			claves_en = vistas.keys()
		else:
			var faltan := claves_en.filter(func(c): return not vistas.has(c))
			var sobran := vistas.keys().filter(func(c): return not claves_en.has(c))
			_comprobar(faltan.is_empty() and sobran.is_empty(), "%s.txt mismas claves que en.txt (faltan %s, sobran %s)" % [idioma, faltan, sobran])
		PlayerPrefs.SetString("Language", idioma)
		I18n.LoadLanguage()
		_igual(I18n.Fields.size(), vistas.size(), "%s.txt cargado entero" % idioma)
	print("claves por idioma: %d" % claves_en.size())

	DirAccess.remove_absolute(PREFS_TEST)
	for nombre in DirAccess.get_files_at(CARPETA_TEST):
		DirAccess.remove_absolute(CARPETA_TEST.path_join(nombre))
	PlayerPrefs.Recargar("user://PlayerPrefs.cfg")
	print("test_i18n: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


## Claves en el orden del fichero, con la misma regla que I18n.LoadLanguage.
func _claves(ruta: String) -> Array:
	var r: Array = []
	for line in FileAccess.get_file_as_string(ruta).trim_prefix("\ufeff").replace("\r\n", "\n").split("\n"):
		if line.find("=") >= 0 and not line.begins_with("#"):
			r.append(line.substr(0, line.find("=")))
	return r


func _escribir(ruta: String, texto: String) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(texto)
	f.close()


func _igual(valor: Variant, esperado: Variant, texto: String) -> void:
	_comprobar(valor == esperado, "%s = %s (esperado %s)" % [texto, var_to_str(valor), var_to_str(esperado)])


func _comprobar(ok: bool, texto: String) -> void:
	if not ok:
		_fallos += 1
		printerr("FALLO ", texto)
