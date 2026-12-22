## Port de StoryTextI18n.cs: escribe letra a letra, como una máquina de escribir, el texto traducido de
## storyTextKey en el Label (Text de uGUI) de su GameObject: espera 1 s y pone una letra nueva cada 0,07 s,
## empezando por el texto vacío. Se usa en Intro10, Intro20 e Intro30 (y en los finales).
class_name StoryTextI18n
extends Node

## Clave de I18n.Fields con el texto que se muestra
@export var storyTextKey: String

var _label: Label
var _espera: Timer


## Start
func _ready() -> void:
	_label = get_parent() as Label
	if _label == null:
		push_error("StoryTextI18n: falta el Label en " + get_parent().name)
		return
	_showTextLetterByLetter(1.0, 0.07)


## Corrutina: el Timer es hijo de este nodo, así que si la escena se va antes, la espera no vuelve (como
## StopCoroutine al destruir el MonoBehaviour)
func _showTextLetterByLetter(initialDelay: float, timeBetweenLetters: float) -> void:
	var storyText: String = I18n.Fields[storyTextKey]
	_espera = Timer.new()
	_espera.one_shot = true
	add_child(_espera)
	await _espera_(initialDelay)
	for i in storyText.length() + 1:
		_label.text = storyText.substr(0, i)
		await _espera_(timeBetweenLetters)


func _espera_(segundos: float) -> Signal:
	_espera.start(segundos)
	return _espera.timeout
