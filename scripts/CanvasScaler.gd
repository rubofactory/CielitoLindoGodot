## Port de CanvasScaler (uGUI) para la raíz Control de un CanvasLayer (design main-escena-y-niveles D8).
## Las posiciones y tamaños de los hijos están en unidades de la UI de Unity; este script escala la raíz:
## - ScaleWithScreenSize (match width): 1 unidad = anchura de pantalla / referenceResolution.x px.
## - ConstantPixelSize: 1 unidad = scaleFactor px reales de pantalla, aunque el stretch de Godot escale la imagen.
## Diferencia anotada: en Unity el Canvas Overlay cubre toda la pantalla, también las bandas negras de
## AspectUtility; aquí cubre el área 1.85:1 (la anchura de pantalla es la del área de juego).
class_name CanvasScaler
extends Control

enum ScaleMode { ConstantPixelSize, ScaleWithScreenSize }

@export var uiScaleMode: ScaleMode = ScaleMode.ScaleWithScreenSize
@export var referenceResolution: Vector2 = Vector2(800, 600)
@export var scaleFactor: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_ajusta)
	_ajusta()


func _ajusta() -> void:
	var base := get_viewport().get_visible_rect().size # tamaño base del proyecto (1332x720 con stretch canvas_items)
	var escala: float
	if uiScaleMode == ScaleMode.ScaleWithScreenSize:
		escala = base.x / referenceResolution.x
	else:
		# píxeles reales por píxel base del stretch
		var real := get_viewport().get_final_transform().get_scale().x
		escala = scaleFactor / real if real > 0 else scaleFactor
	position = Vector2.ZERO
	scale = Vector2.ONE * escala
	size = base / escala
