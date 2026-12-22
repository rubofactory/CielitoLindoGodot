## Port de ApplicationQUIT.cs: Escape en el título cierra el juego.
class_name ApplicationQUIT
extends Node


## Update
func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("Escape"):
		get_tree().quit() # Application.Quit()
