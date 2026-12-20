## RockMovement: roca (código R del CSV de niveles). LevelManager instancia su prefab en Main al dibujar el nivel y
## la destruye en clearLevel. El personaje la empuja una celda con la guadaña (MoveToRight y MoveToLeft), y cae
## celda a celda mientras no tenga nada firme debajo. Se mueve por pasos de una celda (2 unidades de mundo)
## cambiando la posición desde _process (Update), sin fuerzas de física. Mide una celda y tiene el pivote en el
## centro. Port línea a línea de RockMovement.cs (elementos-de-nivel, design D2); posiciones en unidades de Unity.
class_name RockMovement
extends Sprite2D

## Dibuja los rayos de detección. Solo tenía efecto en el Editor de Unity: aquí no hace nada.
@export var drawDebugRaycasts: bool = true

## Capa de las rocas, para detectar otras rocas.
@export_flags_2d_physics var rocksLayer: int = 1 << 11
## Capa del terreno (T).
@export_flags_2d_physics var terrainLayer: int = 1 << 12
## Capa del jugador y del co-jugador.
@export_flags_2d_physics var playerLayer: int = 1 << 13
## Capa de los demonios, santos y gárgolas.
@export_flags_2d_physics var demonsLayer: int = 1 << 10

# Tilemaps del nivel; se buscan por grupo (tag) en _ready
var laddersTilemap: TileMapLayer
var platformTilemap: TileMapLayer

var _det: DeteccionRejilla


## Awake: busca por grupo los tilemaps de escaleras y plataformas. Si falta alguno, avisa y deja de procesar,
## porque _process los necesita.
func _ready() -> void:
	laddersTilemap = BuscaTilemap("LaddersTileMap")
	platformTilemap = BuscaTilemap("PlatformsTileMap")
	if laddersTilemap == null or platformTilemap == null:
		set_process(false)
	_det = DeteccionRejilla.new(self)


## TileMapLayer del nodo con el grupo (tag) indicado, o null (con un error en consola)
func BuscaTilemap(tag: String) -> TileMapLayer:
	var objeto := get_tree().get_first_node_in_group(tag) as TileMapLayer
	if objeto == null:
		push_error("RockMovement: no se encuentra el Tilemap con el tag " + tag)
	return objeto


## Update: cada fotograma detecta el entorno y avanza el movimiento. ProcessMovement escala los incrementos con
## el delta del fotograma.
func _process(_delta: float) -> void:
	# Comprobamos el entorno para determinar el estado
	PhysicsCheck()
	ProcessMovement()


const stepSize: float = 2.0 # Movimiento de cada paso: una celda, 2 unidades de mundo

# Resultado de la detección del entorno. PhysicsCheck recalcula cada fotograma, con rayos, los *NearRock,
# *NearTerrain, *NearPlayer y *NearDemon (roca, terreno, jugador o demonio, santo o gárgola en esa dirección).
# ComprobarCasillas recalcula los *NearWall (casilla de plataforma), los *NearLadder, isOnLadder e isOverLadder
# solo cuando la roca cambia de celda
var isOnLadder: bool = false # True si la casilla de la roca tiene escalera
var isOverLadder: bool = false # True si no hay escalera en la casilla de la roca pero sí en la de debajo
var leftNearWall: bool = false # Hay una plataforma en la casilla de la izquierda
var rightNearWall: bool = false
var downNearWall: bool = false
var rightNearRock: bool = false
var leftNearRock: bool = false
var downNearRock: bool = false

var downNearTerrain: bool = false
var rightNearTerrain: bool = false
var leftNearTerrain: bool = false

var rightNearLadder: bool = false
var leftNearLadder: bool = false

var downNearPlayer: bool = false
var rightNearPlayer: bool = false
var leftNearPlayer: bool = false
var rightNearDemon: bool = false
var leftNearDemon: bool = false
var downNearDemon: bool = false


## Detecta qué hay alrededor de la roca. Con rayos cortos rellena cada fotograma los flags de rocas, terreno,
## jugador y NPC; los de plataformas y escaleras solo se recalculan al cambiar de celda (ComprobarCasillas).
func PhysicsCheck() -> void:
	# Los flags de plataformas y escaleras (*NearWall, *NearLadder, isOnLadder, isOverLadder) no se reinician aquí:
	# solo se recalculan al cambiar de celda, en ComprobarCasillas
	downNearRock = false
	leftNearRock = false
	rightNearRock = false
	downNearTerrain = false
	leftNearTerrain = false
	rightNearTerrain = false
	downNearPlayer = false
	rightNearPlayer = false
	leftNearPlayer = false
	downNearDemon = false
	rightNearDemon = false
	leftNearDemon = false

	var raycastDetectionSize := 0.2 # Longitud de cada rayo, en unidades de mundo
	var raycastDetectionOffset := 1.1 # Del centro al origen de los rayos: 0.1 por fuera de la roca, que mide 2x2

	# Un solo rayo por dirección para rocas, terreno, jugador y demonios: raycastTodos devuelve todos los colliders
	# que toca e impactoMasCercano toma el más cercano de cada capa, igual que haría un rayo por capa.
	# Los rayos salen a raycastDetectionOffset del centro para que la roca no se detecte a sí misma
	var todasLasCapas := rocksLayer | terrainLayer | playerLayer | demonsLayer
	var pos := _pos()

	#####################################
	# DEBAJO, DESDE EL CENTRO
	var impactos := _det.raycastTodos(pos + Vector2(0.0, -raycastDetectionOffset), DeteccionRejilla.ABAJO, raycastDetectionSize, todasLasCapas)
	downNearRock = not _det.impactoMasCercano(impactos, rocksLayer).is_empty()
	downNearTerrain = not _det.impactoMasCercano(impactos, terrainLayer).is_empty()
	downNearDemon = not _det.impactoMasCercano(impactos, demonsLayer).is_empty()
	var downNearPlayerDetectionCheckCenter := not _det.impactoMasCercano(impactos, playerLayer).is_empty()

	# Debajo hay dos rayos más, cerca de las esquinas, solo para el jugador: lo detectan aunque no esté
	# justo bajo el centro de la roca. Salen de otro punto, así que se lanzan aparte
	var downNearPlayerDetectionCheckRight := not _det.raycast(pos + Vector2(0.8, -raycastDetectionOffset), DeteccionRejilla.ABAJO, raycastDetectionSize, playerLayer).is_empty()
	var downNearPlayerDetectionCheckLeft := not _det.raycast(pos + Vector2(-0.8, -raycastDetectionOffset), DeteccionRejilla.ABAJO, raycastDetectionSize, playerLayer).is_empty()
	downNearPlayer = downNearPlayerDetectionCheckLeft or downNearPlayerDetectionCheckCenter or downNearPlayerDetectionCheckRight

	#####################################
	# A LA DERECHA
	impactos = _det.raycastTodos(pos + Vector2(raycastDetectionOffset, 0), Vector2.RIGHT, raycastDetectionSize, todasLasCapas)
	rightNearRock = not _det.impactoMasCercano(impactos, rocksLayer).is_empty()
	rightNearTerrain = not _det.impactoMasCercano(impactos, terrainLayer).is_empty()
	rightNearPlayer = not _det.impactoMasCercano(impactos, playerLayer).is_empty()
	rightNearDemon = not _det.impactoMasCercano(impactos, demonsLayer).is_empty()

	#####################################
	# A LA IZQUIERDA
	impactos = _det.raycastTodos(pos + Vector2(-raycastDetectionOffset, 0), Vector2.LEFT, raycastDetectionSize, todasLasCapas)
	leftNearRock = not _det.impactoMasCercano(impactos, rocksLayer).is_empty()
	leftNearTerrain = not _det.impactoMasCercano(impactos, terrainLayer).is_empty()
	leftNearPlayer = not _det.impactoMasCercano(impactos, playerLayer).is_empty()
	leftNearDemon = not _det.impactoMasCercano(impactos, demonsLayer).is_empty()
	# FIN DE LOS RAYOS
	#####################################

	# Las casillas de plataformas y escaleras no cambian durante el nivel (al cargar otro, las rocas se destruyen y
	# se vuelven a crear), y las posiciones consultadas están a una celda (2 unidades) de la roca: el resultado solo
	# cambia si la roca cambia de celda. Se comparan las celdas de los dos tilemaps por si tuvieran distinto origen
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


## Comprueba las casillas de plataformas y escaleras alrededor de la roca y recalcula *NearWall, *NearLadder,
## isOnLadder e isOverLadder. PhysicsCheck solo la llama cuando la roca cambia de celda.
func ComprobarCasillas() -> void:
	leftNearWall = false
	rightNearWall = false
	downNearWall = false
	isOnLadder = false
	isOverLadder = false
	rightNearLadder = false
	leftNearLadder = false

	# Centro de la roca y posiciones de las casillas vecinas (una celda son 2 unidades)
	var pos := _pos()
	var tileDetectionPosition := pos
	var downDetectionPosition := Vector2(pos.x, pos.y - 2)
	var rightDetectionPosition := Vector2(pos.x + 2, pos.y)
	var leftDetectionPosition := Vector2(pos.x - 2, pos.y)

	# Comprobamos si tiene una plataforma a la derecha, a la izquierda o debajo
	if DeteccionRejilla.hasTile(platformTilemap, rightDetectionPosition):
		rightNearWall = true

	if DeteccionRejilla.hasTile(platformTilemap, leftDetectionPosition):
		leftNearWall = true

	if DeteccionRejilla.hasTile(platformTilemap, downDetectionPosition):
		downNearWall = true

	# Comprobamos si tiene una escalera a la derecha o a la izquierda
	if DeteccionRejilla.hasTile(laddersTilemap, rightDetectionPosition):
		rightNearLadder = true

	if DeteccionRejilla.hasTile(laddersTilemap, leftDetectionPosition):
		leftNearLadder = true

	# Comprobamos si está en una escalera
	if DeteccionRejilla.hasTile(laddersTilemap, tileDetectionPosition):
		isOnLadder = true
		isOverLadder = false

	# Comprobamos si no tiene escalera detrás y si está por encima de ella
	if not isOnLadder and DeteccionRejilla.hasTile(laddersTilemap, downDetectionPosition):
		isOverLadder = true


var moveToRightMessage: bool = false # True cuando el jugador pide empujar la roca a la derecha; ProcessMovement lo consume
var steps: int = 0 # Pasos (celdas) que puede moverse en horizontal tras el último empujón


## Empuja la roca hacia la derecha. Lo llama PlayerMovementCR al golpearla con la guadaña. El movimiento empieza
## en el siguiente ProcessMovement, si nada lo impide. stepsArg: celdas que puede avanzar; el jugador pasa 1.
func MoveToRight(stepsArg: int) -> void:
	moveToRightMessage = true
	steps = stepsArg
	stepsCounter = 0


var moveToLeftMessage: bool = false # True cuando el jugador pide empujar la roca a la izquierda; ProcessMovement lo consume


## Empuja la roca hacia la izquierda. Lo llama PlayerMovementCR al golpearla con la guadaña.
func MoveToLeft(stepsArg: int) -> void:
	moveToLeftMessage = true
	steps = stepsArg
	stepsCounter = 0


var isStill: bool = true # True cuando no está en mitad de un paso o de una caída; la roca empieza quieta
var initialPositionX: float # Posición X al empezar el paso actual
var finalPositionX: float # Posición X de destino del paso actual
var initialPositionY: float # Posición Y al empezar la caída actual
var finalPositionY: float # Posición Y de destino de la caída actual, una celda más abajo
var incrementoEnX: float = 1.0 # Avance en X de este fotograma, en unidades de mundo; se recalcula en ProcessMovement
# Velocidad de caída, en unidades de mundo por segundo. Antes era 0.8 unidades por fotograma a 50 fps (40 u/s), pero
# con un fotograma parado en cada celda la media quedaba en unas 30 u/s, que es la velocidad que se veía en el juego
const velocidadCaida: float = 30.0
var incrementoEnY: float = 0.6 # Bajada en Y de este fotograma, en unidades de mundo; se recalcula en ProcessMovement

var isMovingToRight: bool = false
var isMovingToLeft: bool = false
var isFalling: bool = false # True mientras cae, incluida la espera antes de caer
var initialTime: float # Inicio (Time.time) de la espera antes de caer
var finalTime: float # Fin (Time.time) de la espera antes de caer
const waitingSeconds: float = 0.15 # Espera antes de empezar a caer, en segundos; solo en la primera caída seguida
var stepsCounter: int = 0 # Pasos horizontales dados desde el último empujón; se compara con steps
var waits: int = 0 # Caídas de una celda seguidas; con 0 se espera waitingSeconds antes de caer


## True si no tiene nada firme debajo según la última llamada a PhysicsCheck
func puedeCaer() -> bool:
	return not (isOnLadder or isOverLadder or downNearWall or downNearRock or downNearTerrain or downNearPlayer or downNearDemon)


## Decide y avanza el movimiento por pasos de una celda. Si la roca está quieta (isStill), empieza el paso pedido
## por MoveToRight o MoveToLeft, o una caída si no tiene nada firme debajo. Si está en mitad de un paso o de una
## caída, la avanza incrementoEnX o incrementoEnY y, al llegar, la coloca justo en la celda de destino. Hace sonar
## el golpe al empujarla y al aterrizar.
func ProcessMovement() -> void:
	# Avance de este fotograma, sea cual sea el frame rate: 50 unidades por segundo en horizontal
	# (1 por cada 1/50 s, el paso de FixedUpdate) y velocidadCaida al caer
	var dt := get_process_delta_time()
	incrementoEnX = 1.0 * dt * 50
	incrementoEnY = velocidadCaida * dt

	var wantMoveToRight := false
	var wantMoveToLeft := false
	var canMoveToRight := true
	var canMoveToLeft := true
	var canFall := true # Por defecto va a intentar caer

	if moveToRightMessage:
		wantMoveToRight = true
		moveToRightMessage = false # Mensaje recibido: lo consumimos
	if moveToLeftMessage:
		wantMoveToLeft = true
		moveToLeftMessage = false # Mensaje recibido: lo consumimos

	# Aquí usamos lo detectado en PhysicsCheck para ver qué can* pasan a false.
	# A diferencia del jugador, la roca no atraviesa escaleras: una escalera al lado también la bloquea
	if rightNearWall or rightNearRock or rightNearLadder or rightNearTerrain or rightNearDemon or rightNearPlayer:
		canMoveToRight = false
	if leftNearWall or leftNearRock or leftNearLadder or leftNearTerrain or leftNearDemon or leftNearPlayer:
		canMoveToLeft = false
	if not puedeCaer():
		canFall = false # Si tiene algo firme debajo no puede caer

	# Si puede caer no se puede mover ni a derecha ni a izquierda
	if canFall:
		canMoveToRight = false
		canMoveToLeft = false
	else:
		waits = 0 # Si después de todo no puede caer, reiniciamos el contador de esperas

	# Si hemos gastado los pasos no podemos movernos. La cuenta se reinicia con cada empujón del jugador.
	# Este límite solo afecta al movimiento a la derecha o a la izquierda
	if stepsCounter >= steps:
		canMoveToRight = false
		canMoveToLeft = false

	var pos := _pos()
	if isStill:
		initialPositionX = pos.x
		initialPositionY = pos.y

		if wantMoveToRight and canMoveToRight:
			# Movemos a la derecha un paso; suena el golpe de la guadaña contra la roca
			AudioManager.PlayRockHit()
			isStill = false
			isMovingToRight = true
			finalPositionX = DeteccionRejilla.redondeaPar(initialPositionX + stepSize)
			_ponPos(Vector2(pos.x + incrementoEnX, pos.y))
		elif wantMoveToLeft and canMoveToLeft:
			AudioManager.PlayRockHit()
			isStill = false
			isMovingToLeft = true
			finalPositionX = DeteccionRejilla.redondeaPar(initialPositionX - stepSize)
			_ponPos(Vector2(pos.x - incrementoEnX, pos.y))
		elif canFall:
			isStill = false
			isFalling = true
			finalPositionY = DeteccionRejilla.redondeaPar(initialPositionY - stepSize)
			if waits < 1:
				# Primera caída: espera waitingSeconds antes de empezar a bajar. Las caídas seguidas
				# se encadenan sin espera en bajaPaso
				initialTime = GameManager.time
				finalTime = initialTime + waitingSeconds
	else:
		# Si no está quieta es que se está moviendo
		if isMovingToRight:
			# Avanzamos hasta completar el paso
			if pos.x < finalPositionX - incrementoEnX:
				_ponPos(Vector2(pos.x + incrementoEnX, pos.y))
			else:
				# Último tramo: la colocamos justo en la celda de destino
				_ponPos(Vector2(finalPositionX, pos.y))
				# Se ha detenido y la marcamos como parada
				isStill = true
				isMovingToRight = false
				isMovingToLeft = false
				stepsCounter += 1 # Gastamos un paso en cada movimiento
		elif isMovingToLeft:
			# Avanzamos hasta completar el paso
			if pos.x > finalPositionX + incrementoEnX:
				_ponPos(Vector2(pos.x - incrementoEnX, pos.y))
			else:
				_ponPos(Vector2(finalPositionX, pos.y))
				# Se ha detenido y la marcamos como parada
				isStill = true
				isMovingToRight = false
				isMovingToLeft = false
				stepsCounter += 1 # Gastamos un paso en cada movimiento
		elif isFalling:
			# Primera caída: durante la espera no se mueve
			if waits < 1 and GameManager.time < finalTime:
				# Si mientras espera resulta que ya no puede caer, la detenemos
				if not canFall:
					isStill = true
					isFalling = false
			else:
				# Pasada la espera, baja lo que toca en este fotograma
				bajaPaso(incrementoEnY)


## Baja avance unidades hacia finalPositionY. Si llega a la celda, comprueba en ese mismo fotograma el entorno de
## la celda nueva: si puede seguir cayendo, empieza la celda siguiente con el avance que sobra; si no, ha llegado
## al suelo y suena el golpe. Así todos los fotogramas de la caída avanzan lo mismo, sin uno parado en cada celda.
func bajaPaso(avance: float) -> void:
	var pos := _pos()
	var distancia := pos.y - finalPositionY # Lo que falta hasta la celda de destino
	if distancia > avance:
		_ponPos(Vector2(pos.x, pos.y - avance))
		return

	# Llega a la celda: la colocamos justo en ella y la marcamos como parada
	_ponPos(Vector2(pos.x, finalPositionY))
	isStill = true
	isFalling = false
	waits += 1

	# Comprobamos ya la celda nueva
	PhysicsCheck()
	if not puedeCaer():
		# Ha llegado al suelo: suena el golpe
		waits = 0
		AudioManager.PlayRockHit()
		return
	# No hay nada firme debajo: encadena la celda siguiente sin esperar
	pos = _pos()
	initialPositionX = pos.x
	initialPositionY = pos.y
	isStill = false
	isFalling = true
	finalPositionY = DeteccionRejilla.redondeaPar(initialPositionY - stepSize)
	# El sobrante es menor que el avance; si un fotograma muy largo cruza varias celdas, cada una se comprueba aquí
	bajaPaso(avance - distancia)


## transform.position en unidades de Unity
func _pos() -> Vector2:
	return DeteccionRejilla.aUnity(global_position)


## transform.SetPositionAndRotation(posición, Quaternion.identity), en unidades de Unity
func _ponPos(posicion: Vector2) -> void:
	global_position = DeteccionRejilla.aGodot(posicion)
	rotation = 0.0
