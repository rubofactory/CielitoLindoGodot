## Port de TerrainBehaviour.cs (elementos-de-nivel): bloque de terreno (código T del CSV) que el jugador rompe con
## la guadaña. LevelManager lo instancia en cada celda de terreno, lo registra en terrainInstancesList y lo destruye
## al limpiar el nivel.
class_name TerrainBehaviour
extends Sprite2D

## Efecto de explosión que se instancia en la posición del terreno al disolverse. Sus partículas se borran solas al
## terminar (Stop Action = Destroy). Si está vacío, el terreno se rompe sin efecto
@export var explosionPrefab: PackedScene


## Rompe el terreno: suena el golpe, instancia explosionPrefab y se desactiva. La llama PlayerMovementCR cuando el
## jugador ataca un terreno adyacente; el jugador avanza a su celda mientras tanto.
## Solo se desactiva, no se destruye: lo destruye LevelManager al limpiar el nivel.
## gameObject.SetActive(false) se imita ocultándolo y deshabilitando su proceso: el StaticBody2D hijo sale en el
## acto del espacio de física (disable_mode REMOVE), así que los rayos ya no lo ven, y el Animator se para
func Dissolve() -> void:
	AudioManager.PlayTerrainHit()
	if explosionPrefab != null:
		var explosion := explosionPrefab.instantiate() as Node2D
		explosion.position = global_position
		explosion.rotation = global_rotation
		# Instantiate sin padre: a la raíz de la escena, como las demás instancias del nivel (al final de Main)
		get_parent().add_child(explosion)
	else:
		push_warning("TerrainBehaviour: explosionPrefab sin asignar en " + name)
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
