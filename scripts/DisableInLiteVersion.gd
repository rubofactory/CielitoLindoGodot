## Port de DisableInLiteVersion.cs: desactiva su GameObject en la versión Lite (Free) y lo activa en la completa.
class_name DisableInLiteVersion
extends Node


## Start
func _ready() -> void:
	var go := get_parent() as CanvasItem
	if GameManager.gameLicense == GameManager.GameLicense.Pay:
		go.visible = true
		go.process_mode = Node.PROCESS_MODE_INHERIT
	elif GameManager.gameLicense == GameManager.GameLicense.Free:
		go.visible = false # SetActive(false)
		go.process_mode = Node.PROCESS_MODE_DISABLED
