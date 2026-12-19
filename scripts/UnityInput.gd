## Emula los ejes virtuales del Input Manager de Unity (ProjectSettings/InputManager.asset del original).
## Autoload "UnityInput": Input.GetAxis("Horizontal") de C# -> UnityInput.GetAxis("Horizontal").
## Las teclas sueltas no pasan por aquí: Input.GetKeyDown(KeyCode.R) -> Input.is_action_just_pressed("R").
##
## Por cada eje, como Unity con varias entradas del mismo nombre, el valor final es el de mayor valor
## absoluto entre:
##   - teclado (tipo 0): acciones "<eje>-"/"<eje>+" con sensibilidad 3, gravedad 3, snap y zona muerta 0,001
##   - mando (tipo 2): stick izquierdo en crudo, zona muerta 0,19 (vertical invertido: arriba = +1)
extends Node

const SENSIBILIDAD_TECLADO: float = 3.0
const GRAVEDAD_TECLADO: float = 3.0
const MUERTA_TECLADO: float = 0.001
const MUERTA_MANDO: float = 0.19

# Ejes del original: nombre -> eje de mando de Godot y si se invierte
const EJES := {
	"Horizontal": {"joy": JOY_AXIS_LEFT_X, "invertir": false},
	"Vertical": {"joy": JOY_AXIS_LEFT_Y, "invertir": true},
}

var _teclado: Dictionary = {}   # nombre -> valor suavizado del teclado


func _init() -> void:
	# Antes que cualquier otro nodo, como Unity actualiza la entrada antes de Update
	process_priority = -1000
	for eje: String in EJES:
		_teclado[eje] = 0.0


func _process(delta: float) -> void:
	_actualizar(delta)


## Avanza el suavizado del teclado. Separado de _process para poder probarlo con un delta fijo.
func _actualizar(delta: float) -> void:
	for eje: String in EJES:
		var objetivo: float = _objetivo_teclado(eje)
		var valor: float = _teclado[eje]
		if objetivo != 0.0:
			# snap: al pulsar la dirección contraria se salta a 0 antes de cambiar de sentido
			if valor != 0.0 and signf(valor) != signf(objetivo):
				valor = 0.0
			valor = move_toward(valor, objetivo, SENSIBILIDAD_TECLADO * delta)
		else:
			valor = move_toward(valor, 0.0, GRAVEDAD_TECLADO * delta)
		_teclado[eje] = valor


func _objetivo_teclado(eje: String) -> float:
	return (1.0 if Input.is_action_pressed(eje + "+") else 0.0) - (1.0 if Input.is_action_pressed(eje + "-") else 0.0)


## Equivale a Input.GetAxis(nombre) de Unity.
func GetAxis(nombre: String) -> float:
	if not EJES.has(nombre):
		push_error("UnityInput.GetAxis: eje desconocido '%s'" % nombre)
		return 0.0
	var tecla: float = _teclado[nombre]
	if absf(tecla) < MUERTA_TECLADO:
		tecla = 0.0
	return _mayor_absoluto(tecla, _mando(nombre))


## Equivale a Input.GetAxisRaw(nombre) de Unity: teclado sin suavizado (-1, 0, 1) y mando sin zona muerta suavizada.
func GetAxisRaw(nombre: String) -> float:
	if not EJES.has(nombre):
		push_error("UnityInput.GetAxisRaw: eje desconocido '%s'" % nombre)
		return 0.0
	return _mayor_absoluto(_objetivo_teclado(nombre), _mando(nombre))


func _mando(nombre: String) -> float:
	var mejor := 0.0
	for dispositivo in Input.get_connected_joypads():
		mejor = _mayor_absoluto(mejor, filtrar_mando(nombre, Input.get_joy_axis(dispositivo, EJES[nombre]["joy"])))
	return mejor


## Valor crudo del stick -> valor del eje de Unity (inversión y zona muerta).
func filtrar_mando(nombre: String, crudo: float) -> float:
	var v := -crudo if EJES[nombre]["invertir"] else crudo
	return 0.0 if absf(v) < MUERTA_MANDO else v


func _mayor_absoluto(a: float, b: float) -> float:
	return a if absf(a) >= absf(b) else b
