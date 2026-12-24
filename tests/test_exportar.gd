## Exportación (licencia-y-export 2.3 y 3.2; spec game-license):
## - los cuatro presets de export_presets.cfg: plataforma, arquitectura, etiqueta cielito_lite solo en la Lite,
##   filtros de los .txt y .csv;
## - los overrides de la Lite, el icono y la pantalla de arranque de project.godot;
## - tools/exportar.gd: la orden, CalculaVersion, las comprobaciones (con dobles en user://) y la escritura de la versión,
##   que no cambia nada más de project.godot ni de export_presets.cfg.
## No exporta nada (eso lo verifican las tareas 4.x).
## godot --headless --path . --script res://tests/test_exportar.gd
extends SceneTree

const Exportar := preload("res://tools/exportar.gd")
const CARPETA := "user://tests/exportar"

var fallos := 0


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(CARPETA)
	_presets()
	_proyecto()
	_orden()
	_version()
	_escrituraDeVersion()
	_comprobaciones()
	_sinLiteralesBOM()
	print("test_exportar: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Presets y proyecto ---

func _presets() -> void:
	var cfg := ConfigFile.new()
	comprueba(cfg.load("res://export_presets.cfg") == OK, "export_presets.cfg se carga")
	var esperados := {
		"Windows Full": ["Windows Desktop", "x86_32", ""],
		"Windows Lite": ["Windows Desktop", "x86_32", "cielito_lite"],
		"Linux Full": ["Linux", "x86_64", ""],
		"Linux Lite": ["Linux", "x86_64", "cielito_lite"],
	}
	var vistos := {}
	for s in cfg.get_sections():
		if s.ends_with(".options"):
			continue
		var nombre: String = cfg.get_value(s, "name")
		vistos[nombre] = true
		if not esperados.has(nombre):
			comprueba(false, "preset inesperado %s" % nombre)
			continue
		var e: Array = esperados[nombre]
		comprueba(cfg.get_value(s, "platform") == e[0], "%s: plataforma %s" % [nombre, e[0]])
		comprueba(cfg.get_value(s + ".options", "binary_format/architecture") == e[1], "%s: arquitectura %s" % [nombre, e[1]])
		comprueba(cfg.get_value(s, "custom_features") == e[2], "%s: etiquetas «%s»" % [nombre, e[2]])
		comprueba(cfg.get_value(s + ".options", "binary_format/embed_pck") == true, "%s: pck incrustado" % nombre)
		comprueba(cfg.get_value(s, "export_path") == "", "%s: sin ruta (la pone exportar.gd)" % nombre)
		comprueba(cfg.get_value(s, "export_filter") == "all_resources", "%s: todos los recursos" % nombre)
		var incluye := _filtros(cfg.get_value(s, "include_filter"))
		var excluye := _filtros(cfg.get_value(s, "exclude_filter"))
		for f in _ficheros("res://assets/Resources/I18n", "txt") + _ficheros("res://assets/Resources", "csv"):
			comprueba(_casa(f, incluye), "%s incluye %s" % [nombre, f])
		for f in ["tests/test_exportar.gd", "tools/exportar.gd", ".port/notas.md", "openspec/config.yaml"]:
			comprueba(_casa(f, excluye), "%s excluye %s" % [nombre, f])
		if e[0] == "Windows Desktop":
			comprueba(cfg.get_value(s + ".options", "application/company_name") == "RuboFactory", "%s: empresa" % nombre)
			var producto := "CielitoLindo Lite" if e[2] != "" else "CielitoLindo"
			comprueba(cfg.get_value(s + ".options", "application/product_name") == producto, "%s: producto %s" % [nombre, producto])
			comprueba(cfg.get_value(s + ".options", "application/icon") == "", "%s: icono del proyecto" % nombre)
	comprueba(vistos.size() == 4 and esperados.keys().all(func(k): return vistos.has(k)), "hay cuatro presets")


func _proyecto() -> void:
	comprueba(ProjectSettings.get_setting("application/config/name") == "CielitoLindo", "nombre de la completa")
	comprueba(ProjectSettings.get_setting("application/config/name.cielito_lite") == "CielitoLindo Lite", "nombre de la Lite")
	comprueba(ProjectSettings.get_setting("application/config/custom_user_dir_name") == "RuboFactory/CielitoLindo",
		"carpeta de la completa")
	comprueba(ProjectSettings.get_setting("application/config/custom_user_dir_name.cielito_lite") == "RuboFactory/CielitoLindo Lite",
		"carpeta de la Lite")
	comprueba(ProjectSettings.get_setting("application/config/use_custom_user_dir") == true, "carpeta propia")
	comprueba(ProjectSettings.get_setting("application/config/icon") == "res://assets/Sprites/AppIcon/ICONO_Android.png", "icono")
	comprueba(ProjectSettings.get_setting("application/boot_splash/show_image") == false, "arranque sin imagen")
	var fondo: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	comprueba(fondo.is_equal_approx(Color(0.13725491, 0.12156863, 0.1254902, 1)), "fondo del arranque %s" % fondo)
	comprueba(not OS.has_feature("cielito_lite") and GameManager.gameLicense == GameManager.GameLicense.Pay,
		"sin la etiqueta la licencia es de pago")


# --- exportar.gd ---

func _orden() -> void:
	var o: Dictionary = Exportar.InterpretaOrden(PackedStringArray(["release-todo"]))
	comprueba(o.error == "" and o.plataformas == ["windows", "linux"] and o.variantes == ["full", "lite"] and o.nuevoRelease,
		"release-todo: las cuatro, release nuevo")
	o = Exportar.InterpretaOrden(PackedStringArray(["release", "linux"]))
	comprueba(o.error == "" and o.plataformas == ["linux"] and o.variantes == ["full", "lite"] and o.nuevoRelease,
		"release linux: Full y Lite")
	o = Exportar.InterpretaOrden(PackedStringArray(["release", "windows", "lite", "--misma-version"]))
	comprueba(o.error == "" and o.variantes == ["lite"] and not o.nuevoRelease, "release con la misma versión")
	o = Exportar.InterpretaOrden(PackedStringArray(["pruebas", "windows", "full", "--ejecutar"]))
	comprueba(o.error == "" and o.orden == "pruebas" and o.ejecutar, "pruebas y ejecutar")
	for malo in [[], ["otra"], ["release"], ["release", "windows", "--misma-version"], ["release-todo", "lite"],
			["pruebas", "windows"], ["pruebas", "linux", "lite", "--rapido"], ["release", "windows", "mac"],
			["release", "windows", "linux"], ["release", "windows", "windows"], ["pruebas", "linux", "lite", "lite"]]:
		o = Exportar.InterpretaOrden(PackedStringArray(malo))
		comprueba(o.error != "", "orden inválida %s" % [malo])


func _version() -> void:
	comprueba(Exportar.VersionDeHoy({"year": 2026, "month": 12, "day": 3}) == "1.26.12.03", "versión de hoy con ceros")
	var hoy := "1.26.12.23"
	comprueba(Exportar.CalculaVersion("", true, hoy) == hoy, "sin versión anterior")
	comprueba(Exportar.CalculaVersion("1.26.12.22", true, hoy) == hoy, "anterior de otro día")
	comprueba(Exportar.CalculaVersion("1.26.12.22c", false, hoy) == hoy, "rehacer con versión de otro día")
	comprueba(Exportar.CalculaVersion(hoy, true, hoy) == hoy + "b", "segundo release del día")
	comprueba(Exportar.CalculaVersion(hoy + "b", true, hoy) == hoy + "c", "tercer release del día")
	comprueba(Exportar.CalculaVersion(hoy + "y", true, hoy) == hoy + "z", "hasta la z")
	comprueba(Exportar.CalculaVersion(hoy + "z", true, hoy) == "" and Exportar.errorVersion != "", "después de z, error")
	comprueba(Exportar.CalculaVersion(hoy + "c", false, hoy) == hoy + "c", "rehacer con la misma versión")
	comprueba(Exportar.CalculaVersion(hoy, false, hoy) == hoy, "rehacer el primero del día")
	comprueba(Exportar.CalculaVersion("1.26.12.230", true, hoy) == hoy, "otra versión que empieza igual")
	comprueba(Exportar.CalculaVersion(hoy, true, hoy) != "" and Exportar.errorVersion == "", "el error se borra")


func _escrituraDeVersion() -> void:
	var proyecto := FileAccess.get_file_as_string("res://project.godot")
	var cambiado: String = Exportar.PonVersion(proyecto, "1.26.12.23b")
	comprueba(Exportar.LeeVersion(cambiado) == "1.26.12.23b", "la versión se lee después de escribirla")
	comprueba(Exportar.LeeVersion(proyecto) == ProjectSettings.get_setting("application/config/version"), "lee la versión actual")
	comprueba(_lineasDistintas(proyecto, cambiado) == ['config/version="1.26.12.23b"'], "project.godot solo cambia en la versión")
	comprueba(Exportar.PonVersion(cambiado, Exportar.LeeVersion(proyecto)) == proyecto, "se puede volver a la anterior")

	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	var conVersion: String = Exportar.PonVersionEnPresets(presets, "1.26.12.23b")
	var distintas := _lineasDistintas(presets, conVersion)
	comprueba(distintas.size() == 4 and distintas.count('application/file_version="1.26.12.23"') == 2
		and distintas.count('application/product_version="1.26.12.23b"') == 2,
		"presets: versión de fichero numérica y de producto completa en los dos de Windows %s" % [distintas])
	comprueba(_lineasDistintas(presets, Exportar.PonVersionEnPresets(presets, "1.26.12.23")).count('application/file_version="1.26.12.23"') == 2,
		"presets: versión sin letra")


func _comprobaciones() -> void:
	var fpsBien := _script("fps_bien", "extends Node\n@export var tweakEnabled: bool = false\n@export var timeScale: float = 1\n")
	var fpsTweak := _script("fps_tweak", "extends Node\n@export var tweakEnabled: bool = true\n@export var timeScale: float = 1\n")
	var fpsEscala := _script("fps_escala", "extends Node\n@export var tweakEnabled: bool = false\n@export var timeScale: float = 0.5\n")
	var clip := AudioStreamWAV.new()
	var audioBien := _audio("audio_bien", clip, [clip])
	var audioSinClip := _audio("audio_sin_clip", null, [clip])
	var audioListaVacia := _audio("audio_lista_vacia", clip, [])
	var audioHueco := _audio("audio_hueco", clip, [clip, null])
	var plantillas := CARPETA + "/plantillas"
	DirAccess.make_dir_recursive_absolute(plantillas)
	FileAccess.open(plantillas + "/a.exe", FileAccess.WRITE).close()

	comprueba(Exportar.ComprobacionesConfiguracion(fpsBien, audioBien, plantillas, ["a.exe"]).is_empty(), "todo bien, sin errores")
	_unError(Exportar.ComprobacionesConfiguracion(fpsTweak, audioBien, plantillas, []), "tweakEnabled")
	_unError(Exportar.ComprobacionesConfiguracion(fpsEscala, audioBien, plantillas, []), "timeScale")
	_unError(Exportar.ComprobacionesConfiguracion(fpsBien, audioSinClip, plantillas, []), "falta el clip logoClip")
	_unError(Exportar.ComprobacionesConfiguracion(fpsBien, audioListaVacia, plantillas, []), "musicClip está vacía")
	_unError(Exportar.ComprobacionesConfiguracion(fpsBien, audioHueco, plantillas, []), "musicClip tiene huecos")
	_unError(Exportar.ComprobacionesConfiguracion(fpsBien, audioBien, plantillas, ["a.exe", "b.x86_64"]), "b.x86_64")
	_unError(Exportar.ComprobacionesConfiguracion("res://no_existe.gd", audioBien, plantillas, []), "no_existe.gd")
	_unError(Exportar.ComprobacionesConfiguracion(fpsBien, "res://no_existe.tscn", plantillas, []), "no_existe.tscn")
	GameManager.gamePlatform = GameManager.GamePlatform.Mobile
	_unError(Exportar.ComprobacionesConfiguracion(fpsBien, audioBien, plantillas, []), "gamePlatform")
	GameManager.gamePlatform = GameManager.GamePlatform.PC

	# Release: todo es error; pruebas: solo las plantillas, lo demás son avisos
	var r: Dictionary = Exportar.ClasificaComprobaciones(true, fpsTweak, audioBien, plantillas, ["b.x86_64"])
	comprueba(r.errores.size() == 2 and r.avisos.is_empty(), "release: errores %s" % [r])
	r = Exportar.ClasificaComprobaciones(false, fpsTweak, audioBien, plantillas, ["b.x86_64"])
	comprueba(r.errores.size() == 1 and "b.x86_64" in r.errores[0] and r.avisos.size() == 1 and "tweakEnabled" in r.avisos[0],
		"pruebas: plantillas son error y el resto avisos %s" % [r])
	r = Exportar.ClasificaComprobaciones(false, fpsTweak, audioBien, plantillas, ["a.exe"])
	comprueba(r.errores.is_empty() and r.avisos.size() == 1, "pruebas con plantillas: solo avisos")

	# Los del proyecto: el FPSLimitter y el AudioManager de verdad no tienen ajustes de prueba
	comprueba(Exportar.ComprobacionesConfiguracion(Exportar.RUTA_FPS, Exportar.RUTA_AUDIO, plantillas, []).is_empty(),
		"FPSLimitter y AudioManager del proyecto listos para release")
	comprueba(Exportar.CarpetaPlantillas().ends_with("Godot/export_templates/4.8.stable"), "carpeta de plantillas %s" % Exportar.CarpetaPlantillas())
	# La de datos del editor de cada sistema: en Windows %APPDATA%/Godot; en Linux, godot en minúsculas
	comprueba(Exportar.CarpetaPlantillas(false) == OS.get_data_dir().path_join("Godot/export_templates/4.8.stable"), "plantillas fuera de Linux %s" % Exportar.CarpetaPlantillas(false))
	comprueba(Exportar.CarpetaPlantillas(true) == OS.get_data_dir().path_join("godot/export_templates/4.8.stable"), "plantillas en Linux %s" % Exportar.CarpetaPlantillas(true))
	comprueba(Exportar.CarpetaSalida() == ProjectSettings.globalize_path("res://").path_join("../@Builds/BuildsPC").simplify_path(),
		"carpeta de salida")


## En la exportación los scripts van en binario (script_export_mode=2) y un literal "\\uFEFF" llega vacío: con
## begins_with se quitaba la primera letra de los ficheros (la clave de «Nivel:» desaparecía, 5.1). El código del
## juego mira el carácter con unicode_at(0) == 0xFEFF.
func _sinLiteralesBOM() -> void:
	var re := RegEx.create_from_string("(?i)\\\\ufeff")
	for carpeta in ["res://scripts", "res://scripts/I18n", "res://scripts/DTOs"]:
		for f in DirAccess.get_files_at(carpeta):
			if f.get_extension() != "gd":
				continue
			var lineas := FileAccess.get_file_as_string(carpeta.path_join(f)).split("\n")
			for i in lineas.size():
				var codigo := lineas[i].get_slice("#", 0) if not lineas[i].strip_edges().begins_with("##") else ""
				comprueba(re.search(codigo) == null, "%s:%d usa el literal \\uFEFF fuera de un comentario" % [f, i + 1])


# --- Utilidades ---

func _unError(errores: Array, texto: String) -> void:
	comprueba(errores.size() == 1 and texto in errores[0], "un error con «%s»: %s" % [texto, errores])


func _script(nombre: String, codigo: String) -> String:
	var ruta := CARPETA + "/" + nombre + ".gd"
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(codigo)
	f.close()
	return ruta


## Escena con un AudioManager de prueba: un clip suelto y una lista, como logoClip y musicClip.
func _audio(nombre: String, logo: AudioStream, musica: Array) -> String:
	var script := _script(nombre, "extends Node\n@export var logoClip: AudioStream\n@export var musicClip: Array[AudioStream] = []\n@export var grupo: StringName = &\"Logo\"\n")
	var n := Node.new()
	n.set_script(load(script))
	n.logoClip = logo
	var lista: Array[AudioStream] = []
	lista.assign(musica)
	n.musicClip = lista
	var escena := PackedScene.new()
	escena.pack(n)
	n.free()
	var ruta := CARPETA + "/" + nombre + ".tscn"
	ResourceSaver.save(escena, ruta)
	return ruta


func _filtros(texto: String) -> Array:
	var r: Array = []
	for f in texto.split(","):
		if f.strip_edges() != "":
			r.append(f.strip_edges())
	return r


func _casa(ruta: String, filtros: Array) -> bool:
	return filtros.any(func(f): return ruta.match(f))


func _ficheros(carpeta: String, extension: String) -> Array:
	var r: Array = []
	for f in DirAccess.get_files_at(carpeta):
		if f.get_extension() == extension:
			r.append(carpeta.trim_prefix("res://").path_join(f))
	return r


func _lineasDistintas(a: String, b: String) -> Array:
	var la := a.split("\n")
	var lb := b.split("\n")
	var r: Array = []
	if la.size() != lb.size():
		return ["(distinto número de líneas)"]
	for i in la.size():
		if la[i] != lb[i]:
			r.append(lb[i].strip_edges(false, true))
	return r
