## Reglas del tile de plataformas (spec level-display "Aspecto de las plataformas", design main-escena-y-niveles D4).
## Uso: godot --headless --path . --script res://tests/test_ruletile.gd
## Los sprites esperados salen de PlatformsRuleTileGrey.asset leído a mano (nombre del sprite de cada regla) y de
## los sprites que Unity guardó en Main.unity para cada celda fija (m_TileSpriteArray), no del código portado.
extends SceneTree

const TILESET := "res://assets/Tilemaps/Main_Platforms.tileset.tres"
const TILEMAPS := "res://assets/Tilemaps/Main_tilemaps.tscn"
const DIR := "res://assets/Sprites/Fondos/FondoGris/"
const P := "PlatformsRuleTileGrey"

var _fallos := 0
var _fuentes: Dictionary # sprite res -> source_id


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var ts: TileSet = load(TILESET)
	_fuentes = ts.get_meta("unity_tiles")[P]["sources"]
	_comprobar(_fuentes.size() == 16, "16 sprites (15 reglas y el de por defecto)")

	_probar_vecindades(ts)
	_probar_celdas_fijas_de_main()

	print("test_ruletile: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func _probar_vecindades(ts: TileSet) -> void:
	var capa := TileMapLayer.new()
	capa.tile_set = ts
	root.add_child(capa)

	RuleTile.SetTile(capa, Vector2i(0, 0), P)
	_sprite(capa, Vector2i(0, 0), "fondo0008_12346789libre.png", "aislada")

	# Fila de 3: los extremos sin vecina a un lado; la del medio, con las dos
	RuleTile.SetTile(capa, Vector2i(1, 0), P)
	RuleTile.SetTile(capa, Vector2i(2, 0), P)
	_sprite(capa, Vector2i(0, 0), "fondo0008_248libre.png", "fila: extremo izquierdo")
	_sprite(capa, Vector2i(1, 0), "fondo0008_28libre.png", "fila: centro")
	_sprite(capa, Vector2i(2, 0), "fondo0008_268libre.png", "fila: extremo derecho")

	# Al quitar la de la derecha, la del centro se redibuja como extremo (escenario "Plataforma que se quita")
	RuleTile.SetTile(capa, Vector2i(2, 0), "")
	_sprite(capa, Vector2i(1, 0), "fondo0008_268libre.png", "fila: la vecina se quita")
	_comprobar(capa.get_cell_source_id(Vector2i(2, 0)) == -1, "fila: celda quitada vacía")

	# Columna de 3 (en Godot, y - 1 es arriba)
	capa.clear()
	for y in [10, 11, 12]:
		RuleTile.SetTile(capa, Vector2i(0, y), P)
	_sprite(capa, Vector2i(0, 10), "fondo0008_12346.png", "columna: arriba")
	_sprite(capa, Vector2i(0, 11), "fondo0008_46libre.png", "columna: centro")
	_sprite(capa, Vector2i(0, 12), "fondo0008_468libre.png", "columna: abajo")

	# Bloque 3x3 con SetTilesBlock: el centro tiene las 4 vecinas -> ninguna regla encaja -> por defecto
	capa.clear()
	RuleTile.SetTilesBlock(capa, Rect2i(0, 0, 3, 3), P)
	_sprite(capa, Vector2i(1, 1), "fondo0008.png", "bloque: centro (por defecto)")
	_sprite(capa, Vector2i(0, 0), "fondo0008_124libre.png", "bloque: esquina superior izquierda")
	_sprite(capa, Vector2i(1, 0), "fondo0008_123libre.png", "bloque: borde superior")
	_sprite(capa, Vector2i(2, 2), "fondo0008_689libre.png", "bloque: esquina inferior derecha")
	_sprite(capa, Vector2i(0, 1), "fondo0008_147libre.png", "bloque: borde izquierdo")
	# Las diagonales no cuentan (DontCare): un hueco en la esquina no cambia el centro
	RuleTile.SetTile(capa, Vector2i(0, 0), "")
	_sprite(capa, Vector2i(1, 1), "fondo0008.png", "bloque: hueco en diagonal")
	_sprite(capa, Vector2i(1, 0), "fondo0008_124libre.png", "bloque: borde superior sin la esquina")
	# Vaciar con SetTilesBlock
	RuleTile.SetTilesBlock(capa, Rect2i(0, 0, 3, 3), "")
	_comprobar(capa.get_used_cells().is_empty(), "bloque: vaciado")

	# Un tile normal en la vecina no es "This"
	var fondo: TileSet = load("res://assets/Tilemaps/Main_Background.tileset.tres")
	_comprobar(RuleTile.HasTileAsset(capa, P) and not RuleTile.HasTileAsset(capa, "Background_Grey"),
			"el TileSet de plataformas no tiene el fondo")
	_comprobar(fondo.get_meta("unity_tiles").has("Background_Green"), "el TileSet de fondo tiene Background_Green")
	capa.queue_free()


func _probar_celdas_fijas_de_main() -> void:
	var escena: Node = (load(TILEMAPS) as PackedScene).instantiate()
	root.add_child(escena)
	for nombre in ["Platforms", "Demons"]:
		var capa: TileMapLayer = escena.get_node(nombre)
		var celdas := capa.get_used_cells()
		var distintas := 0
		for c in celdas:
			if RuleTile.GetTile(capa, c) != P:
				continue
			var guardada := capa.get_cell_source_id(c)
			var calculada := RuleTile.SpriteSegunReglas(capa, c)
			if guardada != calculada:
				distintas += 1
				if distintas <= 5:
					print("  %s %s: Unity %d, reglas %d" % [nombre, c, guardada, calculada])
		print("  %s: %d celdas, %d distintas" % [nombre, celdas.size(), distintas])
		_comprobar(distintas == 0, "%s: el sprite de cada celda fija coincide con las reglas" % nombre)
	_comprobar((escena.get_node("Platforms") as TileMapLayer).get_used_cells().size() == 506, "Platforms: 506 celdas")
	escena.queue_free()


func _sprite(capa: TileMapLayer, celda: Vector2i, sprite: String, que: String) -> void:
	var esperada: int = _fuentes.get(DIR + sprite, -2)
	var real := capa.get_cell_source_id(celda)
	if real != esperada:
		_fallos += 1
		printerr("FALLO %s: fuente %d, se esperaba %d (%s)" % [que, real, esperada, sprite])


func _comprobar(cond: bool, que: String) -> void:
	if not cond:
		_fallos += 1
		printerr("FALLO " + que)
