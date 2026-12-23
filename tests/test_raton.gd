## Reparto de clics de BoxCollider2DRaton (editor-de-niveles 2.2, design D1): como SendMouseEvents de Unity, cada
## pulsación va solo al collider activo de menor z de mundo (profundidad) que contiene el punto, con empate al primero
## del árbol, y OnMouseUp llega al mismo al soltar, esté donde esté el ratón.
## Uso: godot --headless --path . --fixed-fps 50 --script res://tests/test_raton.gd
## El caso del cursor capturado necesita ventana (sin ella el cursor siempre está visible): sin --headless también pasa.
extends SceneTree

var _fallos := 0
var escena: Node2D
## Avisos recibidos, en orden: "Nombre:OnMouseDown" o "Nombre:OnMouseUp"
var avisos: Array[String] = []


## Componente de prueba: apunta en avisos los OnMouseDown y OnMouseUp que recibe su GameObject
class Registro extends Node:
	var avisos: Array[String]
	func OnMouseDown() -> void:
		avisos.append(get_parent().name + ":OnMouseDown")
	func OnMouseUp() -> void:
		avisos.append(get_parent().name + ":OnMouseUp")


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame
	escena = Node2D.new()
	root.add_child(escena)
	var camara := Camera2D.new()
	escena.add_child(camara)
	camara.make_current()
	# Tres GameObjects solapados en el origen y uno aparte a la derecha
	var cerca := _objeto("Cerca", Vector2.ZERO, Vector2(32, 32), -1.0)
	var lejos := _objeto("Lejos", Vector2.ZERO, Vector2(64, 64), 1.0)
	var empate := _objeto("Empate", Vector2.ZERO, Vector2(32, 32), -1.0) # misma profundidad que Cerca, después
	var aparte := _objeto("Aparte", Vector2(200, 0), Vector2(32, 32), 0.0)
	await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Solo el más cercano; con empate, el primero del árbol (Cerca antes que Empate)
	await _clic(Vector2.ZERO)
	_comprueba(avisos == ["Cerca:OnMouseDown", "Cerca:OnMouseUp"], "solo el más cercano recibe el clic (%s)" % [avisos])
	# Fuera de los cercanos, pero dentro del lejano
	await _clic(Vector2(24, 24))
	_comprueba(avisos == ["Lejos:OnMouseDown", "Lejos:OnMouseUp"], "solo el que contiene el punto (%s)" % [avisos])
	# Fuera de todos
	await _clic(Vector2(120, 120))
	_comprueba(avisos.is_empty(), "fuera de todos no recibe nadie (%s)" % [avisos])
	# OnMouseUp al mismo, aunque se suelte sobre otro
	await _pulsa(Vector2.ZERO, true)
	await _pulsa(Vector2(200, 0), false)
	_comprueba(avisos == ["Cerca:OnMouseDown", "Cerca:OnMouseUp"], "OnMouseUp al que se pulsó (%s)" % [avisos])
	# Un clic sin pulsar antes no da OnMouseUp a nadie
	avisos.clear()
	await _pulsa(Vector2(200, 0), false)
	_comprueba(avisos.is_empty(), "soltar sin haber pulsado no avisa (%s)" % [avisos])
	# Oculto: no cuenta, y el siguiente en profundidad (Empate) lo recibe
	cerca.visible = false
	await _clic(Vector2.ZERO)
	_comprueba(avisos == ["Empate:OnMouseDown", "Empate:OnMouseUp"], "un collider oculto no recibe el clic (%s)" % [avisos])
	cerca.visible = true
	# Sin procesar (GameObject inactivo): tampoco
	cerca.process_mode = Node.PROCESS_MODE_DISABLED
	empate.process_mode = Node.PROCESS_MODE_DISABLED
	await _clic(Vector2.ZERO)
	_comprueba(avisos == ["Lejos:OnMouseDown", "Lejos:OnMouseUp"], "un collider que no procesa no recibe el clic (%s)" % [avisos])
	cerca.process_mode = Node.PROCESS_MODE_INHERIT
	empate.process_mode = Node.PROCESS_MODE_INHERIT
	# Cambiar la profundidad cambia el destinatario
	lejos.get_node("BoxCollider2D").profundidad = -5.0
	await _clic(Vector2.ZERO)
	_comprueba(avisos == ["Lejos:OnMouseDown", "Lejos:OnMouseUp"], "gana la menor profundidad (%s)" % [avisos])
	lejos.get_node("BoxCollider2D").profundidad = 1.0
	# Otro botón no cuenta
	await _clic(Vector2.ZERO, MOUSE_BUTTON_RIGHT)
	_comprueba(avisos.is_empty(), "el botón derecho no cuenta (%s)" % [avisos])
	# Cursor capturado: el centro del viewport, esté donde esté el ratón
	var c := cerca.get_node("BoxCollider2D") as BoxCollider2DRaton
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_comprueba(c.puntoDelRaton(Vector2(5, 5)) == root.get_visible_rect().size / 2.0, "capturado: el centro del viewport")
		await _clic(Vector2(200, 0))
		_comprueba(avisos == ["Cerca:OnMouseDown", "Cerca:OnMouseUp"], "capturado: el clic va al del centro (%s)" % [avisos])
	else:
		print("sin ventana no se puede capturar el cursor: se comprueba solo puntoDelRaton con el modo visible")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_comprueba(c.puntoDelRaton(Vector2(5, 5)) == Vector2(5, 5), "visible: la posición del ratón")
	_comprueba(aparte.get_node("BoxCollider2D").is_in_group(BoxCollider2DRaton.GRUPO), "los colliders se apuntan en su grupo")

	escena.free()
	print("test_raton: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


## GameObject de prueba: Node2D con un BoxCollider2DRaton del tamaño dado y un Registro
func _objeto(nombre: String, posicion: Vector2, tam: Vector2, profundidad: float) -> Node2D:
	var go := Node2D.new()
	go.name = nombre
	go.position = posicion
	var area := BoxCollider2DRaton.new()
	area.name = "BoxCollider2D"
	area.profundidad = profundidad
	var forma := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = tam
	forma.shape = rect
	area.add_child(forma)
	go.add_child(area)
	var r := Registro.new()
	r.avisos = avisos
	go.add_child(r)
	escena.add_child(go)
	return go


## Punto de la ventana de un punto del mundo: el evento llega en coordenadas de ventana y Godot lo pasa al viewport
## con la transformación de escala (sin ventana, el viewport mide 2 × 2 y la ventana 64 × 64)
func _pantalla(mundo: Vector2) -> Vector2:
	return root.get_final_transform() * (root.get_canvas_transform() * mundo)


func _pulsa(mundo: Vector2, pulsado: bool, boton := MOUSE_BUTTON_LEFT, esPantalla := false) -> void:
	if pulsado:
		avisos.clear()
	var e := InputEventMouseButton.new()
	e.button_index = boton
	e.pressed = pulsado
	e.position = mundo if esPantalla else _pantalla(mundo)
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame


func _clic(mundo: Vector2, boton := MOUSE_BUTTON_LEFT) -> void:
	await _pulsa(mundo, true, boton)
	await _pulsa(mundo, false, boton)


func _comprueba(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		printerr("FALLO: " + msg)
