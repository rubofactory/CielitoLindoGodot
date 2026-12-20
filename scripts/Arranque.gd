## PROVISIONAL (design main-escena-y-niveles D9): escena de entrada hasta que se porten Logo y Title.
## Hace lo mismo que darle a Play en el editor de Unity con Main abierta (bloque #if UNITY_EDITOR de
## LevelManager.Start): lee el último nivel guardado y entra en Main jugando. Con el argumento de usuario
## --pantalla=selector o --pantalla=editor entra en esa pantalla:
##   godot --path . -- --pantalla=selector
## Salir al título desde Main vuelve aquí (SceneManager desvía Title a Arranque) y se entra otra vez.
## Al portar Title: borrar este script y la escena Arranque (ver .port/notas.md).
class_name Arranque
extends Node2D

const MAIN := "Main"


func _ready() -> void:
	if not GameManager.currentLevelLeidoDelProgreso and not GameManager.arcadeMode:
		GameManager.currentLevel = PersistenceManager.instance.ultimoNivelCargado()
		GameManager.currentLevelLeidoDelProgreso = true
	GameManager.currentGameState = PantallaPedida(OS.get_cmdline_user_args())
	SceneManager.LoadScene.call_deferred(MAIN)


## Estado de juego según --pantalla=partida|selector|editor (partida si no se indica o no se reconoce)
static func PantallaPedida(args: PackedStringArray) -> GameManager.GameState:
	for a in args:
		if a.begins_with("--pantalla="):
			match a.trim_prefix("--pantalla="):
				"selector":
					return GameManager.GameState.InLevelSelector
				"editor":
					return GameManager.GameState.InLevelEditor
				"partida":
					return GameManager.GameState.InGame
				_:
					push_warning("Arranque: pantalla desconocida %s; se entra en partida" % a)
	return GameManager.GameState.InGame
