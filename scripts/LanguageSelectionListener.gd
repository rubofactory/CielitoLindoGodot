## Port de LanguageSelectionListener.cs.
## Opción de un idioma en la pantalla de idioma: al pulsarla con el ratón guarda el idioma como preferencia,
## recarga los textos y carga la escena destino medio segundo después. gameState no se usa, como en el original.
class_name LanguageSelectionListener
extends Node

@export var languageISOCode: String
## Escena destino
@export var nombreEscenaParaCargar: String = "Main"
## Estado de juego destino (sin uso en el original)
@export var gameState: GameManager.GameState

var delayCarga: float = 0.5


func OnMouseDown() -> void:
	AudioManager.PlayMenuClip()
	# Guardamos en las preferencias del jugador el código del idioma
	PlayerPrefs.SetString("Language", languageISOCode)
	PlayerPrefs.Save()
	I18n.LoadLanguage()
	Invocacion.invoca(self, CargarEscenaMarcada, delayCarga)


func CargarEscenaMarcada() -> void:
	SceneManager.LoadScene(nombreEscenaParaCargar)
