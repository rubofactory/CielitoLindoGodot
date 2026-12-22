## Port de MenuItemI18n.cs: pone en el TextMesh de su GameObject el texto de una clave de I18n al empezar.
class_name MenuItemI18n
extends Node

@export var I18nKey: String # key del fichero de internacionalización que usará este item


## Start
func _ready() -> void:
	TextMeshUnity.ponTexto(get_parent(), I18n.Fields[I18nKey])
