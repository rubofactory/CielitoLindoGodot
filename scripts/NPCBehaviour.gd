## Port de NPCBehaviour.cs (elementos-de-nivel, design D2 y D3): superclase de los NPC que el jugador puede golpear,
## que son los demonios (DemonBehaviour), los santos (SaintBehaviour) y las gárgolas (GargoyleBehaviour).
## Así PlayerMovementCR y LevelManager los tratan igual, sin saber de qué tipo concreto son. También reúne lo que
## todos hacen igual: guardar sus componentes y prepararse para salir del nivel tras el golpe.
##
## El Rigidbody2D del original se imita con una simulación propia en _physics_process (design D3). Mientras está
## vivo, el NPC es Kinematic: lo mueve su script por transform, como el original. Tras el golpe, preparaSalidaDelNivel
## lo pasa a Dynamic y la simulación lo integra en el mismo orden que Box2D (b2Island::Solve), a 50 Hz:
##   - v += h·(g·gravityScale + F/m); ω += h·τ/I; las fuerzas y el par se borran tras el paso;
##   - v *= 1/(1 + h·linearDamping); ω *= 1/(1 + h·angularDamping);
##   - restricciones (constraints): la componente congelada no cambia;
##   - x += h·v; θ += h·ω.
## Los límites de Box2D (Max Translation Speed 100 u y Max Rotation Speed 360° por paso en Physics2DSettings) quedan
## muy por encima de lo que alcanza un NPC y no se imitan. Como el collider pasa a trigger, no hay contactos.
## La simulación trabaja en unidades de Unity (y hacia arriba, giro positivo antihorario).
## - Las corrutinas son funciones con await sobre _fotograma; se cortan al desactivarse el nodo (_generacion).
class_name NPCBehaviour
extends Sprite2D

const GRAVEDAD := Vector2(0, -9.81) # Physics2DSettings.m_Gravity del original
const Z_DEFAULT := 900 # capa de orden Default (índice 9 × 100, como en construir_prefabs_main.gd)
const LUZ_DEFAULT := 1 << 10 # bit de luz de la capa de orden Default (índice 9 + 1)

## Segundos entre el golpe y el inicio de la animación y el movimiento de muerte
@export var segundosPausaGolpe: float = 0.1
## Estado del Animator al que lleva IsHittedByDeath en el controlador del prefab (DemonHit, SaintHitted o
## GargoyleHitted); lo pone construir_prefabs_main.gd
@export var estadoDeGolpe: StringName = &""

@export_group("Rigidbody2D")
## m_Mass
@export var masa: float = 1.0
## m_LinearDamping
@export var amortiguacionLineal: float = 0.0
## m_AngularDamping
@export var amortiguacionAngular: float = 0.05
## m_GravityScale
@export var escalaGravedad: float = 1.0
## m_Constraints: FreezePositionX (bit 0), FreezePositionY (bit 1) y FreezeRotation (bit 2)
@export var restricciones: int = 0
## Tamaño del BoxCollider2D, en unidades: da la inercia de la caja (I = m·(w² + h²)/12)
@export var tamanoCaja: Vector2 = Vector2(2, 2)
@export_group("")

var cuerpo: CollisionObject2D
var animator: AnimationPlayer

## Indica si el NPC ya ha sido golpeado. Lo pone a true GoToHeavenOrHell para que el golpe solo se procese una vez.
## PlayerMovementCR lo consulta para no volver a detectar al NPC mientras se anima su muerte.
## Solo lo pueden cambiar esta clase y sus subclases (setter protegido por convención)
var hit: bool = false

## Estado del Rigidbody2D: Dynamic tras preparaSalidaDelNivel; antes, Kinematic
var dinamico: bool = false
## Velocidad lineal, en unidades de Unity por segundo
var velocidad: Vector2 = Vector2.ZERO
## Velocidad angular, en radianes por segundo (positiva antihoraria, como en Unity)
var velocidadAngular: float = 0.0
var _fuerza: Vector2 = Vector2.ZERO # AddForce en modo fuerza pendiente del siguiente paso
var _par: float = 0.0 # AddTorque pendiente del siguiente paso

var _generacion: int = 0

## Se emite al empezar cada Update. Las corrutinas lo esperan: solo avanzan mientras el nodo está activo y, si se
## libera, su espera desaparece con él (Unity las corta al desactivar o destruir)
signal _fotograma


## Awake: guarda las referencias a los nodos que usan todos los NPC. Las subclases que necesiten más lo
## sobrescriben y llaman a super()
func _ready() -> void:
	for hijo in get_children():
		if hijo is CollisionObject2D:
			cuerpo = hijo
	animator = get_node_or_null("AnimationPlayer")


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED:
		_generacion += 1


func _process(_delta: float) -> void:
	_fotograma.emit()
	Update()


## Update del original; las subclases lo sobrescriben
func Update() -> void:
	pass


func _physics_process(delta: float) -> void:
	if dinamico:
		pasoDeFisica(delta)


## Un paso del integrador de Box2D (ver la cabecera)
func pasoDeFisica(h: float) -> void:
	var inercia := masa * (tamanoCaja.x * tamanoCaja.x + tamanoCaja.y * tamanoCaja.y) / 12.0
	var v := velocidad + h * (GRAVEDAD * escalaGravedad + _fuerza / masa)
	var w := velocidadAngular + h * _par / inercia
	_fuerza = Vector2.ZERO
	_par = 0.0
	v *= 1.0 / (1.0 + h * amortiguacionLineal)
	w *= 1.0 / (1.0 + h * amortiguacionAngular)
	if restricciones & 1:
		v.x = 0.0
	if restricciones & 2:
		v.y = 0.0
	if restricciones & 4:
		w = 0.0
	velocidad = v
	velocidadAngular = w
	global_position += DeteccionRejilla.aGodot(h * v)
	rotation -= h * w # en Godot el giro positivo es horario


## Rigidbody2D.AddForce(fuerza, ForceMode2D.Impulse): cambia la velocidad al momento
func AddImpulse(impulso: Vector2) -> void:
	velocidad += impulso / masa


## Rigidbody2D.AddTorque(par) (modo fuerza): se aplica en el siguiente paso de física
func AddTorque(par: float) -> void:
	_par += par


## Pasos comunes al empezar a salir del nivel: lanza la animación de muerte, pasa el collider a trigger, deja que
## la física mueva el Rigidbody2D y lleva el nodo a la capa Default para que los rayos del jugador ya no lo vean
func preparaSalidaDelNivel() -> void:
	SetBoolIsHittedByDeath()
	# isTrigger = true: es como si desactiváramos el collider. Con la capa Default ya no lo ve ningún rayo ni el
	# trigger de las puertas (que solo mira las capas de los elementos)
	dinamico = true # activamos las físicas naturales del Rigidbody2D
	if cuerpo != null:
		cuerpo.collision_layer = 1 # capa Default: es fija en Unity, no hace falta buscarla por nombre


## animator.SetBool("IsHittedByDeath", true): en los tres controladores, la transición desde el estado de reposo
## no tiene tiempo de salida ni duración, así que pasa al estado de golpe en este mismo fotograma
func SetBoolIsHittedByDeath() -> void:
	if animator != null and animator.has_animation(estadoDeGolpe):
		animator.play(estadoDeGolpe)


## Saca al NPC del nivel tras recibir un golpe: los demonios y gárgolas caen al infierno y los santos suben al
## cielo. Solo actúa la primera vez y si puedeSerGolpeado lo permite; después marca hit y delega en iniciaMuerte.
## direction: sentido del golpe, 1 hacia la derecha y -1 hacia la izquierda (hacia donde mira el jugador).
## LevelManager.killAllDaemons pasa siempre 1
func GoToHeavenOrHell(direction: int) -> void:
	if hit or not puedeSerGolpeado():
		return
	hit = true # nos aseguramos de que este código solo corre una vez cuando le golpean
	iniciaMuerte(direction)


## Condición extra para aceptar el golpe. Por defecto siempre se acepta; GargoyleBehaviour la sobrescribe
func puedeSerGolpeado() -> bool:
	return true


## Sonido, animación y movimiento propios de cada NPC al morir. Se llama una sola vez, con hit ya a true
func iniciaMuerte(_direction: int) -> void:
	pass


## Desactiva el NPC cuando ya ha salido de la pantalla y descuenta demonsAlive, que comprueba si el nivel se ha
## completado. Las subclases lo programan con invoca(desactivaYRestaDemon, segundos)
func desactivaYRestaDemon() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	LevelManager.restaUnDemonYEvaluaEstado()


## MonoBehaviour.Invoke: llama a metodo pasados los segundos, en el mismo fotograma que _espera. Si el nodo se
## libera, no se llama (Destroy cancela el Invoke). En Unity seguiría aunque se desactivara el nodo; aquí se pausa,
## pero un NPC golpeado solo se desactiva en el propio desactivaYRestaDemon
func invoca(metodo: Callable, segundos: float) -> void:
	var fin := GameManager.time + segundos
	while true:
		await _fotograma
		if _cumplido(fin):
			break
	metodo.call()


## WaitForSeconds: Unity reanuda la corrutina en el primer fotograma cuyo Time.time llega al final de la espera,
## después de Update y antes del siguiente paso de física. Aquí se reanuda al empezar el _process de ese fotograma:
## los impulsos se aplican antes del mismo paso de física que en Unity. Los Update de los personajes (antes en el
## árbol) ya han corrido, como en Unity, y el Update propio de un NPC golpeado solo mira el salpicón.
## (El personaje usa el fotograma siguiente porque no tiene física.) false si la corrutina se ha cortado
func _espera(segundos: float, gen: int) -> bool:
	var fin := GameManager.time + segundos
	while true:
		await _fotograma
		if gen != _generacion:
			return false
		if _cumplido(fin):
			return true
	return false


## Time.time >= fin, con margen para el redondeo de la suma de los delta (5 × 0,02 puede quedar justo debajo de 0,1)
static func _cumplido(fin: float) -> bool:
	return GameManager.time >= fin - 1e-6
