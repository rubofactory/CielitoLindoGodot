## Port de ColorController.cs.
## Tiñe de amarillo el sprite del GameObject al arrancar, para distinguir al co-jugador del jugador.
## En Godot es un nodo hijo del Sprite2D (el GameObject), para dejar el script de la raíz al movimiento.
## Está desactivado en el prefab Player; la instancia CoPlayer de Main lo activa.
## El color multiplica los colores de la textura, así que el sprite queda tintado, no relleno.
class_name ColorController
extends Node

## Behaviour.enabled: si es false no se ejecuta Start
@export var enabled: bool = true

var m_SpriteRenderer: Sprite2D


## Start
func _ready() -> void:
	if not enabled:
		return
	m_SpriteRenderer = get_parent() as Sprite2D
	# Color.yellow de Unity: (1, 0.92156863, 0.015686275, 1). SpriteRenderer.color no tiñe a los hijos: self_modulate
	m_SpriteRenderer.self_modulate = Color(1, 0.92156863, 0.015686275, 1)
