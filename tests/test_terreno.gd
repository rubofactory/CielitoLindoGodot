## Terreno (elementos-de-nivel 3.2; spec level-elements, requisito Romper terreno): el personaje golpea un terreno
## y avanza a su celda; suenan la guadaña y el terreno; aparece la explosión en su sitio y se borra sola; el terreno
## se oculta y los rayos ya no lo ven; una roca que tenía encima cae. Niveles de usuario hechos a medida, sin dobles.
## godot --headless --path . --fixed-fps 50 --script res://tests/test_terreno.gd
extends SceneTree

const NOMBRE := "terreno"

var fallos := 0
var main: Node2D
var pl: PlayerMovementCR
var carpeta: String


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)


func _initialize() -> void:
	main = await AyudaPruebas.abreMain(self, NOMBRE)
	carpeta = "user://tests/" + NOMBRE
	pl = main.get_node("Player")

	await _golpeDelPersonaje()
	await _rocaEncima()

	await AyudaPruebas.cierra(self, main)
	print("test_terreno: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)


# --- Utilidades ---

## Nivel de usuario con suelo de plataformas en la fila 9 (columnas 1 a 13) y las celdas dadas encima
func carga(celdas: Dictionary) -> void:
	var todas := celdas.duplicate()
	for col in range(1, 14):
		if not todas.has(Vector2i(col, 9)):
			todas[Vector2i(col, 9)] = "P"
	if not todas.values().has("PL"):
		todas[Vector2i(13, 0)] = "PL" # el jugador, lejos y sin molestar
	await AyudaPruebas.cargaNivel(self, carpeta, 8, todas)


func terreno(col: int, fila: int) -> TerrainBehaviour:
	return AyudaPruebas.instanciaEn("T", col, fila) as TerrainBehaviour


func _clip(campo: String) -> String:
	return (AudioManager.instance.get(campo) as AudioStream).resource_path.get_file().get_basename()


func explosiones() -> Array:
	return main.get_children().filter(func(n): return n is ParticulasUnity and not n.is_queued_for_deletion())


# --- Casos ---

## El personaje en (4, 8) golpea a la derecha el terreno de (5, 8)
func _golpeDelPersonaje() -> void:
	await carga({Vector2i(4, 8): "PL", Vector2i(5, 8): "T"})
	var t := terreno(5, 8)
	comprueba(t != null and t.visible, "terreno en (5, 8)")
	if t == null:
		return
	await AyudaPruebas.fotogramas(self, 30)
	var det := DeteccionRejilla.new(pl)
	var desde := AyudaPruebas.posUnity(pl) + Vector2(0, 1)
	comprueba(det.raycastTodos(desde, Vector2.RIGHT, 2.0, t.get_node("StaticBody2D").collision_layer).size() == 1,
			"antes del golpe los rayos ven el terreno")
	AyudaPruebas.olvidaSonidos()
	Input.action_press("RightArrow")
	await process_frame
	Input.action_release("RightArrow")
	# Sonido: primero la guadaña (deathSource) y después el golpe de terreno
	var s := AyudaPruebas.sonidos()
	var guadana := s.find(_clip("deathImpactDemonClip"))
	var golpe := s.find(_clip("terrainClip"))
	comprueba(guadana >= 0 and golpe > guadana, "suenan la guadaña y el terreno, en ese orden (%s)" % [s])
	comprueba(s.count(_clip("terrainClip")) == 1, "un solo golpe de terreno")
	# Desactivado: oculto, sin proceso y fuera del espacio de física en el acto
	comprueba(not t.visible and t.process_mode == Node.PROCESS_MODE_DISABLED, "el terreno se desactiva")
	comprueba(is_instance_valid(t) and not t.is_queued_for_deletion(), "el terreno no se destruye")
	comprueba(det.raycastTodos(desde, Vector2.RIGHT, 2.0, 4096).is_empty(), "los rayos ya no ven el terreno")
	# Explosión en su sitio, al final de Main
	var ex := explosiones()
	comprueba(ex.size() == 1, "aparece una explosión (%d)" % ex.size())
	if ex.size() == 1:
		var e: ParticulasUnity = ex[0]
		comprueba(e.scene_file_path == "res://scenes/prefabs/FX/TerrainExplosion2.tscn", "es TerrainExplosion2")
		comprueba(e.global_position.is_equal_approx(t.global_position), "en la posición del terreno (%s)" % e.global_position)
		comprueba(e.get_index() > t.get_index(), "añadida a Main detrás del nivel")
	# El personaje avanza a la celda del terreno
	await AyudaPruebas.fotogramas(self, 20)
	comprueba(pl.global_position.is_equal_approx(AyudaPruebas.celda(5, 8)), "el personaje avanza a (5, 8) (%s)" % AyudaPruebas.posUnity(pl))
	# La explosión se borra sola: 1 s de emisión y 0,6 s de vida
	await AyudaPruebas.fotogramas(self, 70)
	comprueba(explosiones().is_empty(), "la explosión se borra sola")


## Una roca sobre un terreno cae cuando este se rompe y suena al apoyarse en el suelo
func _rocaEncima() -> void:
	await carga({Vector2i(8, 7): "R", Vector2i(8, 8): "T"})
	var t := terreno(8, 8)
	var r := AyudaPruebas.instanciaEn("R", 8, 7) as RockMovement
	await AyudaPruebas.fotogramas(self, 10)
	comprueba(r.global_position.is_equal_approx(LevelManager.celdaAMundo(8, 7, 1)), "la roca no cae con el terreno debajo")
	t.Dissolve()
	await AyudaPruebas.fotogramas(self, 40)
	comprueba(r.global_position.is_equal_approx(LevelManager.celdaAMundo(8, 8, 1)), "la roca cae a (8, 8) (%s)" % AyudaPruebas.posUnity(r))
	comprueba(r.isStill, "la roca se queda quieta en el suelo")
