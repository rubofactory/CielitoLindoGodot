## Port de DebugMode.cs: pulsar con el ratón el título del juego enciende el modo de depuración.
## En el título del original su collider está desactivado, así que no llega a usarse.
class_name DebugMode
extends Node


func OnMouseDown() -> void:
	GameManager.debugMode = true
