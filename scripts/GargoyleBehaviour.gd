## Port de GargoyleBehaviour.cs (elementos-de-nivel, design D2): gárgola (celda G del CSV del nivel). Al revés que el
## demonio, sube celda a celda mientras no tenga nada encima. Antes de empezar a subir espera un momento, y mientras
## espera o vuela no se la puede golpear. Al golpearla cae al infierno girando y, al llegar al fondo, salpica lava
## (lo hace HellNPCBehaviour). Cuenta para demonsAlive.
## Coordenadas: las posiciones y direcciones son las de Unity (y hacia arriba); _pos y _ponPos las convierten.
class_name GargoyleBehaviour
extends HellNPCBehaviour


## Además del movimiento y la lava de la base, la muestra semitransparente mientras espera para indicar que es
## intocable. spriteRenderer.color es self_modulate, como en construir_prefabs_main.gd
func Update() -> void:
	super()

	# si está esperando es intocable y la mostramos semitransparente; solo tocamos el color cuando cambia
	if isWaiting != estabaEsperando:
		estabaEsperando = isWaiting
		self_modulate = Color(1, 1, 1, 0.5) if isWaiting else Color.WHITE


var estabaEsperando: bool = false # Último valor de isWaiting aplicado al color; el sprite empieza en blanco

# siendo una gárgola que tiende a volar, solo nos interesa lo que tiene por encima. PhysicsCheck rellena con rayos
# los de rocas, terreno, jugador y NPC; ComprobarCasillas, los de plataformas y escaleras, solo al cambiar de celda
var upNearWall: bool = false
var upNearRock: bool = false
var upNearTerrain: bool = false
var upNearPlayer: bool = false
var upNearDemon: bool = false
var upNearLadder: bool = false


## Revisa lo que tiene la gárgola justo encima y actualiza los indicadores upNear*. Usa rayos hacia arriba para
## rocas, terreno, jugador y otros NPC; los de plataformas y escaleras solo se recalculan al cambiar de celda
## (ComprobarCasillas). Mientras sube una celda no hace nada: ProcessMovement no usa el entorno en ese tramo
func PhysicsCheck() -> void:
	# Durante la subida de una celda (pasada la espera inicial) ProcessMovement no mira el entorno: es la misma
	# condición que su rama de movimiento
	if isFlying and not (waits < 1 and GameManager.time < finalTime):
		return

	var raycastDetectionSize := 0.2 # longitud de los rayos, en unidades de mundo
	var raycastDetectionOffset := 1.1 # media celda (1 unidad) más un margen: el rayo empieza justo por encima de la gárgola, para no detectarse a sí misma

	# Un solo rayo desde el centro para rocas, terreno, jugador y NPC: RaycastTodos devuelve todos los colliders que
	# toca e ImpactoMasCercano toma el más cercano de cada capa, igual que haría un rayo por capa
	var todasLasCapas := rocksLayer | terrainLayer | playerLayer | demonsLayer
	var impactos := RaycastTodos(Vector2(0.0, raycastDetectionOffset), DeteccionRejilla.ARRIBA, raycastDetectionSize, todasLasCapas)
	upNearRock = not ImpactoMasCercano(impactos, rocksLayer).is_empty()
	upNearTerrain = not ImpactoMasCercano(impactos, terrainLayer).is_empty()
	upNearDemon = not ImpactoMasCercano(impactos, demonsLayer).is_empty()

	# Encima hay dos rayos más, cerca de las esquinas, solo para el jugador: lo detectan aunque no esté justo sobre el
	# centro de la gárgola. Salen de otro punto, así que se lanzan aparte, y solo si el central no lo ha visto
	upNearPlayer = not ImpactoMasCercano(impactos, playerLayer).is_empty() \
			or not Raycast(Vector2(0.8, raycastDetectionOffset), DeteccionRejilla.ARRIBA, raycastDetectionSize, playerLayer).is_empty() \
			or not Raycast(Vector2(-0.8, raycastDetectionOffset), DeteccionRejilla.ARRIBA, raycastDetectionSize, playerLayer).is_empty()

	# Las casillas de plataformas y escaleras no cambian durante el nivel y la posición consultada depende solo de la
	# celda de la gárgola: el resultado solo cambia si cambia de celda. Se comparan las celdas de los dos tilemaps por
	# si tuvieran distinto origen
	var pos := _pos()
	var celdaPlataformas := DeteccionRejilla.celdaGodot(platformTilemap, pos)
	var celdaEscaleras := DeteccionRejilla.celdaGodot(laddersTilemap, pos)
	if not hayCasillasComprobadas or celdaPlataformas != celdaPlataformasComprobada or celdaEscaleras != celdaEscalerasComprobada:
		hayCasillasComprobadas = true
		celdaPlataformasComprobada = celdaPlataformas
		celdaEscalerasComprobada = celdaEscaleras
		ComprobarCasillas()


var hayCasillasComprobadas: bool = false # False hasta la primera llamada a ComprobarCasillas
var celdaPlataformasComprobada: Vector2i # Celda de platformTilemap en la que se hizo la última comprobación
var celdaEscalerasComprobada: Vector2i # Celda de laddersTilemap en la que se hizo la última comprobación


## Comprueba las casillas de plataformas y escaleras de la celda de encima y recalcula upNearWall y upNearLadder.
## PhysicsCheck solo la llama cuando la gárgola cambia de celda
func ComprobarCasillas() -> void:
	upNearWall = false
	upNearLadder = false

	# Posición para comprobar el tile de encima: una celda (2 unidades) más arriba
	var pos := _pos()
	var upDetectionPosition := Vector2(pos.x, pos.y + 2)

	# comprobamos si tiene una plataforma por encima
	if DeteccionRejilla.hasTile(platformTilemap, upDetectionPosition):
		upNearWall = true

	# comprobamos si tiene una escalera por encima
	if DeteccionRejilla.hasTile(laddersTilemap, upDetectionPosition):
		upNearLadder = true


## La gárgola ignora los golpes mientras espera o vuela
func puedeSerGolpeado() -> bool:
	return not isWaiting and not isFlying


## La gárgola tiene su propio grito al empezar la caída al infierno
func reproduceGrito() -> void:
	AudioManager.PlayGargoyleScream()


var isStill: bool = true # true cuando no está dando un paso de subida; empieza quieta
var initialPositionY: float # y al empezar el paso actual
var finalPositionY: float # y de destino del paso: una celda (stepSize) más arriba

## Velocidad de subida, en unidades de mundo por segundo. Antes era 1 unidad por fotograma a 50 fps (50 u/s), pero con
## un fotograma parado en cada celda la media quedaba en unas 30 u/s, que es la velocidad que se veía en el juego
const velocidadSubida: float = 30.0
var incrementoEnY: float = 0.6 # unidades que sube en este fotograma; se recalcula en ProcessMovement

var isFlying: bool = false # true mientras dura un paso de subida, incluida la espera inicial
var isWaiting: bool = false # true durante la espera antes de la primera subida: se ve semitransparente y no se la puede golpear
var initialTime: float # GameManager.time al empezar la espera antes de subir
var finalTime: float # GameManager.time en que termina esa espera
var waitingSeconds: float = 0.5 # segundos de espera antes de la primera subida
var waits: int = 0 # esperas antes de subir; con 0 espera waitingSeconds, con más encadena las subidas sin esperar


## True si no tiene nada sólido encima según la última llamada a PhysicsCheck
func puedeSubir() -> bool:
	return not (upNearLadder or upNearWall or upNearRock or upNearTerrain or upNearPlayer or upNearDemon)


## Vuelo propio del juego: si no tiene nada encima, la gárgola sube una celda (stepSize) de forma progresiva. Antes
## de la primera subida espera waitingSeconds; si mientras espera aparece algo encima, se queda quieta. Después
## encadena las celdas sin pararse (ver subePaso) hasta que choca con algo
func ProcessMovement() -> void:
	incrementoEnY = velocidadSubida * get_process_delta_time() # independiente del framerate
	var canAscent := puedeSubir() # si tengo algo sólido encima no puedo ascender

	if not canAscent:
		waits = 0 # si después de todo no puede ascender reseteamos el contador de esperas
		isWaiting = false

	if isStill:
		initialPositionY = _pos().y

		if canAscent:
			isStill = false
			isFlying = true
			finalPositionY = initialPositionY + stepSize
			if waits < 1:
				initialTime = GameManager.time
				finalTime = initialTime + waitingSeconds
	else:
		# si no está quieta es que se está moviendo
		if isFlying:
			# antes de la primera subida espera waitingSeconds sin moverse; después sube sin esperar
			if waits < 1 and GameManager.time < finalTime:
				isWaiting = true
				# si mientras espera resulta que ya no puede ascender la detenemos
				if not canAscent:
					isStill = true
					isFlying = false
					isWaiting = false
			else:
				# pasada la espera, sube lo que toca en este fotograma
				subePaso(incrementoEnY)


## Sube avance unidades hacia finalPositionY. Si llega a la celda, comprueba en ese mismo fotograma el entorno de la
## celda nueva y, si puede seguir subiendo, empieza el paso siguiente con el avance que sobra. Así todos los
## fotogramas del vuelo avanzan lo mismo, sin un fotograma parado ni uno corto en cada celda
func subePaso(avance: float) -> void:
	var pos := _pos()
	var distancia := finalPositionY - pos.y # lo que falta hasta la celda de destino
	if distancia > avance:
		_ponPos(Vector2(pos.x, pos.y + avance))
		return

	# llega a la celda: la colocamos justo en ella y la marcamos como parada
	_ponPos(Vector2(pos.x, finalPositionY))
	isStill = true
	isFlying = false
	isWaiting = false
	waits += 1

	# comprobamos ya la celda nueva; si no hay nada sólido encima, encadena el paso siguiente sin esperar
	PhysicsCheck()
	if not puedeSubir():
		waits = 0
		return
	initialPositionY = _pos().y
	isStill = false
	isFlying = true
	finalPositionY = initialPositionY + stepSize
	# el sobrante es menor que el avance; si un fotograma muy largo cruza varias celdas, cada una se comprueba aquí
	subePaso(avance - distancia)


func _pos() -> Vector2:
	return DeteccionRejilla.aUnity(global_position)


## transform.SetPositionAndRotation(posición, Quaternion.identity), en unidades de Unity
func _ponPos(posicion: Vector2) -> void:
	global_position = DeteccionRejilla.aGodot(posicion)
	rotation = 0.0
