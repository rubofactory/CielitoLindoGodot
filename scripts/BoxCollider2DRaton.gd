## BoxCollider2D de un GameObject para OnMouseDown y OnMouseUp (design D4 de menus, D1 de editor-de-niveles).
## Como SendMouseEvents de Unity, cada pulsación del botón izquierdo va a un solo collider: el primero que encuentra
## el rayo desde la cámara, es decir, el de menor z de mundo (profundidad) entre los activos que contienen el punto;
## con empate, el primero en el árbol. Se llama a OnMouseDown de los nodos hermanos (los componentes del GameObject)
## que lo tienen, y al soltar el botón, esté donde esté el ratón, a su OnMouseUp.
## Con el cursor bloqueado (capturado), Unity toma el ratón en el centro de la pantalla: se usa el centro del
## viewport. Un GameObject inactivo no recibe clics: no cuenta un collider oculto o que no procesa. Un collider
## desactivado en el original no existe (el generador no crea este nodo).
class_name BoxCollider2DRaton
extends Area2D

const GRUPO := "BoxCollider2DRaton"

## z de mundo del collider en Unity (la cámara está en z = -10 mirando hacia +z: menos es más cerca). La ponen los
## generadores desde el volcado, y LevelEditorManager para lo colocado en la rejilla
@export var profundidad: float = 0.0

## Último evento ya repartido: todos los colliders reciben el mismo evento en _input y solo lo atiende el primero
static var _eventoRepartido: InputEvent
## Punto de pantalla de la última pulsación (Input.mousePosition durante OnMouseDown; el centro con el cursor
## capturado): EditorTileMap lo pasa a la celda pulsada
static var puntoPulsado: Vector2
## Collider que recibió el último OnMouseDown y recibirá el OnMouseUp; null si no hay botón pulsado sobre ninguno
static var _pulsado: BoxCollider2DRaton


func _ready() -> void:
	add_to_group(GRUPO)


func _input(evento: InputEvent) -> void:
	var boton := evento as InputEventMouseButton
	if boton == null or boton.button_index != MOUSE_BUTTON_LEFT or evento == _eventoRepartido:
		return
	_eventoRepartido = evento
	if boton.pressed:
		puntoPulsado = puntoDelRaton(boton.position)
		var destino := colliderBajoElPunto(get_tree(), puntoPulsado)
		_pulsado = destino
		if destino != null:
			destino.avisaAHermanos("OnMouseDown")
	else:
		var soltado := _pulsado
		_pulsado = null
		if is_instance_valid(soltado):
			soltado.avisaAHermanos("OnMouseUp")


## Collider activo de menor profundidad que contiene el punto de pantalla, o null si no hay ninguno
static func colliderBajoElPunto(arbol: SceneTree, punto: Vector2) -> BoxCollider2DRaton:
	var mejor: BoxCollider2DRaton = null
	for n in arbol.get_nodes_in_group(GRUPO):
		var c := n as BoxCollider2DRaton
		if c == null or not c.activo() or not c.contienePuntoDePantalla(punto):
			continue
		if mejor == null or c.profundidad < mejor.profundidad:
			mejor = c
	return mejor


## Como un GameObject activo en Unity: el nodo procesa y se ve
func activo() -> bool:
	return is_inside_tree() and can_process() and is_visible_in_tree()


## Llama a metodo en los nodos hermanos (los componentes del GameObject) que lo tienen
func avisaAHermanos(metodo: String) -> void:
	for c in get_parent().get_children():
		if c != self and c.has_method(metodo):
			c.call(metodo)


## Posición del ratón en la pantalla, o el centro del viewport si el cursor está capturado (bloqueado)
func puntoDelRaton(posicion: Vector2) -> Vector2:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return get_viewport().get_visible_rect().size / 2.0
	return posicion


## true si el punto de pantalla cae dentro del rectángulo del collider
func contienePuntoDePantalla(punto: Vector2) -> bool:
	var mundo := get_viewport().get_canvas_transform().affine_inverse() * punto
	for f in get_children():
		var forma := f as CollisionShape2D
		if forma == null or not (forma.shape is RectangleShape2D):
			continue
		var local := forma.global_transform.affine_inverse() * mundo
		var mitad: Vector2 = (forma.shape as RectangleShape2D).size / 2.0
		if absf(local.x) <= mitad.x and absf(local.y) <= mitad.y:
			return true
	return false
