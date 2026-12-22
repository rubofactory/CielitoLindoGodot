## Port de RollingText.cs: el bloque de créditos sube 1,2 unidades por segundo desde y = -11 y vuelve a empezar al
## pasar de y = 34. Va en un nodo hijo del Node2D del GameObject (RollingTextSet), al que mueve.
class_name RollingText
extends Node

const PX := 16.0 # píxeles por unidad de Unity
const INICIO := -11.0
const FIN := 34.0

var _objeto: Node2D


## Start: transform.SetPositionAndRotation(new Vector3(0, -11, 0), identity)
func _ready() -> void:
	_objeto = get_parent() as Node2D
	_reinicia()


## Update
func _process(delta: float) -> void:
	_objeto.position.y -= 1.2 * delta * PX # en Godot la y crece hacia abajo
	_objeto.rotation = 0.0
	if y() > FIN:
		_reinicia()


## Altura en unidades de Unity
func y() -> float:
	return -_objeto.position.y / PX


func _reinicia() -> void:
	_objeto.position = Vector2(0, -INICIO * PX)
	_objeto.rotation = 0.0
