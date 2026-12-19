## Carga todos los .tres/.tscn de una carpeta y comprueba que no haya referencias rotas.
##
## Uso (tras importar el proyecto una vez con --import):
##   godot --headless --path <proyecto> --script <ruta>/validate_resources.gd -- res://assets
##
## Sale con código 1 si algo falla. Para Animation comprueba además que las pistas de
## ':texture' no tengan valores null (sprite no encontrado).
extends SceneTree

var _errores := 0
var _cargados := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var carpeta: String = args[0] if args.size() > 0 else "res://"
	_recorrer(carpeta)
	print("Validados %d recursos, %d errores" % [_cargados, _errores])
	quit(1 if _errores > 0 else 0)


func _recorrer(carpeta: String) -> void:
	var dir := DirAccess.open(carpeta)
	if dir == null:
		push_error("No se puede abrir %s" % carpeta)
		_errores += 1
		return
	for sub in dir.get_directories():
		if not sub.begins_with("."):
			_recorrer(carpeta.path_join(sub))
	for f in dir.get_files():
		if f.ends_with(".tres") or f.ends_with(".tscn"):
			_validar(carpeta.path_join(f))


func _validar(ruta: String) -> void:
	var res := ResourceLoader.load(ruta, "", ResourceLoader.CACHE_MODE_IGNORE)
	_cargados += 1
	if res == null:
		printerr("ERROR no carga: %s" % ruta)
		_errores += 1
		return
	if res is PackedScene:
		var inst: Node = (res as PackedScene).instantiate()
		if inst == null:
			printerr("ERROR no instancia: %s" % ruta)
			_errores += 1
		else:
			inst.free()
	elif res is Animation:
		var anim := res as Animation
		for t in anim.get_track_count():
			if anim.track_get_type(t) != Animation.TYPE_VALUE:
				continue
			if not String(anim.track_get_path(t)).ends_with(":texture"):
				continue
			for k in anim.track_get_key_count(t):
				if anim.track_get_key_value(t, k) == null:
					printerr("ERROR %s pista %d clave %d: textura null" % [ruta, t, k])
					_errores += 1
