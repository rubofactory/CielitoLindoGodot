## Port de LevelEditorBrush.cs: botón de la paleta del editor de niveles (estado InLevelEditor de Main).
## Al pulsarlo, fija la brocha activa en LevelEditorManager.selectedBrush y mueve el selector encima para marcarla.
## Es un nodo hermano del BoxCollider2DRaton del GameObject, que le reparte OnMouseDown.
class_name LevelEditorBrush
extends Node

## Brocha que activa este botón. Los límites de colocación (un jugador, un co-jugador, dos puertas) no se
## comprueban aquí, sino al pintar en LevelEditorManager.
@export var brush: LevelEditorManager.Brush
## Marcador visual que se coloca sobre la brocha seleccionada.
@export var selector: Node2D


## Al pulsar el collider con el ratón, selecciona esta brocha y coloca el selector sobre ella.
func OnMouseDown() -> void:
	LevelEditorManager.selectedBrush = brush

	# Posicionamos el selector sobre la brocha
	if selector != null:
		selector.global_position = (get_parent() as Node2D).global_position
		selector.global_rotation = 0.0
	else:
		push_warning("LevelEditorBrush: falta asignar el selector en " + get_parent().name)
