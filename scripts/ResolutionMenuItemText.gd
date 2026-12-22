## Port de ResolutionMenuItemText.cs.
## Texto de la opción de resolución en Opciones: "- <etiqueta traducida>: <ancho>x<alto> -", actualizado cuando
## cambia la resolución. Pulsarla con el ratón pasa a la escala siguiente.
class_name ResolutionMenuItemText
extends Node

@export var I18nKey: String = "Options.ResolutionText.text.resolution"
var etiqueta: String
var anchoMostrado: int = -1
var altoMostrado: int = -1


## Awake + Start
func _ready() -> void:
	etiqueta = I18n.Fields.get(I18nKey, I18nKey)


## Update
func _process(_delta: float) -> void:
	var ancho := ResolutionSettings.Ancho()
	var alto := ResolutionSettings.Alto()
	if ancho != anchoMostrado or alto != altoMostrado:
		anchoMostrado = ancho
		altoMostrado = alto
		TextMeshUnity.ponTexto(get_parent(), "- " + etiqueta + ": " + str(ancho) + "x" + str(alto) + " -")


func OnMouseDown() -> void:
	GameManager.currentMenuItem = GameManager.MenuItem.Options_Resolution
	AudioManager.PlayMenuClip()
	ResolutionSettings.Cambiar(1)
