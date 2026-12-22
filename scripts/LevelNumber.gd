## Port de LevelNumber.cs.
## Opción de empezar o continuar del título: lee del progreso el último nivel cargado (y el último nivel de usuario
## de las preferencias) y escribe "Empezar el modo historia" o "Continuar en nivel N".
class_name LevelNumber
extends Node


## Start
func _ready() -> void:
	GameManager.currentLevel = PersistenceManager.instance.ultimoNivelCargado()
	GameManager.currentLevelLeidoDelProgreso = true
	if PlayerPrefs.HasKey("CurrentUserLevel"):
		GameManager.currentUserLevel = PlayerPrefs.GetInt("CurrentUserLevel")
	if GameManager.currentLevel > 1:
		TextMeshUnity.ponTexto(get_parent(), I18n.Fields["Title.StartAtLevelText.text.continueLevel"] + str(GameManager.currentLevel) + " -")
	else:
		TextMeshUnity.ponTexto(get_parent(), I18n.Fields["Title.StartAtLevelText.text.startStoryMode"]) # "- Empezar el modo historia -"
