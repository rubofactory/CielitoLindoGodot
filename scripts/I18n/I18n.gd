## Port de I18n.cs (Daniel Erdmann): textos del juego en el idioma activo.
## Uso, como en C#: I18n.Fields["Title.Menu.Text.start"]
## Ficheros en res://assets/Resources/I18n/<idioma>.txt (en.txt, es.txt, fr.txt, it.txt, pt.txt).
## Formato: clave=valor por línea; '#' al principio comenta; \n en el valor es un salto de línea.
## El idioma de respaldo es "en".
class_name I18n
extends RefCounted

## Textos. Uso: Fields[clave]
static var Fields: Dictionary = {}

## Carpeta de los ficheros (equivale a Resources/I18n). Las pruebas la cambian.
static var carpeta: String = "res://assets/Resources/I18n"

## Si no está vacío, sustituye al idioma del sistema (código ISO 639, p. ej. "de"). Solo para pruebas.
static var idiomaDelSistemaForzado: String = ""


## Constructor estático de C#: carga los textos al usar la clase por primera vez.
static func _static_init() -> void:
	LoadLanguage()


## Carga los textos del idioma guardado como preferencia o, si no hay, del idioma del sistema.
static func LoadLanguage() -> void:
	Fields.clear()
	var lang := Get2LetterISOCodeFromSystemLanguage().to_lower()

	if PlayerPrefs.HasKey("Language"):
		lang = PlayerPrefs.GetString("Language")

	# Resources.Load no distingue mayúsculas y el menú de idioma guarda "ES", "FR"...; en Godot las rutas sí las
	# distinguen (Linux y el .pck exportado): se busca el fichero en minúsculas, como se llaman
	var ruta := carpeta.path_join(lang.to_lower() + ".txt")
	if not FileAccess.file_exists(ruta):
		ruta = carpeta.path_join("en.txt")
	if not FileAccess.file_exists(ruta):
		push_error("File not found for I18n: %s/%s.txt" % [carpeta, lang])
		return
	var allTexts := FileAccess.get_file_as_string(ruta)
	# TextAsset.text no incluye la marca BOM. Se mira el código del carácter: en la exportación los scripts van
	# en binario y el literal "\ufeff" llega vacío, así que begins_with quitaría la primera letra
	if not allTexts.is_empty() and allTexts.unicode_at(0) == 0xFEFF:
		allTexts = allTexts.substr(1)

	var lines := allTexts.replace("\r\n", "\n").split("\n")
	for line in lines:
		var igual := line.find("=")
		if igual >= 0 and not line.begins_with("#"):
			var key := line.substr(0, igual)
			# En C# se sustituye por Environment.NewLine ("\r\n" en Windows); en Godot el salto es "\n".
			var value := line.substr(igual + 1).replace("\\n", "\n")
			if Fields.has(key):
				# Dictionary.Add de C# lanza una excepción con una clave repetida; aquí se avisa y se mantiene la primera.
				push_error("I18n: clave repetida '%s' en %s" % [key, ruta])
				continue
			Fields[key] = value


## Idioma del sistema en minúsculas (como el original, no tiene en cuenta la preferencia guardada).
static func GetLanguage() -> String:
	return Get2LetterISOCodeFromSystemLanguage().to_lower()


## Equivale a convertir Application.systemLanguage a código de 2 letras: mismos idiomas y mismos códigos
## que el original (BY, IW, IN, SH...). Un idioma que Unity no conoce da "EN" (SystemLanguage.Unknown).
static func Get2LetterISOCodeFromSystemLanguage() -> String:
	var idioma := idiomaDelSistemaForzado if idiomaDelSistemaForzado != "" else OS.get_locale_language()
	match idioma.to_lower():
		"af": return "AF"
		"ar": return "AR"
		"eu": return "EU"
		"be": return "BY"
		"bg": return "BG"
		"ca": return "CA"
		"zh": return "ZH"
		"cs": return "CS"
		"da": return "DA"
		"nl": return "NL"
		"en": return "EN"
		"et": return "ET"
		"fo": return "FO"
		"fi": return "FI"
		"fr": return "FR"
		"de": return "DE"
		"el": return "EL"
		"he", "iw": return "IW"
		"hu": return "HU"
		"is": return "IS"
		"id", "in": return "IN"
		"it": return "IT"
		"ja": return "JA"
		"ko": return "KO"
		"lv": return "LV"
		"lt": return "LT"
		"no", "nb", "nn": return "NO"
		"pl": return "PL"
		"pt": return "PT"
		"ro": return "RO"
		"ru": return "RU"
		"sh", "sr", "hr", "bs": return "SH"
		"sk": return "SK"
		"sl": return "SL"
		"es": return "ES"
		"sv": return "SV"
		"th": return "TH"
		"tr": return "TR"
		"uk": return "UK"
		"vi": return "VI"
	return "EN"
