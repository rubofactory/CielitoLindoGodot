## Fondo de la cámara de Unity (Camera.backgroundColor con Clear Flags = Solid Color).
## En Godot el color de fondo es global: la cámara activa lo fija al entrar en la escena.
## Además mantiene el tamaño ortográfico de Unity (el alto visible en unidades del mundo) aunque cambie el alto del
## área visible: el zoom del generador es para el alto base (720) y se multiplica por alto visible / 720. Solo
## cambia con la escala de resolución (ResolutionSettings), que dibuja a menos píxeles.
class_name CameraBackground
extends Camera2D

@export var backgroundColor: Color = Color(0.0189, 0.0189, 0.0189, 1)

var zoomBase := Vector2.ONE


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(backgroundColor, 1.0)) # el alfa de la cámara no se usa en pantalla
	zoomBase = zoom
	get_viewport().size_changed.connect(_ajustaZoom)
	_ajustaZoom()


func _ajustaZoom() -> void:
	var altoBase := float(ProjectSettings.get_setting("display/window/size/viewport_height"))
	zoom = zoomBase * (get_viewport().get_visible_rect().size.y / altoBase)
