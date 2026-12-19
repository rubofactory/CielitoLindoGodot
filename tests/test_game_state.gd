## Estado de juego (spec game-state).
## Uso: godot --headless --path . --script res://tests/test_game_state.gd -- <nivelMax esperado>
## El nivel máximo esperado lo calcula aparte un script Python sobre el CSV del original.
extends SceneTree

var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	# Valores iniciales (antes de que nada los cambie)
	_igual(GameManager.currentGameState, GameManager.GameState.InTitle, "currentGameState")
	_igual(GameManager.currentMenuItem, GameManager.MenuItem.StartAtLevel, "currentMenuItem")
	_igual(GameManager.currentLevel, 1, "currentLevel")
	_igual(GameManager.currentUserLevel, 1, "currentUserLevel")
	_igual(GameManager.nivelMin, 1, "nivelMin")
	_igual(GameManager.players, 1, "players")
	_igual(GameManager.pcControlsInfo, GameManager.PCControlsInfo.None, "pcControlsInfo")
	_igual(GameManager.curtainIndex, 0, "curtainIndex")
	_igual(GameManager.arcadeMode, false, "arcadeMode")
	_igual(GameManager.gameOver, false, "gameOver")
	_igual(GameManager.arcadeModeLevelsCounter, 0, "arcadeModeLevelsCounter")
	_igual(GameManager.arcadeModeDaemonsCounter, 0, "arcadeModeDaemonsCounter")
	_igual(GameManager.arcadeModeThundersAvailable, 0, "arcadeModeThundersAvailable")
	_igual(GameManager.numberOfLevelsToObtainThunder, 10, "numberOfLevelsToObtainThunder")
	_igual(GameManager.nivelMaxInFreeMode, 50, "nivelMaxInFreeMode")
	_igual(GameManager.userLevelMax, 200, "userLevelMax")
	_igual(GameManager.gamePlatform, GameManager.GamePlatform.PC, "gamePlatform")
	_igual(GameManager.gameLicense, GameManager.GameLicense.Pay, "gameLicense sin etiqueta cielito_lite")

	# Valores numéricos de los enums (iguales al C#)
	_igual(GameManager.MenuItem.ArcadeMode, 18, "MenuItem.ArcadeMode")
	_igual(GameManager.MenuItem.ArcadeMode_Back, 19, "MenuItem.ArcadeMode_Back")
	_igual(GameManager.MenuItem.Options_Resolution, 20, "MenuItem.Options_Resolution")
	_igual(GameManager.MenuItem.None, 10, "MenuItem.None")
	_igual(GameManager.MenuItem.Options_Language_Back, 17, "MenuItem.Options_Language_Back")
	_igual(GameManager.GameState.InLanguageSelection, 7, "GameState.InLanguageSelection")
	_igual(GameManager.PCControlsInfo.None, 3, "PCControlsInfo.None")
	_igual(GameInputManager.PlayerControlID.NoControlForPlayer, 2, "PlayerControlID.NoControlForPlayer")
	_igual(LevelManager.LevelRanking.NotRanked, 3, "LevelRanking.NotRanked")
	_igual(LevelManager.LevelResolution.NotPlayed, 2, "LevelResolution.NotPlayed")

	# Awake del autoload
	_igual(GameManager.debugMode, OS.is_debug_build(), "debugMode = OS.is_debug_build()")
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_igual(GameManager.nivelMax, args[0].to_int(), "nivelMax (calculado aparte sobre el CSV)")
	else:
		_comprobar(false, "falta el nivelMax esperado como argumento")

	# Control del jugador
	GameManager.currentGameState = GameManager.GameState.InGame
	GameManager.setPlayerControlIDToMainPlayer()
	GameManager.swapPlayerControlID()
	_igual(GameManager.playerControlID, GameInputManager.PlayerControlID.CoPlayer, "intercambio a CoPlayer")
	GameManager.swapPlayerControlID()
	_igual(GameManager.playerControlID, GameInputManager.PlayerControlID.MainPlayer, "intercambio a MainPlayer")
	GameManager.setPlayerControlIDToNoControl()
	GameManager.swapPlayerControlID()
	_igual(GameManager.playerControlID, GameInputManager.PlayerControlID.NoControlForPlayer, "intercambio sin control no cambia")

	# Fuera de InGame, el Update quita el control en cada fotograma
	GameManager.currentGameState = GameManager.GameState.InTitle
	GameManager.setPlayerControlIDToMainPlayer()
	await process_frame
	await process_frame
	_igual(GameManager.playerControlID, GameInputManager.PlayerControlID.NoControlForPlayer, "fuera de InGame nadie tiene el control")

	# El estado se conserva al cambiar de escena
	GameManager.currentLevel = 7
	var escena := PackedScene.new()
	var nodo := Node.new()
	escena.pack(nodo)
	nodo.free()
	change_scene_to_packed(escena)
	await process_frame
	await process_frame
	_igual(GameManager.currentLevel, 7, "currentLevel tras cambiar de escena")

	print("test_game_state: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func _igual(valor: Variant, esperado: Variant, texto: String) -> void:
	_comprobar(valor == esperado, "%s = %s (esperado %s)" % [texto, valor, esperado])


func _comprobar(ok: bool, texto: String) -> void:
	if not ok:
		_fallos += 1
		printerr("FALLO ", texto)
