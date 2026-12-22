## Port de PlayAudioForArcadeModeEndingScene.cs: pone en bucle la música del final del modo arcade al cargar la
## escena EndingArcadeMode.
class_name PlayAudioForArcadeModeEndingScene
extends Node


## Start
func _ready() -> void:
	AudioManager.PlayArcadeModeEnding()
