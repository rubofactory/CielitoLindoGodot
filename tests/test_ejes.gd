## Ejes de dirección (spec input-bindings, design D11).
## Uso: godot --headless --path . --script res://tests/test_ejes.gd
extends SceneTree

const DT := 1.0 / 60.0
var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var ui: Node = root.get_node("UnityInput")

	# Mantener la flecha derecha desde reposo: ~0,5 a los 0,17 s y 1 desde 0,33 s
	Input.action_press("Horizontal+")
	for i in 10:
		ui._actualizar(DT)
	_cerca(ui.GetAxis("Horizontal"), 0.5, 0.02, "0,17 s pulsando derecha")
	for i in 10:
		ui._actualizar(DT)
	_cerca(ui.GetAxis("Horizontal"), 1.0, 0.001, "0,33 s pulsando derecha")
	_cerca(ui.GetAxisRaw("Horizontal"), 1.0, 0.0, "GetAxisRaw con derecha")

	# Cambio de sentido: salta a 0 y después baja hacia -1
	Input.action_release("Horizontal+")
	Input.action_press("Horizontal-")
	ui._actualizar(DT)
	var v: float = ui.GetAxis("Horizontal")
	_comprobar(v <= 0.0 and v >= -0.051, "primer fotograma tras cambiar de sentido = %s" % v)
	for i in 20:
		ui._actualizar(DT)
	_cerca(ui.GetAxis("Horizontal"), -1.0, 0.001, "tras cambiar de sentido")

	# Soltar: vuelve a 0 con gravedad 3
	Input.action_release("Horizontal-")
	for i in 10:
		ui._actualizar(DT)
	_cerca(ui.GetAxis("Horizontal"), -0.5, 0.02, "0,17 s tras soltar")
	for i in 10:
		ui._actualizar(DT)
	_cerca(ui.GetAxis("Horizontal"), 0.0, 0.0, "0,33 s tras soltar")

	# Tecla alternativa (W) en el eje vertical
	Input.action_press("Vertical+")
	for i in 20:
		ui._actualizar(DT)
	_cerca(ui.GetAxis("Vertical"), 1.0, 0.001, "W mantenida")
	Input.action_release("Vertical+")

	# Stick: zona muerta 0,19 y vertical invertido (Godot: abajo positivo)
	_cerca(ui.filtrar_mando("Horizontal", 0.1), 0.0, 0.0, "stick 0,1 en zona muerta")
	_cerca(ui.filtrar_mando("Horizontal", 0.5), 0.5, 0.0, "stick 0,5")
	_cerca(ui.filtrar_mando("Vertical", -0.8), 0.8, 0.0, "stick arriba = positivo")

	print("test_ejes: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func _cerca(valor: float, esperado: float, tolerancia: float, texto: String) -> void:
	_comprobar(absf(valor - esperado) <= tolerancia + 1e-6, "%s: %s (esperado %s)" % [texto, valor, esperado])


func _comprobar(ok: bool, texto: String) -> void:
	if not ok:
		_fallos += 1
		printerr("FALLO ", texto)
