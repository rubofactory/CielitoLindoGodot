## Port de DemonBehaviour.cs (elementos-de-nivel, design D2): demonio (celda D del CSV del nivel). Cae celda a celda
## por la gravedad propia del juego, sin física, hasta que tiene debajo algo sólido: una plataforma, una escalera,
## una roca, un terreno, el jugador u otro demonio. Al golpearlo cae al infierno girando y, al llegar al fondo,
## salpica lava (lo hace HellNPCBehaviour). Cuenta para demonsAlive.
## Coordenadas: las posiciones y direcciones son las de Unity (y hacia arriba); _pos y _ponPos las convierten.
class_name DemonBehaviour
extends HellNPCBehaviour

## True si el demonio está delante de una escalera. Lo calcula PhysicsCheck en cada fotograma
@export var isOnLadder: bool = false # ¿Está el demonio en una escalera?
var isOverLadder: bool = false # true si no hay escalera en su celda pero sí en la de debajo: puede apoyarse en ella
var downNearWall: bool = false # plataforma en la celda de debajo
var downNearRock: bool = false
var downNearTerrain: bool = false
var downNearPlayer: bool = false
var downNearDemon: bool = false


## El demonio grita al empezar su caída al infierno
func reproduceGrito() -> void:
	AudioManager.PlayDemonScream()


## Revisa lo que rodea al demonio y actualiza los indicadores downNear*, isOnLadder e isOverLadder. Usa rayos para
## rocas, terreno, jugador y otros demonios; los de plataformas y escaleras solo se recalculan al cambiar de celda
## (ComprobarCasillas). Mientras baja una celda no hace nada: ProcessMovement no usa el entorno en ese tramo
func PhysicsCheck() -> void:
	# Durante el descenso de una celda (pasada la espera inicial) ProcessMovement no mira el entorno: es la misma
	# condición que su rama de movimiento
	if isFalling and not (waits < 1 and GameManager.time < finalTime):
		return

	var raycastDetectionSize := 0.2 # Longitud de cada rayo, en unidades de mundo
	var raycastDetectionOffset := 1.1 # Del pivote al origen de los rayos: por fuera del demonio, para no detectarse a sí mismo

	# Un solo rayo desde el centro para rocas, terreno, jugador y demonios: RaycastTodos devuelve todos los colliders
	# que toca e ImpactoMasCercano toma el más cercano de cada capa, igual que haría un rayo por capa
	var todasLasCapas := rocksLayer | terrainLayer | playerLayer | demonsLayer
	var impactos := RaycastTodos(Vector2(0.0, -raycastDetectionOffset), DeteccionRejilla.ABAJO, raycastDetectionSize, todasLasCapas)
	downNearRock = not ImpactoMasCercano(impactos, rocksLayer).is_empty()
	downNearTerrain = not ImpactoMasCercano(impactos, terrainLayer).is_empty()
	downNearDemon = not ImpactoMasCercano(impactos, demonsLayer).is_empty()

	# Debajo hay dos rayos más, cerca de las esquinas, solo para el jugador: lo detectan aunque no esté justo bajo el
	# centro del demonio. Salen de otro punto, así que se lanzan aparte, y solo si el central no lo ha visto
	downNearPlayer = not ImpactoMasCercano(impactos, playerLayer).is_empty() \
			or not Raycast(Vector2(0.8, -raycastDetectionOffset), DeteccionRejilla.ABAJO, raycastDetectionSize, playerLayer).is_empty() \
			or not Raycast(Vector2(-0.8, -raycastDetectionOffset), DeteccionRejilla.ABAJO, raycastDetectionSize, playerLayer).is_empty()

	# Las casillas de plataformas y escaleras no cambian durante el nivel y las posiciones consultadas dependen solo
	# de la celda del demonio: el resultado solo cambia si cambia de celda. Se comparan las celdas de los dos tilemaps
	# por si tuvieran distinto origen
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


## Comprueba las casillas de plataformas y escaleras de la celda del demonio y de la de debajo, y recalcula
## downNearWall, isOnLadder e isOverLadder. PhysicsCheck solo la llama cuando el demonio cambia de celda
func ComprobarCasillas() -> void:
	downNearWall = false
	isOnLadder = false
	isOverLadder = false

	# Centro del demonio y casilla de debajo (una celda son 2 unidades)
	var pos := _pos()
	var tileDetectionPosition := pos
	var downDetectionPosition := Vector2(pos.x, pos.y - 2)

	if DeteccionRejilla.hasTile(platformTilemap, downDetectionPosition):
		downNearWall = true

	# comprobamos si está en una escalera
	if DeteccionRejilla.hasTile(laddersTilemap, tileDetectionPosition):
		isOnLadder = true

	# comprobamos si no tiene escalera detrás y si está por encima de ella
	if not isOnLadder and DeteccionRejilla.hasTile(laddersTilemap, downDetectionPosition):
		isOverLadder = true


var isStill: bool = true # El demonio está quieto inicialmente
var initialPositionX: float # x al empezar el paso actual (se guarda, pero ProcessMovement no la usa)
var finalPositionX: float # no se usa: el demonio solo se mueve en vertical
var initialPositionY: float # y al empezar el paso actual
var finalPositionY: float # y de destino del paso: una celda (stepSize) más abajo

## Velocidad de caída, en unidades de mundo por segundo. Antes era 1 unidad por fotograma a 50 fps (50 u/s), pero con
## un fotograma parado en cada celda la media quedaba en unas 30 u/s, que es la velocidad que se veía en el juego
const velocidadCaida: float = 30.0
var incrementoEnY: float = 0.6 # unidades que baja en este fotograma; se recalcula en ProcessMovement

var isFalling: bool = false # true mientras dura un paso de caída, incluida la espera inicial
var initialTime: float # GameManager.time al empezar la espera antes de caer
var finalTime: float # GameManager.time en que termina esa espera
var waitingSeconds: float = 0.1 # segundos de espera antes de la primera caída
var waits: int = 0 # esperas antes de caer; con 0 espera waitingSeconds, con más encadena las caídas sin esperar


## True si no tiene nada sólido debajo según la última llamada a PhysicsCheck
func puedeCaer() -> bool:
	return not (isOnLadder or isOverLadder or downNearWall or downNearRock or downNearTerrain or downNearPlayer or downNearDemon)


## Gravedad propia del juego: si no tiene nada sólido debajo, el demonio baja una celda (stepSize) de forma
## progresiva. Antes de la primera caída espera waitingSeconds (como un coyote time); si mientras espera aparece algo
## debajo, se queda quieto. Después encadena las celdas sin pararse (ver bajaPaso) hasta que se apoya en algo
func ProcessMovement() -> void:
	incrementoEnY = velocidadCaida * get_process_delta_time() # independiente del framerate

	var canFall := puedeCaer() # si tengo algo sólido debajo no puedo caer

	if not canFall:
		waits = 0 # si después de todo no puede caer reseteamos el contador de esperas

	if isStill:
		var pos := _pos()
		initialPositionX = pos.x
		initialPositionY = pos.y

		if canFall:
			isStill = false
			isFalling = true
			finalPositionY = initialPositionY - stepSize
			if waits < 1:
				initialTime = GameManager.time
				finalTime = initialTime + waitingSeconds
	else:
		# si no está quieto es que se está moviendo
		if isFalling:
			# si ha pasado el tiempo de espera...
			if waits < 1 and GameManager.time < finalTime:
				# si mientras espera resulta que ya no puede caer lo detenemos
				if not canFall:
					isStill = true
					isFalling = false
			else:
				# pasada la espera, baja lo que toca en este fotograma
				bajaPaso(incrementoEnY)


## Baja avance unidades hacia finalPositionY. Si llega a la celda, comprueba en ese mismo fotograma el entorno de la
## celda nueva y, si puede seguir cayendo, empieza el paso siguiente con el avance que sobra. Así todos los
## fotogramas de la caída avanzan lo mismo, sin un fotograma parado ni uno corto en cada celda
func bajaPaso(avance: float) -> void:
	var pos := _pos()
	var distancia := pos.y - finalPositionY # lo que falta hasta la celda de destino
	if distancia > avance:
		_ponPos(Vector2(pos.x, pos.y - avance))
		return

	# llega a la celda: lo colocamos justo en ella y lo marcamos como parado
	_ponPos(Vector2(pos.x, finalPositionY))
	isStill = true
	isFalling = false
	waits += 1

	# comprobamos ya la celda nueva; si no hay nada sólido debajo, encadena el paso siguiente sin esperar
	PhysicsCheck()
	if not puedeCaer():
		waits = 0
		return
	pos = _pos()
	initialPositionX = pos.x
	initialPositionY = pos.y
	isStill = false
	isFalling = true
	finalPositionY = initialPositionY - stepSize
	# el sobrante es menor que el avance; si un fotograma muy largo cruza varias celdas, cada una se comprueba aquí
	bajaPaso(avance - distancia)


func _pos() -> Vector2:
	return DeteccionRejilla.aUnity(global_position)


## transform.SetPositionAndRotation(posición, Quaternion.identity), en unidades de Unity
func _ponPos(posicion: Vector2) -> void:
	global_position = DeteccionRejilla.aGodot(posicion)
	rotation = 0.0
