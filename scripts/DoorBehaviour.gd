## Port de DoorBehaviour.cs (movimiento-jugador, design D6): puerta de un nivel (celda DR del CSV), instanciada por
## LevelManager desde su prefab. Cuando el jugador sube delante de una puerta, PlayerMovementCR lo lleva a la otra
## puerta del nivel, salvo que esta esté bloqueada por algo que tenga delante.
## El trigger de Unity es el Area2D hijo; el Animator (Door.controller) se hace a mano sobre el AnimationPlayer.
class_name DoorBehaviour
extends Sprite2D

var animator: AnimationPlayer

## True mientras hay algún collider dentro del trigger de la puerta (una roca, un enemigo...).
## Como la puerta no tiene Rigidbody2D, en Unity solo la bloquean objetos que sí lo tienen (rocas, demonios, santos,
## gárgolas y los personajes): los colliders estáticos de plataformas y terreno no generan eventos de trigger con ella.
## En Godot tampoco llegan al Area2D los StaticBody2D (terreno) ni los TileMapLayer; _cuenta deja la regla explícita.
## PlayerMovementCR lo consulta en la puerta de destino: si vale true, suena el aviso y no se cruza.
## Es estado de partida: solo lo cambia este script.
var isBlocked: bool = false

var objetosDelante: int = 0 # colliders que están ahora mismo dentro del trigger de la puerta

# Door.controller: DoorClosed --OpenTrigger--> DoorOpen --(tiempo de salida 0: al acabar un ciclo)--> DoorClosed
var _openTrigger: bool = false
var _tiempoAbierta: float = 0.0 # tiempo en DoorOpen


## Awake
func _ready() -> void:
	animator = get_node("AnimationPlayer")
	var trigger: Area2D = get_node("Area2D")
	trigger.body_entered.connect(_entra)
	trigger.body_exited.connect(_sale)
	trigger.area_entered.connect(_entra)
	trigger.area_exited.connect(_sale)


## OnTriggerEnter2D: cuenta el collider que entra y marca la puerta como bloqueada.
## Se cuenta lo que entra y sale en lugar de usar OnTriggerStay2D, que se ejecuta en cada paso de física.
func _entra(otro: Node) -> void:
	if not _cuenta(otro):
		return
	objetosDelante += 1
	isBlocked = true


## OnTriggerExit2D: descuenta el collider que sale y desbloquea la puerta solo cuando ya no queda ninguno delante.
## Godot también lo emite si el objeto se destruye, como Unity con Callbacks On Disable.
func _sale(otro: Node) -> void:
	if not _cuenta(otro):
		return
	objetosDelante = maxi(0, objetosDelante - 1)
	isBlocked = objetosDelante > 0


## Lo que genera eventos de trigger en Unity con una puerta (trigger sin Rigidbody2D): cuerpos con Rigidbody2D
## (AnimatableBody2D, que hereda de StaticBody2D) y triggers con Rigidbody2D (las rocas). No cuentan los
## StaticBody2D ni los TileMapLayer (colliders sin Rigidbody2D) ni las otras puertas (triggers sin Rigidbody2D)
func _cuenta(otro: Node) -> bool:
	if otro is Area2D:
		return not otro.get_parent().is_in_group("Door")
	return otro is AnimatableBody2D or otro is CharacterBody2D or otro is RigidBody2D


## Lanza la animación de apertura. La llama PlayerMovementCR en la puerta de origen al cruzarla.
func openDoor() -> void:
	_openTrigger = true #animator.SetTrigger(OpenTriggerHash)


## Máquina de estados de Door.controller, evaluada una vez por fotograma como el Animator de Unity
func _process(delta: float) -> void:
	if animator.current_animation == "DoorOpen":
		_tiempoAbierta += delta
		# Transición con tiempo de salida 0 y sin condiciones: vuelve a DoorClosed al terminar el primer ciclo
		if _tiempoAbierta >= animator.current_animation_length:
			animator.play("DoorClosed")
	elif _openTrigger:
		_openTrigger = false
		_tiempoAbierta = 0.0
		animator.play("DoorOpen")
