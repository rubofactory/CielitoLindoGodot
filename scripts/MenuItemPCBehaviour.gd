## Port de MenuItemPCBehaviour.cs.
## Latido de la opción de menú activa: si es GameManager.currentMenuItem, su escala crece hasta growFactor veces
## la inicial y vuelve a la inicial, a speed unidades de escala por segundo; si no, queda a la escala inicial.
## En Godot va en un nodo hijo del Node2D de la opción (su transform).
class_name MenuItemPCBehaviour
extends Node

@export var speed: float
var minSize: float
var maxSize: float
var nowSize: float
@export var growFactor: float
var growing: bool
@export var menuItem: GameManager.MenuItem

var transform: Node2D


## Start (se emula al final del fotograma de carga, como los Start de Main)
func _ready() -> void:
	transform = get_parent() as Node2D
	# el tamaño mínimo es el tamaño inicial en x (podría usarse y igualmente)
	minSize = transform.scale.x
	# el tamaño máximo será uno dado por un factor de dilatación
	maxSize = minSize * growFactor
	growing = true


## Update
func _process(delta: float) -> void:
	if menuItem == GameManager.currentMenuItem:
		nowSize = transform.scale.x
		if growing == true:
			if nowSize < maxSize:
				transform.scale = transform.scale + Vector2(speed, speed) * delta
			else:
				growing = false
		else:
			if nowSize > minSize:
				transform.scale = transform.scale - Vector2(speed, speed) * delta
			else:
				growing = true
	else:
		transform.scale = Vector2(minSize, minSize)
