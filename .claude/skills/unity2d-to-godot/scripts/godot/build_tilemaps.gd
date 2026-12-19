## Construye TileSets y TileMapLayers a partir del JSON de export_tilemaps.py.
##
## Uso (con el proyecto ya importado):
##   godot --headless --path <proyecto> --script <ruta>/build_tilemaps.gd -- <json res:// o absoluto> <carpeta res:// de salida>
##
## Genera en la carpeta de salida:
##   <Origen>_tilemaps.tscn       Node2D con un TileMapLayer por Tilemap de Unity (mismo nombre)
##   <Origen>_<Tilemap>.tileset.tres  un TileSet por Tilemap, con metadatos:
##       "sprite_sources": {res_sprite: source_id}
##       "unity_tiles":    {ruta_tile_unity: source_id}   (para colocar tiles por código)
##
## Convenciones:
##   - Cada sprite es un TileSetAtlasSource propio (tile en 0,0), con texture_origin según el pivote.
##   - z_index = índice de sorting layer * 100 + sorting order (ver references/asset-conversion.md).
##   - Tilemaps con TilemapCollider2D: capa física con un rectángulo de celda por tile, en la capa
##     de colisión Godot (capa Unity + 1). Si en Unity era trigger, se avisa: Godot no tiene
##     tilemaps-trigger; usar consultas de celda (get_cell_source_id) o un Area2D.
extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("Uso: -- <json> <carpeta_salida res://>")
		quit(2)
		return
	var texto := FileAccess.get_file_as_string(args[0])
	if texto.is_empty():
		printerr("No se puede leer %s" % args[0])
		quit(1)
		return
	var datos: Dictionary = JSON.parse_string(texto)
	var salida: String = args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(salida))
	var origen: String = String(datos["source"]).get_file().get_basename()
	var ppu: float = datos.get("ppu", 16)

	var raiz := Node2D.new()
	raiz.name = origen + "_tilemaps"
	var avisos := 0
	for tm: Dictionary in datos["tilemaps"]:
		var capa := _construir(tm, ppu, salida, origen)
		raiz.add_child(capa)
		capa.owner = raiz
		if tm.get("trigger", false):
			print("AVISO %s: era trigger en Unity; sin colisión física en Godot" % tm["path"])
			avisos += 1
	var escena := PackedScene.new()
	escena.pack(raiz)
	var ruta := salida.path_join(origen + "_tilemaps.tscn")
	var err := ResourceSaver.save(escena, ruta)
	raiz.free()
	print("%s -> %s (%d avisos)" % ["OK" if err == OK else "ERROR %d" % err, ruta, avisos])
	quit(0 if err == OK else 1)


func _construir(tm: Dictionary, ppu: float, salida: String, origen: String) -> TileMapLayer:
	var celda := Vector2i(int(tm["cell_size"][0]), int(tm["cell_size"][1]))
	var ts := TileSet.new()
	ts.tile_size = celda
	var con_colision: bool = tm.get("collision", false) and not tm.get("trigger", false)
	if con_colision:
		ts.add_physics_layer()
		var bit := int(tm.get("unity_layer", 0)) # capa Unity n -> capa Godot n+1 (bit n)
		ts.set_physics_layer_collision_layer(0, 1 << bit)
		ts.set_physics_layer_collision_mask(0, 0)

	var fuentes := {}
	var id := 0
	var claves: Array = tm["sprites"].keys()
	claves.sort()
	for res: String in claves:
		var sp: Dictionary = tm["sprites"][res]
		var tex: Texture2D = load(res)
		if tex == null:
			printerr("Sprite no encontrado: %s" % res)
			continue
		var tam := Vector2i(int(sp["size"][0]), int(sp["size"][1]))
		if tam == Vector2i.ZERO:
			tam = Vector2i(tex.get_size())
		if absf(float(sp.get("ppu", ppu)) - ppu) > 0.01:
			print("AVISO %s: PPU %s distinto del mundo (%s); el tile no se escala" % [res, sp.get("ppu"), ppu])
		var src := TileSetAtlasSource.new()
		src.texture = tex
		src.texture_region_size = tam
		src.create_tile(Vector2i.ZERO)
		var td := src.get_tile_data(Vector2i.ZERO, 0)
		var piv: Array = sp.get("pivot", [0.5, 0.5])
		# Unity coloca el pivote en el centro de la celda; Godot centra la textura.
		td.texture_origin = Vector2i(roundi(float(piv[0]) * tam.x - tam.x / 2.0),
				roundi((1.0 - float(piv[1])) * tam.y - tam.y / 2.0))
		ts.add_source(src, id)
		if con_colision:
			var h := Vector2(celda) / 2.0
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]))
		fuentes[res] = id
		id += 1

	var tiles_unity := {}
	var capa := TileMapLayer.new()
	capa.name = String(tm["name"])
	capa.tile_set = ts
	for c: Dictionary in tm["cells"]:
		if not fuentes.has(c["sprite"]):
			continue
		var alt := 0
		if c.get("flip_h", false):
			alt |= TileSetAtlasSource.TRANSFORM_FLIP_H
		if c.get("flip_v", false):
			alt |= TileSetAtlasSource.TRANSFORM_FLIP_V
		if c.get("transpose", false):
			alt |= TileSetAtlasSource.TRANSFORM_TRANSPOSE
		capa.set_cell(Vector2i(int(c["x"]), int(c["y"])), fuentes[c["sprite"]], Vector2i.ZERO, alt)
		if c.has("tile"):
			tiles_unity[c["tile"]] = fuentes[c["sprite"]]
	ts.set_meta("sprite_sources", fuentes)
	ts.set_meta("unity_tiles", tiles_unity)
	var ruta_ts := salida.path_join("%s_%s.tileset.tres" % [origen, String(tm["name"]).validate_filename()])
	ResourceSaver.save(ts, ruta_ts)
	capa.tile_set = load(ruta_ts)

	var anc: Array = tm.get("tile_anchor", [0.5, 0.5])
	capa.position = Vector2(float(tm["position"][0]), float(tm["position"][1])) \
			+ Vector2((float(anc[0]) - 0.5) * celda.x, -(float(anc[1]) - 0.5) * celda.y)
	var col: Array = tm.get("color", [1, 1, 1, 1])
	capa.modulate = Color(col[0], col[1], col[2], col[3])
	var idx_sl = tm.get("sorting_layer_index")
	capa.z_index = (int(idx_sl) if idx_sl != null else 0) * 100 + int(tm.get("sorting_order", 0))
	capa.visible = tm.get("active", true)
	capa.collision_enabled = con_colision
	if tm.get("tag") and tm["tag"] != "Untagged":
		capa.add_to_group(String(tm["tag"]), true)
	capa.set_meta("unity_layer", tm.get("unity_layer_name"))
	return capa
