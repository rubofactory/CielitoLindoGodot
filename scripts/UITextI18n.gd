## Port de UITextI18n.cs: pone en el texto de su nodo el valor de una clave de I18n en cada fotograma.
## En Godot va en un nodo hijo del Label (el GameObject con el componente Text).
class_name UITextI18n
extends Node

## Key I18n del Texto a mostrar
@export var I18nKey: String

var textComponent: Label


## Start
func _ready() -> void:
	textComponent = get_parent() as Label


## Update
func _process(_delta: float) -> void:
	textComponent.text = I18n.Fields[I18nKey]
