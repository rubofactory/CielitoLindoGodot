## DestroyGameObject: lo llama un evento de animación (la luz de un santo que sube al cielo) para borrar su
## GameObject al terminar la animación. Destroy(gameObject) -> queue_free(), también al final del fotograma.
class_name DestroyGameObject
extends Node


## Destroy(gameObject): borra el nodo raíz del efecto, que es el que lleva este script
func Destroy() -> void:
	queue_free()
