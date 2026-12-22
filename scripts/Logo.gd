## Escena Logo. No es un script del original: hereda el atajo de desarrollo de la antigua escena provisional
## Arranque (design D6 de menus). En las ejecuciones de depuración, con el argumento de usuario
## --pantalla=partida|selector|editor tras --, entra directamente en Main en esa pantalla, como darle a Play en el
## editor de Unity con Main abierta (bloque #if UNITY_EDITOR de LevelManager.Start): lee el último nivel guardado
## y no hace el fundido del logo.
##   godot --path . -- --pantalla=selector
## En la versión publicada no hace nada y el logo funciona como en Unity.
class_name Logo
extends Node2D

const MAIN := "Main"


func _ready() -> void:
	var pantalla := PantallaPedida(OS.get_cmdline_user_args())
	if pantalla < 0 or not OS.is_debug_build():
		return
	get_node("FadeMask/LogoMaskFade").process_mode = Node.PROCESS_MODE_DISABLED
	if not GameManager.currentLevelLeidoDelProgreso and not GameManager.arcadeMode:
		GameManager.currentLevel = PersistenceManager.instance.ultimoNivelCargado()
		GameManager.currentLevelLeidoDelProgreso = true
	GameManager.currentGameState = pantalla as GameManager.GameState
	SceneManager.LoadScene(MAIN)


## Estado de juego según --pantalla=partida|selector|editor; -1 si no se pide ninguna pantalla.
## Una pantalla desconocida entra en partida, con aviso.
static func PantallaPedida(args: PackedStringArray) -> int:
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
					push_warning("Logo: pantalla desconocida %s; se entra en partida" % a)
					return GameManager.GameState.InGame
	return -1
