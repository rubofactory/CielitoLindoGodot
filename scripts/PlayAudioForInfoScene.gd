## Port de PlayAudioForInfoScene.cs: pone la música del editor de niveles al cargar la escena de créditos
## (InfoScrolled), siempre desde el principio, aunque viniera sonando la del título.
class_name PlayAudioForInfoScene
extends Node


## Start
func _ready() -> void:
	AudioManager.PlayLevelEditorMusic()
