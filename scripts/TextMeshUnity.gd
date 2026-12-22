## Acceso al TextMesh de un GameObject portado por los generadores (construccion_comun.gd): Node2D con la escala
## de Unity > Node2D "TextMesh" > Label. Los componentes van en nodos hijos del Node2D raíz.
## El color y el texto se cambian en el Label; su LabelSettings se duplica la primera vez porque las instancias
## de una misma escena lo comparten (un subrecurso del .tscn), y en Unity cada TextMesh tiene su color.
class_name TextMeshUnity
extends RefCounted


## Label del TextMesh del GameObject go (el Node2D raíz)
static func label(go: Node) -> Label:
	var l := go.get_node_or_null("TextMesh/Label") as Label
	if l == null:
		push_error("TextMeshUnity: %s no tiene TextMesh" % go.name)
		return null
	if l.label_settings != null and not l.has_meta("ajustes_propios"):
		l.label_settings = l.label_settings.duplicate()
		l.set_meta("ajustes_propios", true)
	return l


## textMesh.color
static func color(go: Node) -> Color:
	var l := label(go)
	return l.label_settings.font_color if l != null else Color.WHITE


## textMesh.color = c
static func ponColor(go: Node, c: Color) -> void:
	var l := label(go)
	if l != null:
		l.label_settings.font_color = c


## textMesh.text = t
static func ponTexto(go: Node, t: String) -> void:
	var l := label(go)
	if l != null:
		l.text = t
