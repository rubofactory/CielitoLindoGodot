## TrailRenderer de Unity -> Line2D (design D4 de modo-arcade-y-finales). Va de hijo del nodo que deja el rastro
## (el Transform del TrailRenderer) y con top_level: sus puntos son posiciones globales.
## Como el TrailRenderer: el primer punto sigue al emisor en cada fotograma, se añade un vértice cuando el emisor
## se aleja más de minVertexDistance del último y cada vértice desaparece time segundos después de crearse.
## El degradado va de la cabeza (offset 0, el emisor) a la cola, como colorGradient.
## enabled = false oculta el rastro y borra sus vértices: al volver a activarlo no se dibuja el recorrido que
## hizo el emisor mientras estaba desactivado.
class_name EstelaUnity
extends Line2D

## TrailRenderer.time: segundos que dura cada vértice
@export var time: float = 1.0
## TrailRenderer.minVertexDistance, en píxeles de Godot
@export var minVertexDistance: float = 1.6

## Renderer.enabled
var enabled: bool = true:
	set(valor):
		enabled = valor
		visible = valor
		_vertices.clear()
		_tiempos.clear()
		clear_points()

var _vertices: PackedVector2Array = [] # vértices fijos, del más nuevo al más viejo
var _tiempos: PackedFloat64Array = [] # segundos de cada vértice (mismo orden)
var _reloj: float = 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform2D.IDENTITY


func _process(delta: float) -> void:
	_reloj += delta
	if not enabled:
		return
	var emisor := (get_parent() as Node2D).global_position
	# Los vértices caducados salen por la cola
	while not _tiempos.is_empty() and _reloj - _tiempos[_tiempos.size() - 1] >= time:
		_tiempos.remove_at(_tiempos.size() - 1)
		_vertices.remove_at(_vertices.size() - 1)
	if _vertices.is_empty() or emisor.distance_to(_vertices[0]) > minVertexDistance:
		_vertices.insert(0, emisor)
		_tiempos.insert(0, _reloj)
	var puntos := PackedVector2Array([emisor])
	puntos.append_array(_vertices)
	points = puntos


## Vértices fijos del rastro (sin la cabeza), para las pruebas
func numeroDeVertices() -> int:
	return _vertices.size()
