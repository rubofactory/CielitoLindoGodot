## ParticleSystem de Unity reducido a lo que usan los efectos del juego (elementos-de-nivel, design D6): la
## explosión del terreno y los dos salpicones de lava. Emisión continua por tiempo durante `duracion` sin bucle,
## forma cono, vida, velocidad, tamaño y color iniciales constantes, modificador de gravedad, tamaño a lo largo de
## la vida y Stop Action = Destroy (se borra cuando termina la emisión y muere la última partícula).
## El renderer del original (malla de cubo o billboard con Sprites-Default, sin textura) se ve en la cámara
## ortográfica como un cuadrado del color inicial: se dibuja así con _draw. Las magnitudes van en unidades de Unity.
class_name ParticulasUnity
extends Node2D

const PX: float = 16.0 # píxeles por unidad de Unity
const GRAVEDAD: float = 9.81 # Physics.gravity del original (0, -9.81, 0)

## main.duration (lengthInSec), en segundos
@export var duracion: float = 1.0
## emission.rateOverTime: partículas por segundo
@export var ritmo: float = 10.0
## main.startLifetime, en segundos
@export var vida: float = 1.0
## main.startSpeed, en unidades por segundo
@export var velocidad: float = 5.0
## main.startSize, en unidades
@export var tamano: float = 1.0
## main.startColor
@export var color: Color = Color.WHITE
## main.gravityModifier
@export var gravedad: float = 0.0
## main.maxParticles
@export var maxParticulas: int = 1000
## shape.angle del cono, en grados
@export var anguloCono: float = 25.0
## shape.radius del cono, en unidades
@export var radioCono: float = 1.0
## shape.rotation (X, Y), en grados: el cono apunta por defecto hacia +Z (hacia la cámara)
@export var rotacionForma: Vector2 = Vector2.ZERO
## sizeOverLifetime: curva (claves [tiempo, valor, pendiente de entrada, pendiente de salida]) y multiplicador.
## Vacía si el módulo está desactivado
@export var curvaTamano: Array = []
@export var multiplicadorTamano: float = 1.0
## Semilla del generador aleatorio; 0 para una al azar (autoRandomSeed del original)
@export var semilla: int = 0:
	set(v):
		semilla = v
		if v != 0:
			_rng.seed = v

var _rng := RandomNumberGenerator.new()
var _tiempo: float = 0.0 # tiempo de emisión transcurrido
var _emitidas: int = 0 # partículas emitidas desde el principio
## Partículas vivas: {pos: Vector2, vel: Vector2, edad: float} en unidades de Unity, relativas al nodo
var particulas: Array[Dictionary] = []


func _init() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	# Envejecer y mover las vivas: la gravedad cambia la velocidad y después se integra la posición
	var vivas: Array[Dictionary] = []
	for p in particulas:
		p["edad"] += delta
		if p["edad"] >= vida:
			continue
		p["vel"] += Vector2(0, -GRAVEDAD * gravedad) * delta
		p["pos"] += p["vel"] * delta
		vivas.append(p)
	particulas = vivas
	# Emitir las que tocan en este fotograma, mientras dure la emisión
	if _tiempo < duracion:
		_tiempo = minf(_tiempo + delta, duracion)
		var total := floori(ritmo * _tiempo + 1e-6) # el margen evita perder una partícula por el redondeo de la suma
		while _emitidas < total:
			_emitidas += 1
			if particulas.size() < maxParticulas:
				particulas.append(_nueva())
	elif particulas.is_empty():
		queue_free() # Stop Action = Destroy
	queue_redraw()


## Partícula nueva en un punto del disco de la base del cono, con la dirección que le toca en el cono: cuanto más
## lejos del eje sale, más se abre (hasta anguloCono en el borde). Después se gira con la rotación de la forma y
## se proyecta en el plano de la cámara (se descarta la Z)
func _nueva() -> Dictionary:
	var r := sqrt(_rng.randf()) # reparto uniforme en el área del disco (radiusThickness 1)
	var phi := _rng.randf() * TAU
	var t := r * tan(deg_to_rad(anguloCono))
	var dir := Vector3(t * cos(phi), t * sin(phi), 1.0).normalized()
	var base := Vector3(r * radioCono * cos(phi), r * radioCono * sin(phi), 0.0)
	dir = _gira(dir)
	base = _gira(base)
	return {"pos": Vector2(base.x, base.y), "vel": Vector2(dir.x, dir.y) * velocidad, "edad": 0.0}


## Rotación de la forma (Quaternion.Euler(x, y, 0) de Unity: primero X y después Y)
func _gira(v: Vector3) -> Vector3:
	var ax := deg_to_rad(rotacionForma.x)
	var ay := deg_to_rad(rotacionForma.y)
	var w := Vector3(v.x, v.y * cos(ax) - v.z * sin(ax), v.y * sin(ax) + v.z * cos(ax))
	return Vector3(w.x * cos(ay) + w.z * sin(ay), w.y, -w.x * sin(ay) + w.z * cos(ay))


## Tamaño de una partícula según su edad, en unidades
func tamanoDe(p: Dictionary) -> float:
	if curvaTamano.is_empty():
		return tamano
	return tamano * multiplicadorTamano * _evaluaCurva(p["edad"] / vida)


## AnimationCurve de Unity: Hermite entre claves [tiempo, valor, pendiente de entrada, pendiente de salida]
func _evaluaCurva(x: float) -> float:
	if x <= curvaTamano[0][0]:
		return curvaTamano[0][1]
	for i in range(1, curvaTamano.size()):
		var a: Array = curvaTamano[i - 1]
		var b: Array = curvaTamano[i]
		if x <= b[0]:
			var dt: float = b[0] - a[0]
			var s: float = (x - a[0]) / dt
			var s2: float = s * s
			var s3: float = s2 * s
			return (2 * s3 - 3 * s2 + 1) * a[1] + (s3 - 2 * s2 + s) * a[3] * dt \
					+ (-2 * s3 + 3 * s2) * b[1] + (s3 - s2) * b[2] * dt
	return curvaTamano[-1][1]


func _draw() -> void:
	for p in particulas:
		var lado := tamanoDe(p) * PX
		var centro := Vector2(p["pos"].x, -p["pos"].y) * PX
		draw_rect(Rect2(centro - Vector2(lado, lado) / 2.0, Vector2(lado, lado)), color)
