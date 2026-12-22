## Port de UpdateCounters.cs: escribe los contadores de la partida del modo arcade (niveles superados y daemons
## eliminados) al cargar la escena. Vive en las escenas GameOver y EndingArcadeMode. Los valores no cambian con la
## escena abierta, así que se escriben una sola vez, sin _process.
class_name UpdateCounters
extends Node

## TextMesh con GameManager.arcadeModeLevelsCounter (el nodo de su GameObject)
@export var levelsCompletedText: Node
## TextMesh con GameManager.arcadeModeDaemonsCounter (el nodo de su GameObject)
@export var daemonsText: Node


## Start: escribe los dos contadores con su rótulo traducido. Las claves GameOver.* las comparten las dos escenas.
func _ready() -> void:
	if levelsCompletedText != null:
		TextMeshUnity.ponTexto(levelsCompletedText, I18n.Fields["GameOver.LevelsCompletedText.text"] + str(GameManager.arcadeModeLevelsCounter))
	else:
		push_warning("UpdateCounters: falta asignar levelsCompletedText")
	if daemonsText != null:
		TextMeshUnity.ponTexto(daemonsText, I18n.Fields["GameOver.DaemonsText.text"] + str(GameManager.arcadeModeDaemonsCounter))
	else:
		push_warning("UpdateCounters: falta asignar daemonsText")
