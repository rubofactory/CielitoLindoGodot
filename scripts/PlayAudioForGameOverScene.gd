## Port de PlayAudioForGameOverScene.cs: pone en bucle la música de game over al cargar la escena GameOver.
class_name PlayAudioForGameOverScene
extends Node


## Start
func _ready() -> void:
	AudioManager.PlayGameOverMusic()
