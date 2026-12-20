## Fondo de la cámara de Unity (Camera.backgroundColor con Clear Flags = Solid Color).
## En Godot el color de fondo es global: la cámara activa lo fija al entrar en la escena.
class_name CameraBackground
extends Camera2D

@export var backgroundColor: Color = Color(0.0189, 0.0189, 0.0189, 1)


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(backgroundColor, 1.0)) # el alfa de la cámara no se usa en pantalla
