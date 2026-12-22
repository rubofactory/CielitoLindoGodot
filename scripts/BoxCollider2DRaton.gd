## BoxCollider2D de un GameObject de menú para OnMouseDown (design D4 de menus). Unity manda OnMouseDown a todos
## los MonoBehaviour del GameObject cuyo collider está bajo el ratón al pulsar el botón izquierdo; aquí se llama a
## OnMouseDown de los nodos hermanos (los componentes del GameObject) que lo tienen.
## Con el cursor bloqueado (capturado), Unity toma el ratón en el centro de la pantalla: se usa el centro del
## viewport. Solo funciona si el GameObject está activo (el nodo procesa entrada) y el collider está activo
## (el generador no crea este nodo si estaba desactivado).
class_name BoxCollider2DRaton
extends Area2D


func _input(evento: InputEvent) -> void:
	var boton := evento as InputEventMouseButton
	if boton == null or not boton.pressed or boton.button_index != MOUSE_BUTTON_LEFT:
		return
	if contienePuntoDePantalla(puntoDelRaton(boton.position)):
		for c in get_parent().get_children():
			if c != self and c.has_method("OnMouseDown"):
				c.OnMouseDown()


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
