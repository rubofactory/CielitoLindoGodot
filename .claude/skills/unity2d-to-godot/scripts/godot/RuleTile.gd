## Port del RuleTile de 2D Tilemap Extras (Addons/Tilemap/Tiles/Rule Tile/Scripts/RuleTile.cs) sobre TileMapLayer.
##
## Coloca tiles de Unity por su nombre en una TileMapLayer cuyo TileSet creó build_tilemaps.gd (metadatos
## "unity_tiles" y "tile_by_source"). Para un RuleTile elige el sprite como GetTileData: la primera regla
## cuyos 8 vecinos encajan (This = la vecina tiene este mismo tile, NotThis = otro tile o vacía, DontCare = no
## se mira); si ninguna encaja, el sprite por defecto. Al poner o quitar un RuleTile se refrescan su celda y
## las 8 vecinas, como RuleTile.RefreshTile; un Tile normal solo refresca su celda.
##
## Las celdas son de Godot. Desde coordenadas de Unity: Vector2i(x, -y - 1).
## No soporta reglas con transformación (Rotated/MirrorX/MirrorY), salida Random/Animation ni vecindades
## propias: export_ruletiles.py avisa si el tile las usa.
class_name RuleTile
extends RefCounted

## Vecinos en el orden de RuleTile.GetMatchingNeighboringTiles: fila de arriba de izquierda a derecha,
## fila central sin la celda propia y fila de abajo. En Godot "arriba" es y - 1.
const VECINOS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]
const DONT_CARE := 0
const THIS := 1
const NOT_THIS := 2

static var _cache := {} # TileSet.get_instance_id() -> [unity_tiles, tile_by_source]


## Nombre del tile de Unity de la celda, o "" si está vacía (Tilemap.GetTile)
static func GetTile(capa: TileMapLayer, celda: Vector2i) -> String:
	var src := capa.get_cell_source_id(celda)
	if src == -1:
		return ""
	return _tileBySource(capa).get(src, "")


## true si el TileSet de la capa tiene el tile de Unity con ese nombre
static func HasTileAsset(capa: TileMapLayer, tile: String) -> bool:
	return _tiles(capa).has(tile)


## Tilemap.SetTile: pone el tile (por nombre; "" lo quita) y refresca lo que refrescaría Unity
static func SetTile(capa: TileMapLayer, celda: Vector2i, tile: String) -> void:
	var refrescar := {}
	_pon(capa, celda, tile, refrescar)
	for c: Vector2i in refrescar:
		RefreshTile(capa, c)


## Tilemap.SetTilesBlock: pone el mismo tile ("" para vaciar) en todas las celdas del rectángulo y refresca
## al final, una vez por celda afectada. tiles puede ser un String (todas iguales) o un Array de String en el
## orden de Unity (x más rápido; filas de y creciente en Unity, es decir, de abajo arriba).
static func SetTilesBlock(capa: TileMapLayer, rect: Rect2i, tiles: Variant) -> void:
	var refrescar := {}
	var i := 0
	# Unity recorre de y mínima a máxima en sus coordenadas: en Godot, de la fila de abajo a la de arriba
	for yy in range(rect.size.y):
		var y := rect.end.y - 1 - yy
		for x in range(rect.position.x, rect.end.x):
			var tile: String = tiles if tiles is String else String(tiles[i])
			_pon(capa, Vector2i(x, y), tile, refrescar)
			i += 1
	for c: Vector2i in refrescar:
		RefreshTile(capa, c)


## TileBase.RefreshTile + GetTileData: vuelve a calcular el sprite de la celda si tiene un RuleTile
static func RefreshTile(capa: TileMapLayer, celda: Vector2i) -> void:
	var nombre := GetTile(capa, celda)
	if nombre.is_empty():
		return
	var info: Dictionary = _tiles(capa).get(nombre, {})
	if info.get("kind", "") != "RuleTile":
		return
	var vecinos: Array[String] = []
	for off in VECINOS:
		vecinos.append(GetTile(capa, celda + off))
	var fuente: int = info.get("default", -1)
	for regla: Dictionary in info.get("rules", []):
		if _encaja(regla["neighbors"], vecinos, nombre):
			fuente = int(regla["source"])
			break
	if fuente != -1 and capa.get_cell_source_id(celda) != fuente:
		capa.set_cell(celda, fuente, Vector2i.ZERO)


## Fuente (source_id) que tendría la celda según las reglas, sin cambiarla; -1 si no es un RuleTile
static func SpriteSegunReglas(capa: TileMapLayer, celda: Vector2i) -> int:
	var nombre := GetTile(capa, celda)
	var info: Dictionary = _tiles(capa).get(nombre, {})
	if info.get("kind", "") != "RuleTile":
		return -1
	var vecinos: Array[String] = []
	for off in VECINOS:
		vecinos.append(GetTile(capa, celda + off))
	for regla: Dictionary in info.get("rules", []):
		if _encaja(regla["neighbors"], vecinos, nombre):
			return int(regla["source"])
	return int(info.get("default", -1))


static func _encaja(neighbors: Array, vecinos: Array[String], propio: String) -> bool:
	for i in neighbors.size():
		match int(neighbors[i]):
			THIS:
				if vecinos[i] != propio:
					return false
			NOT_THIS:
				if vecinos[i] == propio:
					return false
	return true


static func _pon(capa: TileMapLayer, celda: Vector2i, tile: String, refrescar: Dictionary) -> void:
	var anterior := GetTile(capa, celda)
	if tile.is_empty():
		capa.erase_cell(celda)
	else:
		var info: Dictionary = _tiles(capa).get(tile, {})
		if info.is_empty():
			push_error("RuleTile: el TileSet de %s no tiene el tile %s" % [capa.name, tile])
			return
		var fuente: int = info["source"] if info["kind"] == "Tile" else info["default"]
		capa.set_cell(celda, fuente, Vector2i.ZERO)
	# Se refresca el tile anterior y el nuevo, como Tilemap.SetTile
	if _esRuleTile(capa, anterior) or _esRuleTile(capa, tile):
		for off in VECINOS:
			refrescar[celda + off] = true
	refrescar[celda] = true


static func _esRuleTile(capa: TileMapLayer, tile: String) -> bool:
	return not tile.is_empty() and _tiles(capa).get(tile, {}).get("kind", "") == "RuleTile"


static func _tiles(capa: TileMapLayer) -> Dictionary:
	return _datos(capa)[0]


static func _tileBySource(capa: TileMapLayer) -> Dictionary:
	return _datos(capa)[1]


static func _datos(capa: TileMapLayer) -> Array:
	var ts := capa.tile_set
	var clave := ts.get_instance_id()
	if not _cache.has(clave):
		_cache[clave] = [ts.get_meta("unity_tiles", {}), ts.get_meta("tile_by_source", {})]
	return _cache[clave]
