## Port de OpenCourtainsOnSceneLoad.cs: al llegar al título desde la partida (con el telón cerrado), abre el telón.
## En Unity tiene DefaultExecutionOrder(-100) para ir antes que los demás Start; aquí el Start se emula al final
## del fotograma de carga, cuando el CurtainsManager (de la escena o el persistente) ya está registrado.
class_name OpenCourtainsOnSceneLoad
extends Node


func _ready() -> void:
	Start.call_deferred()


func Start() -> void:
	if GameManager.loadSceneFromGame:
		GameManager.loadSceneFromGame = false
		CurtainsManager.instance.openCurtains(CurtainsManager.defaultCurtainsSpeed)
