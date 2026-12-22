## Port de PlayAudioForScene.cs: pone la música del título si no está sonando ya.
class_name PlayAudioForScene
extends Node


## Start
func _ready() -> void:
	if AudioManager.instance == null: return
	if not AudioManager.instance.isPlayingTitleMusicClip:
		AudioManager.PlayTitleMusic()
