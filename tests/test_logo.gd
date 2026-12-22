## Escena Logo y LogoMaskFade (tarea 2.1 de menus; spec menus-navigation, "Pantalla del logo").
## Uso: godot --headless --path . --fixed-fps 50 --script res://tests/test_logo.gd
## Con --fixed-fps 50 cada fotograma dura 0,02 s: la máscara pierde 0,01 de opacidad por fotograma.
extends SceneTree

var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame # AudioManager.instance se asigna en su _ready
	AyudaPruebas.preferenciasDePrueba("logo")
	AyudaPruebas.espiaFuentes(["logoSource"])
	SceneManager.soloRegistrar = true
	SceneManager.escenasPedidas.clear()
	var logo: Node2D = load("res://scenes/Logo.tscn").instantiate()
	root.add_child(logo)
	current_scene = logo

	var camara: Camera2D = logo.get_node("Main Camera")
	comprueba(is_equal_approx(camara.zoom.x, 720.0 / (2 * 5 * 16)), "cámara de tamaño ortográfico 5 (zoom %s)" % camara.zoom)
	var mascara: Sprite2D = logo.get_node("FadeMask")
	comprueba(mascara.self_modulate == Color(0, 0, 0, 1), "la máscara empieza negra y opaca")
	comprueba(logo.get_child(1).name == "Logo" and logo.get_child(2).name == "FadeMask",
		"el logo (Z 1) se dibuja antes que la máscara (Z 0)")

	var fotograma := 0
	var fotogramaSonido := -1
	var fotogramaCero := -1
	var alfaAnterior := 1.0
	var alfas: Array[float] = [1.0] # opacidad al final de cada fotograma
	var bajaBien := true
	while fotograma < 200 and SceneManager.escenasPedidas.is_empty():
		await process_frame
		fotograma += 1
		var a := mascara.self_modulate.a
		alfas.append(a)
		if fotogramaCero < 0:
			if not is_equal_approx(alfaAnterior - a, 0.01):
				bajaBien = false
			alfaAnterior = a
		if fotogramaSonido < 0 and AyudaPruebas.sonidos().size() > 0:
			fotogramaSonido = fotograma
		if fotogramaCero < 0 and a < 0:
			fotogramaCero = fotograma
	comprueba(bajaBien, "la opacidad baja 0,5 por segundo (0,01 por fotograma)")
	# El sonido se dispara en el primer fotograma con la opacidad por debajo de 0,7 (hacia el 30, a los 0,6 s)
	comprueba(fotogramaSonido > 0 and alfas[fotogramaSonido] < 0.7 and alfas[fotogramaSonido - 1] >= 0.7,
		"el sonido del logo suena al bajar de 0,7 (fotograma %d)" % fotogramaSonido)
	var registro := AyudaPruebas.registroDeSonidos()
	comprueba(registro.size() == 1 and registro[0][0] == "logoSource" and registro[0][1] == "rubo001"
		and registro[0][2] == "PlayDelayed", "un solo PlayLogo, con el clip del logo (%s)" % [registro])
	comprueba(fotogramaCero > 0 and alfas[fotogramaCero - 1] >= 0 and abs(fotogramaCero * 0.02 - 2.0) <= 0.04,
		"la máscara pasa de 0 a los 2 s (fotograma %d)" % fotogramaCero)
	var espera := (fotograma - fotogramaCero) * 0.02
	comprueba(SceneManager.escenasPedidas == ["Title"], "se pide Title (%s)" % [SceneManager.escenasPedidas])
	comprueba(espera >= 0.74 and espera <= 0.8, "Title se pide 0,75 s después (%.2f s)" % espera)
	for i in 60:
		await process_frame
	comprueba(SceneManager.escenasPedidas.size() == 1, "Title se pide una sola vez")
	comprueba(AyudaPruebas.sonidos().size() == 1, "el logo suena una sola vez")

	logo.free()
	_atajoPantalla()
	SceneManager.soloRegistrar = false
	await AyudaPruebas.paraSonidos(self)
	print("test_logo: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


## Atajo de desarrollo --pantalla= (design D6): qué estado de juego pide cada argumento
func _atajoPantalla() -> void:
	comprueba(Logo.PantallaPedida(PackedStringArray()) == -1, "sin argumento no hay atajo")
	comprueba(Logo.PantallaPedida(PackedStringArray(["--pantalla=selector"])) == GameManager.GameState.InLevelSelector, "selector")
	comprueba(Logo.PantallaPedida(PackedStringArray(["--otro", "--pantalla=editor"])) == GameManager.GameState.InLevelEditor, "editor")
	comprueba(Logo.PantallaPedida(PackedStringArray(["--pantalla=partida"])) == GameManager.GameState.InGame, "partida")
	comprueba(Logo.PantallaPedida(PackedStringArray(["--pantalla=xyz"])) == GameManager.GameState.InGame, "desconocida -> partida")


func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		printerr("FALLA: " + msg)
