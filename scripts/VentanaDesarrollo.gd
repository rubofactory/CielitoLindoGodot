## Pone la ventana en modo ventana (1332×720) cuando el juego se lanza desde el editor de Godot.
## No existe en el original: en Unity se juega en la vista Game del editor.
## Las exportaciones arrancan a pantalla completa (display/window/size/mode = 3) y esto no hace nada.
## (Godot 4.8 no aplica las overrides ".editor"/".editor_runtime" a display/window/size/mode.)
extends Node


func _ready() -> void:
	if OS.has_feature("editor_runtime") and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var tam := Vector2i(1332, 720)
		DisplayServer.window_set_size(tam)
		var pantalla := DisplayServer.screen_get_usable_rect()
		DisplayServer.window_set_position(pantalla.position + Vector2i(Vector2(pantalla.size - tam) / 2.0))
