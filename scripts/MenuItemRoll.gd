## Port de MenuItemRoll.cs (design D2 de menus).
## Navegación con teclado y mando de todos los menús: una máquina de estados sobre GameManager.currentMenuItem,
## filtrada por GameManager.currentGameState. Arriba y abajo mueven la selección, Enter (o el botón principal)
## la activa, y en algunos menús izquierda y derecha cambian de columna. Entre dos acciones pasan al menos
## waitingSecondsInMenuMovement segundos.
## Singleton DontDestroyOnLoad: el primero (el de Title) se mueve a la raíz del árbol y sobrevive a los cambios de
## escena; los de las siguientes cargas de Title se destruyen. Como en Unity, no existe antes del primer título.
class_name MenuItemRoll
extends Node

## Instancia única del MenuItemRoll
static var instance: MenuItemRoll

var inputAxisThreshold: float = 0.5

var initialtime: float = 0
var waitingSecondsInMenuMovement: float = 0.25


## Awake: patrón singleton con DontDestroyOnLoad
func _ready() -> void:
	if instance != null and is_instance_valid(instance) and instance != self:
		# ...si existe destruimos la instancia y salimos. Solo puede haber una instancia de MenuItemRoll
		queue_free()
		return
	# establecemos la referencia estática a este objeto
	instance = self
	# Mantenemos el objeto vivo entre diferentes cargas de escena
	_dontDestroyOnLoad.call_deferred()


func _dontDestroyOnLoad() -> void:
	var raiz := get_tree().root
	if get_parent() != raiz:
		reparent(raiz)


## Update
func _process(_delta: float) -> void:
	if GameManager.time > initialtime + waitingSecondsInMenuMovement:
		var downMenuAction := Input.is_action_just_pressed("DownArrow") or _eje("Vertical") < -inputAxisThreshold
		var upMenuAction := Input.is_action_just_pressed("UpArrow") or _eje("Vertical") > inputAxisThreshold
		var accessMenuAction := Input.is_action_just_pressed("KeypadEnter") or Input.is_action_just_pressed("Return") \
				or Input.is_action_just_pressed("Fire1")
		var rightMenuAction := Input.is_action_just_pressed("RightArrow") or _eje("Horizontal") > inputAxisThreshold
		# En el original la izquierda usa GetKey (mantener), no GetKeyDown
		var leftMenuAction := Input.is_action_pressed("LeftArrow") or _eje("Horizontal") < -inputAxisThreshold

		if downMenuAction or upMenuAction or accessMenuAction or rightMenuAction or leftMenuAction:
			initialtime = GameManager.time # si hacemos alguna acción reseteamos el contador de tiempo de acción

		match GameManager.currentMenuItem:
			GameManager.MenuItem.StartAtLevel:
				if GameManager.currentGameState == GameManager.GameState.InTitle: # todo esto se ejecuta si estamos en la escena de título
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.SelectLevel
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Info
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.arcadeMode = false # modo historia
						var delayCarga := 0.5
						if GameManager.currentLevel == 1:
							GameManager.currentGameState = GameManager.GameState.InIntro
							CargarEscena("Intro10", delayCarga)
						elif GameManager.currentLevel > 1:
							GameManager.currentGameState = GameManager.GameState.InGame
							CurtainsManager.instance.closeCurtains(CurtainsManager.defaultCurtainsSpeed)
							CargarEscena("Main", 1.0)
					elif Input.is_action_just_pressed("D"): # con la tecla D activamos y desactivamos la depuración
						GameManager.debugMode = not GameManager.debugMode
			GameManager.MenuItem.SelectLevel:
				if GameManager.currentGameState == GameManager.GameState.InTitle:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.ArcadeMode
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.StartAtLevel
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.arcadeMode = false
						GameManager.currentGameState = GameManager.GameState.InLevelSelector
						CurtainsManager.instance.closeCurtains(CurtainsManager.defaultCurtainsSpeed)
						CargarEscena("Main", 1.0)
			GameManager.MenuItem.ArcadeMode:
				if GameManager.currentGameState == GameManager.GameState.InTitle:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						# en la versión Lite el editor está oculto (DisableInLiteVersion): se salta a Opciones
						if GameManager.gameLicense == GameManager.GameLicense.Pay:
							GameManager.currentMenuItem = GameManager.MenuItem.LevelEditor
						else:
							GameManager.currentMenuItem = GameManager.MenuItem.Options
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.SelectLevel
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						# el arcade empieza siempre en el nivel 1 y sin intro: LevelManager lee arcadeMode al cargar Main
						GameManager.arcadeMode = true
						GameManager.currentGameState = GameManager.GameState.InGame
						CurtainsManager.instance.closeCurtains(CurtainsManager.defaultCurtainsSpeed)
						CargarEscena("Main", 1.0)
			GameManager.MenuItem.LevelEditor:
				if GameManager.currentGameState == GameManager.GameState.InTitle:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.ArcadeMode
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.arcadeMode = false
						GameManager.currentGameState = GameManager.GameState.InLevelEditor
						CurtainsManager.instance.closeCurtains(CurtainsManager.defaultCurtainsSpeed)
						CargarEscena("Main", 1.0)
			GameManager.MenuItem.Options:
				if GameManager.currentGameState == GameManager.GameState.InTitle:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Info
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						if GameManager.gameLicense == GameManager.GameLicense.Pay:
							GameManager.currentMenuItem = GameManager.MenuItem.LevelEditor
						else:
							GameManager.currentMenuItem = GameManager.MenuItem.ArcadeMode
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentGameState = GameManager.GameState.InOptions
						CargarEscena("Options", 0.25)
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language
			GameManager.MenuItem.Options_Language:
				if GameManager.currentGameState == GameManager.GameState.InOptions: # escena de opciones
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Resolution
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Back
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentGameState = GameManager.GameState.InLanguageSelection
						CargarEscena("Language", 0.25)
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Castellano
			GameManager.MenuItem.Options_Language_Castellano:
				if GameManager.currentGameState == GameManager.GameState.InLanguageSelection: # escena de selección de idioma
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Portugues
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Back
					elif accessMenuAction:
						_eligeIdioma("ES")
			GameManager.MenuItem.Options_Language_Portugues:
				if GameManager.currentGameState == GameManager.GameState.InLanguageSelection:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Francais
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Castellano
					elif rightMenuAction or leftMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Italiano
					elif accessMenuAction:
						_eligeIdioma("PT")
			GameManager.MenuItem.Options_Language_Italiano:
				if GameManager.currentGameState == GameManager.GameState.InLanguageSelection:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_English
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Castellano
					elif rightMenuAction or leftMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Portugues
					elif accessMenuAction:
						_eligeIdioma("IT")
			GameManager.MenuItem.Options_Language_Francais:
				if GameManager.currentGameState == GameManager.GameState.InLanguageSelection:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Back
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Portugues
					elif rightMenuAction or leftMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_English
					elif accessMenuAction:
						_eligeIdioma("FR")
			GameManager.MenuItem.Options_Language_English:
				if GameManager.currentGameState == GameManager.GameState.InLanguageSelection:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Back
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Italiano
					elif rightMenuAction or leftMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Francais
					elif accessMenuAction:
						_eligeIdioma("EN")
			GameManager.MenuItem.Options_Language_Back:
				if GameManager.currentGameState == GameManager.GameState.InLanguageSelection:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Castellano
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language_Francais
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentGameState = GameManager.GameState.InOptions
						CargarEscena("Options", 0.25)
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language
			GameManager.MenuItem.Options_Resolution:
				if GameManager.currentGameState == GameManager.GameState.InOptions:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_DeleteProgress
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language
					elif rightMenuAction or accessMenuAction:
						AudioManager.PlayMenuClip()
						# derecha o Enter: siguiente resolución, más baja (da la vuelta al llegar a la más baja)
						ResolutionSettings.Cambiar(1)
					elif leftMenuAction:
						AudioManager.PlayMenuClip()
						ResolutionSettings.Cambiar(-1)
			GameManager.MenuItem.Options_DeleteProgress:
				if GameManager.currentGameState == GameManager.GameState.InOptions:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Back
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Resolution
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentGameState = GameManager.GameState.InOptions
						CargarEscena("DeleteProgress", 0.25)
						GameManager.currentMenuItem = GameManager.MenuItem.Options_DeleteProgress_NO
			GameManager.MenuItem.Options_DeleteProgress_NO:
				if GameManager.currentGameState == GameManager.GameState.InOptions:
					if rightMenuAction or leftMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_DeleteProgress_YES
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentGameState = GameManager.GameState.InOptions
						CargarEscena("Options", 0.25)
						GameManager.currentMenuItem = GameManager.MenuItem.Options_DeleteProgress
			GameManager.MenuItem.Options_DeleteProgress_YES:
				if GameManager.currentGameState == GameManager.GameState.InOptions:
					if rightMenuAction or leftMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_DeleteProgress_NO
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentGameState = GameManager.GameState.InTitle
						BorraProgresoDeNivelesYCargaEscena("Title", 0.5)
						GameManager.currentMenuItem = GameManager.MenuItem.StartAtLevel
			GameManager.MenuItem.Options_Back:
				if GameManager.currentGameState == GameManager.GameState.InOptions:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_Language
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options_DeleteProgress
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentGameState = GameManager.GameState.InTitle
						CargarEscena("Title", 0.25)
						GameManager.currentMenuItem = GameManager.MenuItem.Options
			GameManager.MenuItem.Info:
				if GameManager.currentGameState == GameManager.GameState.InTitle:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.StartAtLevel
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.Options
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentGameState = GameManager.GameState.InCredits
						CargarEscena("InfoScrolled", 0.25)
						GameManager.currentMenuItem = GameManager.MenuItem.Info_Back
			GameManager.MenuItem.Info_Back:
				if GameManager.currentGameState == GameManager.GameState.InCredits: # mostrando los créditos
					if accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentGameState = GameManager.GameState.InTitle
						CargarEscena("Title", 0.25)
						GameManager.currentMenuItem = GameManager.MenuItem.Info
			GameManager.MenuItem.ArcadeMode_Back:
				# escenas GameOver y EndingArcadeMode: LevelManager fija InCredits y esta opción al cargarlas
				if GameManager.currentGameState == GameManager.GameState.InCredits:
					if accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentGameState = GameManager.GameState.InTitle
						CargarEscena("Title", 0.25)
						GameManager.currentMenuItem = GameManager.MenuItem.ArcadeMode
			_:
				pass


## Input.GetAxis del autoload UnityInput (se busca por ruta: los scripts que construyen escenas con --script
## compilan este sin autoloads)
func _eje(nombre: String) -> float:
	var unityInput := get_node_or_null(^"/root/UnityInput")
	return unityInput.GetAxis(nombre) if unityInput != null else 0.0


## Rama de elegir un idioma (la misma para los cinco): lo guarda como preferencia, recarga los textos y vuelve al
## título con empezar seleccionado
func _eligeIdioma(codigo: String) -> void:
	AudioManager.PlayMenuClip()
	PlayerPrefs.SetString("Language", codigo)
	PlayerPrefs.Save()
	I18n.LoadLanguage()
	GameManager.currentGameState = GameManager.GameState.InTitle
	CargarEscena("Title", 0.25)
	GameManager.currentMenuItem = GameManager.MenuItem.StartAtLevel


## Corrutina CargarEscena: espera delayTime segundos y carga la escena
func CargarEscena(nombreEscena: String, delayTime: float) -> void:
	Invocacion.invoca(self, func(): SceneManager.LoadScene(nombreEscena), delayTime)


## Corrutina BorraProgresoDeNivelesYCargaEscena: espera delayTime segundos, borra el progreso y carga la escena
func BorraProgresoDeNivelesYCargaEscena(nombreEscena: String, delayTime: float) -> void:
	Invocacion.invoca(self, func():
		PersistenceManager.instance.BorraProgresoDeNiveles()
		SceneManager.LoadScene(nombreEscena), delayTime)
