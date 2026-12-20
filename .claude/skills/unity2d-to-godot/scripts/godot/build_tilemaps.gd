## Construye TileSets y TileMapLayers a partir del JSON de export_tilemaps.py.
##
## Uso (con el proyecto ya importado):
##   godot --headless --path <proyecto> --script <ruta>/build_tilemaps.gd -- <json res:// o absoluto> <carpeta res:// de salida>
##
## Genera en la carpeta de salida:
##   <Origen>_tilemaps.tscn       Node2D con un TileMapLayer por Tilemap de Unity (mismo nombre y orden)
##   <Origen>_<Tilemap>.tileset.tres  un TileSet por Tilemap, con metadatos:
##       "unity_tiles":    {nombre_tile: {"path", "kind", "sources": {sprite: source_id},
##                          "source" (Tile) o "default" + "rules": [{"neighbors", "source"}] (RuleTile)}}
##       "tile_by_source": {source_id: nombre_tile}  ("" si la celda no tenía tile de origen)
##       "sprite_sources": {sprite: source_id}  (el primero con ese sprite)
##     y la capa de datos personalizada "unity_tile" (String) con el nombre del tile de Unity.
##   RuleTile.gd (de esta skill) usa esos metadatos para colocar tiles por código con sus reglas.
##
## Convenciones:
##   - Un TileSetAtlasSource por par (tile de Unity, sprite), con el tile en (0,0), texture_origin según
##     el pivote y modulate = color del tile. Así cada celda sabe qué tile de Unity tiene.
##   - z_index = índice de sorting layer * 100 + sorting order (ver references/asset-conversion.md).
##   - light_mask = bit (índice de sorting layer + 1), o 0 si el material es Unlit: las luces 2D
##     limitan su range_item_cull_mask a esos bits para iluminar solo sus sorting layers.
##   - Tilemaps con TilemapCollider2D: capa física con un rectángulo de celda por tile cuyo colliderType
##     no sea None, en la capa de colisión Godot (capa Unity + 1). Si en Unity era trigger, se avisa:
##     Godot no tiene tilemaps-trigger; usar consultas de celda (get_cell_source_id) o un Area2D.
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
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "unity_tile")
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	var con_colision: bool = tm.get("collision", false) and not tm.get("trigger", false)
	if con_colision:
		ts.add_physics_layer()
		var bit := int(tm.get("unity_layer", 0)) # capa Unity n -> capa Godot n+1 (bit n)
		ts.set_physics_layer_collision_layer(0, 1 << bit)
		ts.set_physics_layer_collision_mask(0, 0)

	# Pares (tile, sprite) en orden estable: primero los del catálogo, luego los de celdas sin tile
	var tiles: Dictionary = tm.get("tiles", {})
	var pares := {} # clave "ruta_tile|sprite" -> {"tile", "sprite", "color", "collider"}
	var rutas: Array = tiles.keys()
	rutas.sort()
	for ruta_tile: String in rutas:
		var t: Dictionary = tiles[ruta_tile]
		for sp: Dictionary in _sprites_de(t):
			var clave: String = ruta_tile + "|" + String(sp["sprite"])
			if not pares.has(clave):
				pares[clave] = {"tile": ruta_tile, "sprite": sp["sprite"], "collider": sp["collider"],
						"color": t.get("color", [1, 1, 1, 1])}
	for c: Dictionary in tm["cells"]:
		var clave := _clave_celda(c)
		if not pares.has(clave):
			pares[clave] = {"tile": c.get("tile", ""), "sprite": c["sprite"], "collider": 1,
					"color": c.get("color", [1, 1, 1, 1])}

	var fuentes := {} # clave -> source_id
	var por_sprite := {}
	var tile_by_source := {}
	var id := 0
	var claves: Array = pares.keys()
	claves.sort()
	for clave: String in claves:
		var par: Dictionary = pares[clave]
		var res: String = par["sprite"]
		var sp: Dictionary = tm["sprites"].get(res, {})
		var tex: Texture2D = load(res)
		if tex == null:
			printerr("Sprite no encontrado: %s" % res)
			continue
		var tam := Vector2i(int(sp.get("size", [0, 0])[0]), int(sp.get("size", [0, 0])[1]))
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
		var col: Array = par["color"]
		td.modulate = Color(col[0], col[1], col[2], col[3])
		var nombre := _nombre_tile(tiles, String(par["tile"]))
		ts.add_source(src, id)
		td.set_custom_data("unity_tile", nombre)
		if con_colision and int(par["collider"]) != 0:
			var h := Vector2(celda) / 2.0
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]))
		fuentes[clave] = id
		tile_by_source[id] = nombre
		if not por_sprite.has(res):
			por_sprite[res] = id
		id += 1

	var unity_tiles := {}
	for ruta_tile: String in rutas:
		var t: Dictionary = tiles[ruta_tile]
		var info := {"path": ruta_tile, "kind": t["kind"], "sources": {}}
		for sp: Dictionary in _sprites_de(t):
			var clave: String = ruta_tile + "|" + String(sp["sprite"])
			if fuentes.has(clave):
				info["sources"][sp["sprite"]] = fuentes[clave]
		if t["kind"] == "Tile":
			info["source"] = info["sources"].get(t.get("sprite", ""), -1)
		else:
			info["default"] = info["sources"].get(t.get("default_sprite", ""), -1)
			var reglas := []
			for r: Dictionary in t["rules"]:
				reglas.append({"neighbors": r["neighbors"], "source": info["sources"].get(r.get("sprite", ""), -1)})
			info["rules"] = reglas
		unity_tiles[_nombre_tile(tiles, ruta_tile)] = info

	var capa := TileMapLayer.new()
	capa.name = String(tm["name"])
	capa.tile_set = ts
	for c: Dictionary in tm["cells"]:
		var clave := _clave_celda(c)
		if not fuentes.has(clave):
			continue
		var alt := 0
		if c.get("flip_h", false):
			alt |= TileSetAtlasSource.TRANSFORM_FLIP_H
		if c.get("flip_v", false):
			alt |= TileSetAtlasSource.TRANSFORM_FLIP_V
		if c.get("transpose", false):
			alt |= TileSetAtlasSource.TRANSFORM_TRANSPOSE
		capa.set_cell(Vector2i(int(c["x"]), int(c["y"])), fuentes[clave], Vector2i.ZERO, alt)
	ts.set_meta("unity_tiles", unity_tiles)
	ts.set_meta("tile_by_source", tile_by_source)
	ts.set_meta("sprite_sources", por_sprite)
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
	capa.light_mask = 0 if tm.get("unlit", false) else 1 << ((int(idx_sl) if idx_sl != null else 0) + 1)
	if not tm.get("active", true):
		capa.visible = false
		capa.enabled = false
	capa.collision_enabled = con_colision
	if tm.get("tag") and tm["tag"] != "Untagged":
		capa.add_to_group(String(tm["tag"]), true)
	capa.set_meta("unity_layer", tm.get("unity_layer_name"))
	return capa


## Sprites de un tile del catálogo con el colliderType con que se muestran
func _sprites_de(t: Dictionary) -> Array:
	var out := []
	if t["kind"] == "Tile":
		if t.get("sprite"):
			out.append({"sprite": t["sprite"], "collider": int(t.get("collider", 1))})
		return out
	if t.get("default_sprite"):
		out.append({"sprite": t["default_sprite"], "collider": int(t.get("default_collider", 1))})
	for r: Dictionary in t["rules"]:
		if r.get("sprite") and not out.any(func(e): return e["sprite"] == r["sprite"]):
			out.append({"sprite": r["sprite"], "collider": int(r.get("collider", 1))})
	return out


func _clave_celda(c: Dictionary) -> String:
	return String(c.get("tile", "")) + "|" + String(c["sprite"])


func _nombre_tile(tiles: Dictionary, ruta_tile: String) -> String:
	if ruta_tile.is_empty():
		return ""
	if tiles.has(ruta_tile):
		return String(tiles[ruta_tile]["name"])
	return ruta_tile.get_file().get_basename()
