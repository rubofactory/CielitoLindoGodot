## Port de BuildWindows.cs (Assets/Scripts/Editor): exporta las versiones Full y Lite de Windows x86 (32 bits) y
## Linux x86_64 de CielitoLindo sin tocar opciones a mano (design D4 de licencia-y-export).
##
## godot --headless --path . --script res://tools/exportar.gd -- <orden> [opciones]
##   release-todo                                    Release nuevo de Windows y Linux, Full y Lite (ReleaseTodo)
##   release <windows|linux> [full|lite]             Release nuevo de una plataforma; sin variante, las dos
##                                                   (ReleaseFullYLite, ReleaseLinuxFullYLite)
##   release <windows|linux> <full|lite> --misma-version
##                                                   Rehace un build con la versión actual si es de hoy, o con la
##                                                   de hoy si no (ReleaseFull, ReleaseLite, ReleaseLinux*)
##   pruebas <windows|linux> <full|lite> [--ejecutar]
##                                                   Build de depuración (Development Build de Unity: activa
##                                                   GameManager.debugMode); --ejecutar lo arranca (solo Windows)
##
## Los builds de release salen en ../@Builds/BuildsPC/CielitoLindoGodotPC{versión} (y CielitoLindoGodotPCLite,
## con el sufijo Linux en los de Linux), con la versión 1.YY.MM.DD del día. Los de pruebas, en
## ../@Builds/BuildsPC/Pruebas. La Lite se diferencia por la etiqueta cielito_lite de sus presets (el define
## CIELITO_LITE de Unity), así que el proyecto no cambia entre variantes. La versión se guarda en
## application/config/version de project.godot (bundleVersion en Unity); export_presets.cfg queda como estaba.
## Si algo falla, escribe el error y sale con código 1.
extends SceneTree

const RUTA_PROYECTO := "res://project.godot"
const RUTA_PRESETS := "res://export_presets.cfg"
const RUTA_FPS := "res://scripts/FPSLimitter.gd"
const RUTA_AUDIO := "res://scenes/autoload/AudioManager.tscn"
## Relativa a la carpeta del proyecto
const CARPETA_SALIDA := "../@Builds/BuildsPC"

## Lo que cambia entre la versión completa y la Lite. El nombre de producto («CielitoLindo Lite») y la carpeta de
## datos de la Lite los ponen los overrides cielito_lite de project.godot (design D2).
const VARIANTES := {
	"full": {"nombre": "Full", "lite": false, "prefijoCarpeta": "CielitoLindoGodotPC", "ejecutable": "CielitoLindo"},
	"lite": {"nombre": "Lite", "lite": true, "prefijoCarpeta": "CielitoLindoGodotPCLite", "ejecutable": "CielitoLindoLite"},
}

## Lo que cambia entre Windows y Linux
const PLATAFORMAS := {
	"windows": {"nombre": "Windows x86", "preset": "Windows", "sufijoCarpeta": "", "extension": ".exe", "puedeEjecutar": true,
		"plantillas": ["windows_release_x86_32.exe", "windows_debug_x86_32.exe"]},
	"linux": {"nombre": "Linux x86_64", "preset": "Linux", "sufijoCarpeta": "Linux", "extension": ".x86_64", "puedeEjecutar": false,
		"plantillas": ["linux_release.x86_64", "linux_debug.x86_64"]},
}

## Error de la última CalculaVersion que no ha podido dar versión
static var errorVersion: String = ""


func _initialize() -> void:
	var codigo := Ejecuta(OS.get_cmdline_user_args())
	quit(codigo)


# ---------------------------------------------------------------- Órdenes

## Interpreta la orden y lanza el build. Devuelve el código de salida (0 bien, 1 error), como
## EditorApplication.Exit(1) en batchmode.
func Ejecuta(args: PackedStringArray) -> int:
	var o := InterpretaOrden(args)
	if o.error != "":
		return _falla(o.error)
	if o.orden == "pruebas":
		return BuildPruebas(o.plataformas[0], o.variantes[0], o.ejecutar)
	return BuildRelease(o.plataformas, o.variantes, o.nuevoRelease)


## Convierte los argumentos en {orden, plataformas, variantes, nuevoRelease, ejecutar, error}; error es "" si la
## orden es válida.
static func InterpretaOrden(args: PackedStringArray) -> Dictionary:
	var o := {"orden": args[0] if args.size() > 0 else "", "plataformas": [], "variantes": [], "nuevoRelease": true,
		"ejecutar": false, "error": ""}
	var opciones: Array = []
	for a in args.slice(1):
		if a.begins_with("--"):
			opciones.append(a)
		elif PLATAFORMAS.has(a) and not o.plataformas.has(a):
			o.plataformas.append(a)
		elif VARIANTES.has(a) and not o.variantes.has(a):
			o.variantes.append(a)
		else:
			o.error = "Argumento desconocido o repetido: %s" % a
			return o
	match o.orden:
		"release-todo":
			if not o.plataformas.is_empty() or not o.variantes.is_empty() or not opciones.is_empty():
				o.error = "release-todo no lleva más argumentos."
			o.plataformas = ["windows", "linux"]
			o.variantes = ["full", "lite"]
		"release":
			var misma := opciones.has("--misma-version")
			opciones.erase("--misma-version")
			if o.plataformas.size() != 1:
				o.error = "release necesita una plataforma: windows o linux."
			elif not opciones.is_empty():
				o.error = "Opción desconocida para release: %s" % opciones[0]
			elif misma and o.variantes.size() != 1:
				o.error = "--misma-version rehace un solo build: indica full o lite."
			if o.variantes.is_empty():
				o.variantes = ["full", "lite"]
			o.nuevoRelease = not misma
		"pruebas":
			o.ejecutar = opciones.has("--ejecutar")
			opciones.erase("--ejecutar")
			if o.plataformas.size() != 1 or o.variantes.size() != 1:
				o.error = "pruebas necesita una plataforma (windows o linux) y una variante (full o lite)."
			elif not opciones.is_empty():
				o.error = "Opción desconocida para pruebas: %s" % opciones[0]
		_:
			o.error = "Orden desconocida «%s». Usa release-todo, release o pruebas (mira la cabecera de tools/exportar.gd)." % o.orden
	return o


# ---------------------------------------------------------------- Builds

## Release: comprueba la configuración, calcula la versión y exporta las variantes con ella. Si algo falla no se
## gasta la versión; export_presets.cfg queda siempre como estaba.
func BuildRelease(plataformas: Array, variantes: Array, nuevoRelease: bool) -> int:
	var c := ClasificaComprobaciones(true, RUTA_FPS, RUTA_AUDIO, CarpetaPlantillas(), _plantillasDe(plataformas))
	if not c.errores.is_empty():
		return _falla("No se puede hacer el build de release:\n- " + "\n- ".join(c.errores))

	var rutaProyecto := ProjectSettings.globalize_path(RUTA_PROYECTO)
	var rutaPresets := ProjectSettings.globalize_path(RUTA_PRESETS)
	var textoProyecto := FileAccess.get_file_as_string(rutaProyecto)
	var textoPresets := FileAccess.get_file_as_string(rutaPresets)
	var versionAnterior := LeeVersion(textoProyecto)
	var version := CalculaVersion(versionAnterior, nuevoRelease, VersionDeHoy(Time.get_datetime_dict_from_system()))
	if version == "":
		return _falla(errorVersion)

	var correcto := false
	var ficheros: Array = []
	var error := ""
	_escribe(rutaProyecto, PonVersion(textoProyecto, version))
	_escribe(rutaPresets, PonVersionEnPresets(textoPresets, version))
	for p in plataformas:
		for v in variantes:
			var ruta := CarpetaSalida().path_join(VARIANTES[v].prefijoCarpeta + PLATAFORMAS[p].sufijoCarpeta + version) \
				.path_join(VARIANTES[v].ejecutable + PLATAFORMAS[p].extension)
			error = Build(p, v, ruta, false)
			if error != "":
				break
			ficheros.append(ruta)
		if error != "":
			break
	correcto = error == ""
	_escribe(rutaPresets, textoPresets)
	if not correcto:
		_escribe(rutaProyecto, textoProyecto) # si algo falla no se gasta la versión
		return _falla(error)
	print("[exportar] Release %s generada:\n%s" % [version, "\n".join(ficheros)])
	return 0


## Pruebas: build de depuración con fecha y hora en la carpeta. Las comprobaciones solo avisan (puede que se quiera
## probar justo con otro timeScale); las plantillas que faltan sí son error.
func BuildPruebas(plataforma: String, variante: String, ejecutar: bool) -> int:
	var c := ClasificaComprobaciones(false, RUTA_FPS, RUTA_AUDIO, CarpetaPlantillas(), _plantillasDe([plataforma]))
	if not c.errores.is_empty():
		return _falla("No se puede hacer el build de pruebas:\n- " + "\n- ".join(c.errores))
	for aviso in c.avisos:
		push_warning("[exportar] Aviso (build de pruebas): " + aviso)

	var ahora := Time.get_datetime_dict_from_system()
	var sello := "%02d%02d%02d_%02d%02d" % [ahora.year % 100, ahora.month, ahora.day, ahora.hour, ahora.minute]
	var ruta := CarpetaSalida().path_join("Pruebas") \
		.path_join("%s%s_%s" % [VARIANTES[variante].prefijoCarpeta, PLATAFORMAS[plataforma].sufijoCarpeta, sello]) \
		.path_join(VARIANTES[variante].ejecutable + PLATAFORMAS[plataforma].extension)
	var error := Build(plataforma, variante, ruta, true)
	if error != "":
		return _falla(error)
	ejecutar = ejecutar and PLATAFORMAS[plataforma].puedeEjecutar
	if ejecutar:
		OS.create_process(ruta, [])
	print("[exportar] Build de pruebas (%s %s) generado:\n%s%s" % [PLATAFORMAS[plataforma].nombre,
		VARIANTES[variante].nombre, ruta, "\nArrancado." if ejecutar else ""])
	return 0


## Exporta el preset «<Plataforma> <Variante>» en ruta con otra instancia de Godot. Devuelve "" o el error.
func Build(plataforma: String, variante: String, ruta: String, depuracion: bool) -> String:
	var preset: String = PLATAFORMAS[plataforma].preset + " " + VARIANTES[variante].nombre
	DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
	if FileAccess.file_exists(ruta):
		DirAccess.remove_absolute(ruta)
	print("[exportar] Construyendo %s %s (preset «%s») en %s" % [PLATAFORMAS[plataforma].nombre,
		VARIANTES[variante].nombre, preset, ruta])
	var salida: Array = []
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--export-debug" if depuracion else "--export-release", preset, ruta]
	var codigo := OS.execute(OS.get_executable_path(), args, salida, true)
	if codigo != 0 or not FileAccess.file_exists(ruta):
		return "El build %s %s ha terminado con código %d.\n%s" % [PLATAFORMAS[plataforma].nombre,
			VARIANTES[variante].nombre, codigo, "".join(salida)]
	var mb := FileAccess.open(ruta, FileAccess.READ).get_length() / (1024.0 * 1024.0)
	print("[exportar] %s %s correcto: %.1f MB" % [PLATAFORMAS[plataforma].nombre, VARIANTES[variante].nombre, mb])
	return ""


# ---------------------------------------------------------------- Versión

## Versión del primer release del día: 1.YY.MM.DD.
static func VersionDeHoy(fecha: Dictionary) -> String:
	return "1.%02d.%02d.%02d" % [fecha.year % 100, fecha.month, fecha.day]


## Calcula la versión del release: la de hoy y, si ese día ya hubo un release, una letra pegada que sigue a la
## anterior (1.26.12.10, 1.26.12.10b, 1.26.12.10c...). Al rehacer un build del mismo día (nuevoRelease false) se
## mantiene la anterior. Devuelve "" (con errorVersion) si ya no quedan letras.
static func CalculaVersion(versionAnterior: String, nuevoRelease: bool, hoy: String) -> String:
	errorVersion = ""
	var mismoDia := RegEx.create_from_string("^" + hoy.replace(".", "\\.") + "([b-z]?)$").search(versionAnterior)
	if mismoDia == null:
		return hoy # primer release del día
	if not nuevoRelease:
		return versionAnterior
	var letra := mismoDia.get_string(1)
	if letra == "":
		return hoy + "b"
	if letra == "z":
		errorVersion = "Ya hay un release %s hoy y no quedan letras para otro." % versionAnterior
		return ""
	return hoy + String.chr(letra.unicode_at(0) + 1)


## Versión de application/config/version en el texto de project.godot ("" si no hay).
static func LeeVersion(textoProyecto: String) -> String:
	var m := RegEx.create_from_string('(?m)^config/version="([^"]*)"').search(_seccion(textoProyecto, "application"))
	return m.get_string(1) if m != null else ""


## Texto de project.godot con la versión cambiada; solo cambia esa línea (ProjectSettings.save() reescribiría todo).
static func PonVersion(textoProyecto: String, version: String) -> String:
	var re := RegEx.create_from_string('(?m)^config/version="[^"]*"')
	var inicio := textoProyecto.find("[application]")
	var m := re.search(textoProyecto, inicio)
	if inicio < 0 or m == null:
		return textoProyecto
	return textoProyecto.substr(0, m.get_start()) + 'config/version="%s"' % version + textoProyecto.substr(m.get_end())


## Texto de export_presets.cfg con las versiones de Windows: file_version tiene que ser numérico (1.YY.MM.DD, sin
## la letra) y product_version lleva la versión completa.
static func PonVersionEnPresets(textoPresets: String, version: String) -> String:
	var numerica := RegEx.create_from_string("[a-z]$").sub(version, "")
	var t := RegEx.create_from_string('(?m)^application/file_version="[^"]*"').sub(textoPresets,
		'application/file_version="%s"' % numerica, true)
	return RegEx.create_from_string('(?m)^application/product_version="[^"]*"').sub(t,
		'application/product_version="%s"' % version, true)


# ---------------------------------------------------------------- Comprobaciones

## GameManager en PC, FPSLimitter sin ajustes de prueba, clips del AudioManager y plantillas de exportación
## (ComprobacionesConfiguracion del original más las plantillas, que son del port).
static func ComprobacionesConfiguracion(rutaFps: String, rutaAudio: String, carpetaPlantillas: String, plantillas: Array) -> Array[String]:
	var errores: Array[String] = []
	if GameManager.gamePlatform != GameManager.GamePlatform.PC:
		errores.append("GameManager.gamePlatform es %s; tiene que ser PC." % GameManager.GamePlatform.keys()[GameManager.gamePlatform])

	var fps: Script = load(rutaFps) if ResourceLoader.exists(rutaFps) else null
	if fps == null:
		errores.append("No encuentro el script %s." % rutaFps)
	else:
		if fps.get_property_default_value("tweakEnabled") != false:
			errores.append("FPSLimitter: tweakEnabled = %s, tiene que ser false." % fps.get_property_default_value("tweakEnabled"))
		if fps.get_property_default_value("timeScale") != 1.0:
			errores.append("FPSLimitter: timeScale = %s, tiene que ser 1." % fps.get_property_default_value("timeScale"))

	var escena: PackedScene = load(rutaAudio) if ResourceLoader.exists(rutaAudio) else null
	if escena == null:
		errores.append("No encuentro el AudioManager en %s." % rutaAudio)
	else:
		var audio := escena.instantiate()
		errores.append_array(CompruebaClips(audio))
		audio.free()

	errores.append_array(ComprobacionPlantillas(carpetaPlantillas, plantillas))
	return errores


## Reparte las comprobaciones en {errores, avisos}: en un release todo es error; en un build de pruebas solo las
## plantillas que faltan, y el resto son avisos.
static func ClasificaComprobaciones(release: bool, rutaFps: String, rutaAudio: String, carpetaPlantillas: String, plantillas: Array) -> Dictionary:
	if release:
		return {"errores": ComprobacionesConfiguracion(rutaFps, rutaAudio, carpetaPlantillas, plantillas), "avisos": []}
	return {"errores": ComprobacionPlantillas(carpetaPlantillas, plantillas),
		"avisos": ComprobacionesConfiguracion(rutaFps, rutaAudio, carpetaPlantillas, [])}


## Campos AudioStream o Array[AudioStream] exportados del AudioManager que estén vacíos o con huecos.
static func CompruebaClips(audio: Node) -> Array[String]:
	var errores: Array[String] = []
	for p in audio.get_property_list():
		if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or not (p.usage & PROPERTY_USAGE_STORAGE):
			continue
		var valor = audio.get(p.name)
		if p.type == TYPE_OBJECT and p.hint_string == "AudioStream":
			if valor == null:
				errores.append("AudioManager: falta el clip %s." % p.name)
		elif p.type == TYPE_ARRAY and String(p.hint_string).ends_with("AudioStream"):
			if valor.is_empty():
				errores.append("AudioManager: la lista %s está vacía." % p.name)
			elif valor.has(null):
				errores.append("AudioManager: la lista %s tiene huecos sin clip." % p.name)
	return errores


## Plantillas de exportación que faltan en la carpeta.
static func ComprobacionPlantillas(carpeta: String, plantillas: Array) -> Array[String]:
	var errores: Array[String] = []
	for f in plantillas:
		if not FileAccess.file_exists(carpeta.path_join(f)):
			errores.append("Falta la plantilla de exportación %s en %s (Editor > Gestionar plantillas de exportación)." % [f, carpeta])
	return errores


# ---------------------------------------------------------------- Utilidades

## Carpeta de las plantillas de exportación de esta versión de Godot, la de datos del editor en el sistema donde se
## exporta: %APPDATA%/Godot en Windows, ~/.local/share/godot en Linux (en minúsculas) y
## ~/Library/Application Support/Godot en macOS; p. ej. %APPDATA%/Godot/export_templates/4.8.stable.
static func CarpetaPlantillas(linux := OS.has_feature("linux")) -> String:
	var v := Engine.get_version_info()
	var nombre := "%d.%d" % [v.major, v.minor] + (".%d" % v.patch if v.patch > 0 else "") + "." + String(v.status)
	return OS.get_data_dir().path_join("godot" if linux else "Godot").path_join("export_templates").path_join(nombre)


static func CarpetaSalida() -> String:
	return ProjectSettings.globalize_path("res://").path_join(CARPETA_SALIDA).simplify_path()


static func _plantillasDe(plataformas: Array) -> Array:
	var r: Array = []
	for p in plataformas:
		r.append_array(PLATAFORMAS[p].plantillas)
	return r


## Texto de una sección de un fichero de configuración, hasta la siguiente sección.
static func _seccion(texto: String, nombre: String) -> String:
	var inicio := texto.find("[" + nombre + "]")
	if inicio < 0:
		return ""
	var fin := texto.find("\n[", inicio + 1)
	return texto.substr(inicio, (fin - inicio) if fin >= 0 else -1)


static func _escribe(ruta: String, texto: String) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(texto)
	f.close()


func _falla(mensaje: String) -> int:
	push_error("[exportar] " + mensaje)
	return 1
