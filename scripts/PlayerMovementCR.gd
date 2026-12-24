## Port de PlayerMovementCR.cs (cambio movimiento-jugador): controlador de la Muerte, el personaje del jugador, en
## Main. Hay dos instancias: el jugador (PL, MainPlayer) y el co-jugador (CP, CoPlayer); solo responde a los
## controles la que coincide con GameManager.playerControlID.
##
## El movimiento es por pasos de una celda (stepSize): cada fotograma se detecta el entorno con rayos de física y
## los TileMapLayer (PhysicsCheck), se decide y avanza el movimiento (ProcessMovement) y se actualiza la animación
## (ProcessAnimation y la máquina de estados de Player.controller, _evaluaAnimator). No usa cuerpos dinámicos:
## mueve su posición directamente.
##
## Además atiende las teclas de nivel siguiente/anterior, recarga, salir y GodGoku, y el lanzamiento de la guadaña
## para pasar el control al otro personaje.
##
## Decisiones del port (design D1-D6):
## - Se trabaja en unidades de Unity (y hacia arriba) con _pos() y _ponPos(), para copiar las constantes del C#.
## - Rayos con intersect_ray (áreas incluidas por queriesHitTriggers, hit_from_inside por queriesStartInColliders).
## - Los elementos (rocas, terreno, NPC, puertas) se llaman por nombre de función si la tienen: sus scripts llegan
##   con elementos-de-nivel.
## - Las corrutinas son funciones con await; se cortan al desactivarse el nodo, como en Unity (_generacion).
class_name PlayerMovementCR
extends Sprite2D

const PX: float = 16.0 # píxeles por unidad de Unity

## Rayos de depuración de la vista Scene del editor de Unity: no se portan (design, Non-Goals)
@export var drawDebugRaycasts: bool = true

## Capa de las rocas (R)
@export_flags_2d_physics var rocksLayer: int = 1 << 11
## Capa del terreno (T), que la guadaña disuelve
@export_flags_2d_physics var terrainLayer: int = 1 << 12
## Capa de los demonios, santos y gárgolas
@export_flags_2d_physics var demonsLayer: int = 1 << 10
## Capa de los personajes, para detectar al otro jugador
@export_flags_2d_physics var playerLayer: int = 1 << 13

var input: GameInputManager # Flags key* del GameInputManager de la escena; se asigna en Start

var animator: AnimationPlayer

var playerHeight: float = 2.0 # Altura del personaje en unidades de mundo; el pivote está en los pies

var originalXScale: float = 1.0 # Escala X original, para voltear el sprite con direction
var direction: int = 1 # Hacia dónde mira el personaje: 1 derecha, -1 izquierda

## Qué personaje es esta instancia: jugador o co-jugador. Se compara con GameManager.GetPlayerControlID()
## para saber si tiene el control.
@export var playerControlID: GameInputManager.PlayerControlID = GameInputManager.PlayerControlID.MainPlayer

## Prefab de la guadaña que vuela hacia el otro personaje al cambiar el control
@export var scythePrefab: PackedScene
## El otro personaje: el co-jugador si esta instancia es el jugador, y al revés
@export var target: Node2D

## TileMapLayer de las escaleras (L) del nivel
@export var laddersTilemap: TileMapLayer
## TileMapLayer de las plataformas (P) del nivel; sus casillas actúan como paredes, suelo y techo
@export var platformTilemap: TileMapLayer

var scythe: Node2D # Instancia de scythePrefab; se crea en el primer lanzamiento y se reutiliza ocultándola

var _startHecho: bool = false # Start se ejecuta una vez, antes del primer Update
## Se incrementa al desactivarse el nodo: las corrutinas en marcha comparan su valor y terminan, como las de Unity
var _generacion: int = 0

## Se emite al empezar cada Update. Las corrutinas lo esperan en lugar de process_frame: así solo avanzan mientras
## el nodo está activo y, si se libera, su espera desaparece con él (Unity las corta al desactivar o destruir)
signal _fotograma


## Awake: referencias a los nodos del prefab
func _ready() -> void:
	animator = get_node("AnimationPlayer")
	propioCollider = get_node("AnimatableBody2D")
	_consultaRayo.collide_with_areas = true # Physics2D.queriesHitTriggers del proyecto
	_consultaRayo.collide_with_bodies = true
	_consultaRayo.hit_from_inside = true # Physics2D.queriesStartInColliders del proyecto


## Obtiene el GameInputManager de la escena y guarda la escala X original
func Start() -> void:
	_startHecho = true
	input = GameInputManager.instance
	# Guardamos la escala X original del personaje
	originalXScale = scale.x


## OnDisable / OnEnable. LevelManager desactiva el co-jugador en los niveles sin él (PROCESS_MODE_DISABLED).
## Al desactivarse se cortan las corrutinas: ocultamos la guadaña por si estaba en pleno vuelo.
## Al activarse, el Animator de Unity vuelve a su estado inicial y a sus parámetros por defecto.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED:
		_generacion += 1
		if scythe != null and is_instance_valid(scythe):
			_setActive(scythe, false)
	elif what == NOTIFICATION_ENABLED:
		_reiniciaAnimator()


## Update: en este orden, teclas de nivel, cambio de personaje, detección del entorno, movimiento y animación.
## Antes de Update van los eventos de física (OnTriggerStay2D de las puertas) y después el Animator.
func _process(_delta: float) -> void:
	if not _startHecho:
		Start()
	_fotograma.emit()
	_compruebaPuertas()
	# Comprobamos el entorno para determinar el estado
	ProcessLevelChange()
	ProcessPlayerChange()
	PhysicsCheck()
	if ProcessMovement():
		# En este punto conocemos el estado de la física y del movimiento:
		# podemos elegir la animación adecuada
		ProcessAnimation()
	_evaluaAnimator()


# --- Cambio de personaje ---

## En juego, la instancia del jugador actualiza GameManager.players según si el co-jugador está en el nivel.
## Si se pulsa el cambio y esta instancia tiene el control, quita el control a los dos y lanza la guadaña
## hacia target. El botón táctil de cambio de personaje (SetChangePlayerButtonActive) no se porta: solo PC.
func ProcessPlayerChange() -> void:
	# Solo lo decide la instancia del jugador, para no hacerlo dos veces
	if GameManager.currentGameState == GameManager.GameState.InGame:
		if playerControlID == GameInputManager.PlayerControlID.MainPlayer:
			var hasCoPlayer := LevelManager.levelHasCoPlayer()
			GameManager.players = 2 if hasCoPlayer else 1

	# Sin co-jugador en el nivel no hay a quién lanzar la guadaña
	if input.keychangePlayer and LevelManager.levelHasCoPlayer() and (playerControlID == GameManager.GetPlayerControlID()):
		# Quitamos el control a ambos personajes; lo recupera el destino cuando le llega la guadaña
		GameManager.setPlayerControlIDToNoControl()
		throwScythe()


## Lanza la guadaña girando desde este personaje hasta target y, al llegar (o tras 2 segundos como máximo),
## le pasa el control llamando a su GetControl.
## Diferencia con Unity: allí la posición del jugador tiene z = 1 y la del co-jugador z = 0, y la distancia y el
## MoveTowards son en 3D; aquí son en 2D (el recorrido cambia menos de un fotograma).
func throwScythe() -> void:
	var gen := _generacion
	# Límite de tiempo para que la guadaña no se quede en algún caso dando vueltas infinitamente
	var tiempoInicialGuadana := GameManager.time
	var flySecurityTime := 2.0 # Dos segundos tiene la guadaña como máximo para llegar al otro personaje
	var tiempoFinalGuadana := tiempoInicialGuadana + flySecurityTime

	# Reproducimos el sonido de movimiento de la guadaña
	AudioManager.PlayDeathImpactDemon()

	# Sumamos una unidad en Y porque el personaje mide 2 unidades y tiene el pivote en los pies
	var initialPos := _pos() + Vector2(0, 1)
	var finalPos := _aUnity(target.global_position) + Vector2(0, 1)

	# Reutilizamos la misma guadaña en cada lanzamiento; la rotación se reinicia porque la anterior acabó girada
	if scythe == null or not is_instance_valid(scythe):
		scythe = scythePrefab.instantiate() as Node2D
		scythe.global_position = _aGodot(initialPos)
		scythe.rotation = 0.0
		get_parent().add_child(scythe) # Instantiate sin padre: en la raíz de la escena
	else:
		scythe.global_position = _aGodot(initialPos)
		scythe.rotation = 0.0
		_setActive(scythe, true)
	# Termina a menos de 1 unidad del pivote del destino (en sus pies, no en finalPos)
	while _aUnity(scythe.global_position).distance_to(_aUnity(target.global_position)) > 1.0 and GameManager.time < tiempoFinalGuadana:
		var dt := get_process_delta_time()
		# 20 unidades por segundo; usamos el delta porque depende de los fotogramas
		scythe.global_position = _aGodot(_aUnity(scythe.global_position).move_toward(finalPos, 20.0 * dt))
		# 1000 grados por segundo en sentido antihorario (Rotate en z de Unity); en Godot el positivo es horario
		scythe.rotation -= deg_to_rad(1000.0 * dt)
		await _fotograma # yield return null
		if gen != _generacion:
			return
	_setActive(scythe, false)
	if not await _espera(0.1, gen): # esperaTrasGuadana
		return
	# Damos el control al personaje destino
	if target.has_method("GetControl"):
		target.call("GetControl")


## Da el control a esta instancia, escribiendo su playerControlID en GameManager.playerControlID.
## La llama el otro personaje al final de throwScythe.
func GetControl() -> void:
	# Con esto el personaje toma el control al recibir la guadaña; solo se usa en el lanzamiento de la misma
	GameManager.playerControlID = playerControlID


# --- Teclas de nivel ---

var reloadBloqued: bool = false # True mientras la recarga está bloqueada, para evitar pulsaciones muy seguidas


## Bloquea durante unos segundos el botón de recarga
func blockReload(waitSeconds: float) -> void:
	reloadBloqued = true
	unlockReload(waitSeconds)


## Corrutina que espera un tiempo y pone a false la variable de bloqueo de recarga
func unlockReload(waitSeconds: float) -> void:
	if await _espera(waitSeconds, _generacion):
		reloadBloqued = false


# Variables para controlar la pulsación repetida de algunas teclas
var initialtime: float = 0 # Momento (Time.time) de la última acción de salir o GodGoku
var waitingSecondsInPulsations: float = 1.5 # Segundos mínimos entre dos salidas; el GodGoku espera el triple


## Atiende las teclas que no mueven al personaje: nivel siguiente y anterior, recargar el nivel, salir al título
## y el combo de GodGoku. Solo actúa la instancia que tiene el control, para no ejecutar cada acción dos veces.
## Fotograma en que un personaje atendió una tecla de nivel. Corrección del port: CoPlayer se procesa antes que Player
## y la carga del nivel devuelve el control a Player, que en el mismo fotograma vería la misma tecla otra vez
static var _fotogramaTeclaDeNivel: int = -1


func ProcessLevelChange() -> void:
	if playerControlID == GameManager.GetPlayerControlID() \
			and _fotogramaTeclaDeNivel != Engine.get_process_frames(): # Si no, se ejecuta dos veces
		if input.keyNext or input.keyPrev or input.keyReload or input.keyExit:
			_fotogramaTeclaDeNivel = Engine.get_process_frames()
		if input.keyNext:
			AudioManager.PlayMenuClip() # Sonido de pulsar botón
			LevelManager.siguienteNivel()
		if input.keyPrev:
			AudioManager.PlayMenuClip() # Sonido de pulsar botón
			LevelManager.nivelAnterior()
		if input.keyReload and not reloadBloqued:
			# Solución al bug del templo (pulsar recargar mientras se mueve). LevelManager también lo hace con los
			# dos personajes al recolocarlos; aquí se llama antes por si el nivel no tuviera la celda del jugador
			ReiniciaMovimiento()

			AudioManager.PlayMenuClip() # Sonido de pulsar botón
			if LevelManager.loadFromEditor:
				# Nivel de usuario abierto desde el editor de niveles: se recarga su CSV U{n}
				LevelManager.cargaYDibujaNivelFromEditor(GameManager.currentUserLevel)
			else:
				# Si estamos en el modo arcade, recargar tiene una penalización de tiempo
				if GameManager.arcadeMode:
					LevelManager.penaltyInReloadTime()
				LevelManager.cargaYDibujaNivel()
			# Parte de la solución al bug del templo
			blockReload(0.5) # La recarga espera un tiempo mínimo para no saturar la carga desde fichero
		if input.keyExit and (GameManager.time > initialtime + waitingSecondsInPulsations):
			initialtime = GameManager.time # Si hacemos alguna acción, reiniciamos el contador de tiempo de acción
			AudioManager.PlayMenuClip()
			AudioManager.StopMusicSource()
			LevelManager.ExitToTitle()
			# Propio de PC: el menú de título vuelve a la opción desde la que se entró ("Empezar en nivel" o "Modo arcade")
			GameManager.currentMenuItem = GameManager.MenuItem.ArcadeMode if GameManager.arcadeMode else GameManager.MenuItem.StartAtLevel
			GameManager.currentGameState = GameManager.GameState.InTitle
		# Si estamos jugando y se pide el GodGoku (G en arcade o en depuración; combo abajo + arriba + C fuera del arcade).
		# En arcade gasta un trueno y sin truenos no se lanza, salvo en depuración. Los flags de GameInputManager pueden
		# durar más de un Update (se limpian tras un FixedUpdate): la espera evita dos lanzamientos y dos barridos solapados
		var sinTruenos := GameManager.arcadeMode and GameManager.arcadeModeThundersAvailable <= 0 and not GameManager.debugMode
		if input.keyComboGodGoku and not sinTruenos and GameManager.currentGameState == GameManager.GameState.InGame \
				and (GameManager.time > initialtime + waitingSecondsInPulsations * 3):
			initialtime = GameManager.time # Si hacemos alguna acción, reiniciamos el contador de tiempo de acción
			AudioManager.PlayMenuClip()
			if GameManager.arcadeMode and GameManager.arcadeModeThundersAvailable > 0:
				GameManager.arcadeModeThundersAvailable -= 1 # Al usar el GodGoku restamos el número de truenos disponibles
				LevelManager.numberOfThundersSetNumber(GameManager.arcadeModeThundersAvailable)
			LevelManager.GodGoku()


# --- Detección del entorno ---

# Resultado de la detección del entorno; PhysicsCheck los recalcula cada fotograma.
# *NearWall: casilla de plataforma al lado, debajo o encima; *NearRock, *NearPlayer, *NearTerrain y *NearDemon:
# rayo que choca con una roca, el otro personaje, terreno o un demonio, santo o gárgola en esa dirección
var isOnLadder: bool = false # True si hay escalera a la altura del cuerpo
var isOverLadder: bool = false # True si no hay escalera en el cuerpo pero sí justo debajo de los pies
var leftNearWall: bool = false
var rightNearWall: bool = false
var downNearWall: bool = false
var upNearWall: bool = false
var upNearRock: bool = false
var downNearRock: bool = false
var rightNearRock: bool = false
var leftNearRock: bool = false

var upNearPlayer: bool = false
var downNearPlayer: bool = false
var rightNearPlayer: bool = false
var leftNearPlayer: bool = false

var upNearTerrain: bool = false
var downNearTerrain: bool = false
var rightNearTerrain: bool = false
var leftNearTerrain: bool = false

var downNearDemon: bool = false # Cualquier NPC debajo, aunque ya esté golpeado
var upNearDemon: bool = false # Solo NPC no golpeados (hit false)
var rightNearDemon: bool = false # Solo NPC no golpeados (hit false)
var leftNearDemon: bool = false # Solo NPC no golpeados (hit false)

# Objetos detectados a los lados, a los que golpea la guadaña (la raíz del prefab); null si no hay ninguno
var rigthRockToHit: Node
var leftRockToHit: Node
var rigthDemonToHit: Node
var leftDemonToHit: Node
var rigthTerrainToHit: Node
var leftTerrainToHit: Node


## Guarda el último NPC detectado en una dirección y si tiene el script de NPC (la propiedad hit), para no
## buscarlo cada fotograma mientras el personaje sigue junto al mismo NPC.
class CacheNpc:
	var ultimoObjeto: int = 0 # id de instancia del último objeto
	var esNpc: bool = false

	## Devuelve true si el objeto tiene el script de NPC (propiedad hit) y aún no ha sido golpeado
	func EstaVivo(objeto: Node) -> bool:
		if objeto.get_instance_id() != ultimoObjeto:
			ultimoObjeto = objeto.get_instance_id()
			esNpc = "hit" in objeto
		return esNpc and not objeto.get("hit")


# Una caché por dirección, porque el personaje puede tener NPC arriba y a los lados a la vez
var npcArriba := CacheNpc.new()
var npcDerecha := CacheNpc.new()
var npcIzquierda := CacheNpc.new()


## Detecta qué hay alrededor del personaje y rellena los flags *Near*, isOnLadder, isOverLadder y los objetos
## *ToHit. Las rocas, el otro personaje, los NPC y el terreno se detectan con rayos cortos; las plataformas y
## escaleras, consultando las casillas de sus TileMapLayer.
func PhysicsCheck() -> void:
	leftNearWall = false
	rightNearWall = false
	downNearWall = false
	upNearWall = false
	isOnLadder = false
	isOverLadder = false
	upNearRock = false
	leftNearRock = false
	rightNearRock = false
	downNearRock = false
	rigthRockToHit = null
	leftRockToHit = null
	leftNearDemon = false
	rightNearDemon = false
	downNearDemon = false
	upNearDemon = false
	rigthDemonToHit = null
	leftDemonToHit = null
	upNearTerrain = false
	downNearTerrain = false
	rightNearTerrain = false
	leftNearTerrain = false
	rigthTerrainToHit = null
	leftTerrainToHit = null
	upNearPlayer = false
	downNearPlayer = false
	rightNearPlayer = false
	leftNearPlayer = false

	# La posición no cambia durante PhysicsCheck: se lee una sola vez y la usan también Raycast y RaycastTodos
	var pos := _pos()
	posicionPhysicsCheck = pos
	_espacio = get_world_2d().direct_space_state

	# Posición más o menos en el centro del personaje; recordemos que tiene el pivote en los pies
	var tileDetectionPosition := Vector2(pos.x, pos.y + 1)
	# Posiciones para comprobar las casillas que nos rodean: una celda (2 unidades) a cada lado del centro,
	# justo debajo de los pies y justo encima de la cabeza
	var downDetectionPosition := Vector2(pos.x, pos.y - 1)
	var upDetectionPosition := Vector2(pos.x, pos.y + 3)
	var rightDetectionPosition := Vector2(pos.x + 2, pos.y + 1)
	var leftDetectionPosition := Vector2(pos.x - 2, pos.y + 1)

	# Tamaños de los rayos, en unidades de mundo. Los offsets se miden desde el pivote (los pies) y dejan
	# el origen 0.1 por fuera del cuerpo (ancho 2, alto 2) para no chocar con el propio personaje
	var raycastDetectionSize := 0.2 # Longitud de cada rayo
	var raycastDownDetectionOffset := 0.1
	var raycastUpDetectionOffset := 2.1
	var raycastSideDetectionOffset := 1.1

	# Rocas, el otro personaje, NPC y terreno se detectan con un solo rayo por dirección que devuelve todos los
	# colliders que toca (RaycastTodos); de ellos se toma el más cercano de cada capa, igual que haría un rayo
	# por capa. Los rayos laterales de rocas salen de otra altura y se lanzan aparte
	var todasLasCapas := rocksLayer | playerLayer | demonsLayer | terrainLayer
	var capasLateralesSinRocas := playerLayer | demonsLayer | terrainLayer

	#####################################
	# DEBAJO
	# Direcciones en unidades de Unity (y hacia arriba): abajo es (0, -1)
	var impactos := RaycastTodos(Vector2(0, -raycastDownDetectionOffset), Vector2(0, -1), raycastDetectionSize, todasLasCapas)
	downNearRock = not ImpactoMasCercano(impactos, rocksLayer).is_empty()
	downNearPlayer = not ImpactoMasCercano(impactos, playerLayer).is_empty()
	downNearDemon = not ImpactoMasCercano(impactos, demonsLayer).is_empty() # Cualquier NPC, aunque ya esté golpeado
	downNearTerrain = not ImpactoMasCercano(impactos, terrainLayer).is_empty()

	#####################################
	# ENCIMA
	impactos = RaycastTodos(Vector2(0, raycastUpDetectionOffset), Vector2(0, 1), raycastDetectionSize, todasLasCapas)
	upNearRock = not ImpactoMasCercano(impactos, rocksLayer).is_empty()
	upNearPlayer = not ImpactoMasCercano(impactos, playerLayer).is_empty()
	upNearTerrain = not ImpactoMasCercano(impactos, terrainLayer).is_empty()
	var upNearDemonDetectionCheck := ImpactoMasCercano(impactos, demonsLayer)
	# Solo cuenta si no ha sido golpeado ya; evita detecciones fantasma mientras se anima después de muerto
	upNearDemon = not upNearDemonDetectionCheck.is_empty() and npcArriba.EstaVivo(_elemento(upNearDemonDetectionCheck))

	#####################################
	# A LOS LADOS: ROCAS
	# A los lados se lanzan dos rayos, cerca de la cabeza y algo por encima del centro: cualquiera de los dos
	# bloquea el paso, pero solo la roca que detecta el del centro se puede golpear
	var rightNearRockCheckUp := Raycast(Vector2(raycastSideDetectionOffset, playerHeight - 0.1), Vector2(1, 0), raycastDetectionSize, rocksLayer)
	var rightNearRockCheckCenter := Raycast(Vector2(raycastSideDetectionOffset, playerHeight / 2 + 0.1), Vector2(1, 0), raycastDetectionSize, rocksLayer)
	# Como en el original, la roca a golpear solo la da el rayo central: con el de arriba solo, queda a null
	if not rightNearRockCheckCenter.is_empty():
		rigthRockToHit = _elemento(rightNearRockCheckCenter)
	rightNearRock = not rightNearRockCheckUp.is_empty() or not rightNearRockCheckCenter.is_empty()

	var leftNearRockCheckUp := Raycast(Vector2(-raycastSideDetectionOffset, playerHeight - 0.1), Vector2(-1, 0), raycastDetectionSize, rocksLayer)
	var leftNearRockCheckCenter := Raycast(Vector2(-raycastSideDetectionOffset, playerHeight / 2 + 0.1), Vector2(-1, 0), raycastDetectionSize, rocksLayer)
	if not leftNearRockCheckCenter.is_empty():
		leftRockToHit = _elemento(leftNearRockCheckCenter)
	leftNearRock = not leftNearRockCheckUp.is_empty() or not leftNearRockCheckCenter.is_empty()

	#####################################
	# A LA DERECHA: OTRO PERSONAJE, NPC Y TERRENO
	impactos = RaycastTodos(Vector2(raycastSideDetectionOffset, playerHeight / 2), Vector2(1, 0), raycastDetectionSize, capasLateralesSinRocas)
	rightNearPlayer = not ImpactoMasCercano(impactos, playerLayer).is_empty()
	var rightNearDemonCheck := ImpactoMasCercano(impactos, demonsLayer)
	if not rightNearDemonCheck.is_empty():
		rigthDemonToHit = _elemento(rightNearDemonCheck)
		rightNearDemon = npcDerecha.EstaVivo(rigthDemonToHit) # Si no ha sido golpeado ya; evita detecciones fantasma
	var rightNearTerrainCheck := ImpactoMasCercano(impactos, terrainLayer)
	if not rightNearTerrainCheck.is_empty():
		rigthTerrainToHit = _elemento(rightNearTerrainCheck)
		rightNearTerrain = true

	#####################################
	# A LA IZQUIERDA: OTRO PERSONAJE, NPC Y TERRENO
	impactos = RaycastTodos(Vector2(-raycastSideDetectionOffset, playerHeight / 2), Vector2(-1, 0), raycastDetectionSize, capasLateralesSinRocas)
	leftNearPlayer = not ImpactoMasCercano(impactos, playerLayer).is_empty()
	var leftNearDemonCheck := ImpactoMasCercano(impactos, demonsLayer)
	if not leftNearDemonCheck.is_empty():
		leftDemonToHit = _elemento(leftNearDemonCheck)
		leftNearDemon = npcIzquierda.EstaVivo(leftDemonToHit) # Si no ha sido golpeado ya; evita detecciones fantasma
	var leftNearTerrainCheck := ImpactoMasCercano(impactos, terrainLayer)
	if not leftNearTerrainCheck.is_empty():
		leftTerrainToHit = _elemento(leftNearTerrainCheck)
		leftNearTerrain = true
	# FIN DE LOS RAYOS
	#####################################

	# Comprobamos si tiene una pared o plataforma a la derecha, izquierda, debajo o encima
	if HasTile(platformTilemap, rightDetectionPosition):
		rightNearWall = true

	if HasTile(platformTilemap, leftDetectionPosition):
		leftNearWall = true

	if HasTile(platformTilemap, downDetectionPosition):
		downNearWall = true

	if HasTile(platformTilemap, upDetectionPosition):
		upNearWall = true

	# Comprobamos si está en una escalera
	if HasTile(laddersTilemap, tileDetectionPosition):
		isOnLadder = true
		isOverLadder = false

	# Comprobamos si no tiene escalera detrás y si está por encima de ella
	if not isOnLadder and HasTile(laddersTilemap, downDetectionPosition):
		isOverLadder = true


## tilemap.HasTile(tilemap.WorldToCell(posición)): WorldToCell redondea hacia abajo en el sistema de Unity
## (y hacia arriba); la celda de Unity (x, y) es la (x, -y - 1) de Godot. Calcularlo así, y no con
## local_to_map, da la misma celda que Unity también cuando la posición cae justo en el borde entre dos celdas.
static func HasTile(tilemap: TileMapLayer, posicionUnity: Vector2) -> bool:
	var local := tilemap.to_local(_aGodot(posicionUnity))
	var tam := Vector2(tilemap.tile_set.tile_size)
	var celdaUnity := Vector2i(floori(local.x / tam.x), floori(-local.y / tam.y))
	return tilemap.get_cell_source_id(Vector2i(celdaUnity.x, -celdaUnity.y - 1)) != -1


# --- Movimiento ---

var isStill: bool = true # True cuando no está en mitad de un paso; el personaje empieza quieto
var initialPositionX: float # Posición X al empezar el paso actual
var finalPositionX: float # Posición X de destino del paso actual (redondeada a la celda)
var initialPositionY: float # Posición Y al empezar el paso actual
var finalPositionY: float # Posición Y de destino del paso o caída actual (redondeada a la celda)
var incrementoEnX: float = 0.2 # Avance en X de este fotograma, en unidades de mundo; se recalcula en ProcessMovement
var incrementoEnY: float = 0.2 # Avance en Y de este fotograma, en unidades de mundo; se recalcula en ProcessMovement
var stepSize: float = 2.0 # Movimiento de cada paso: una celda, 2 unidades de mundo
var isMovingToRight: bool = false
var isMovingToLeft: bool = false
var isMovingUp: bool = false
var isMovingDown: bool = false
var isFalling: bool = false # True mientras cae, incluida la espera antes de caer
var isWaitingAfterHitRock: bool = false # True durante la pausa tras golpear una roca
var initialTime: float # Inicio (Time.time) de la espera antes de caer o tras golpear una roca
var finalTime: float # Fin (Time.time) de esa espera
var waitingSecondsAfterHitRock: float = 0.25 # Pausa tras golpear una roca, en segundos
var waitingSecondsBeforeFalling: float = 0.1 # Espera antes de empezar a caer, en segundos; solo en la primera caída seguida
var wantMoveToRight: bool = false # wantMoveTo*: intención de moverse según los controles de este fotograma
var wantMoveToLeft: bool = false
var wantMoveToUp: bool = false
var wantMoveToDown: bool = false
var waitingSecondsInDirectionChange: float = 0.2 # Bloqueo al girarse tras moverse en horizontal, en segundos
var waits: int = 0 # Caídas de una celda seguidas; con 0 se espera waitingSecondsBeforeFalling antes de caer

var bloqued: bool = false # True mientras blockMovement bloquea el movimiento (giros y puertas)

var isOnDoor: bool = false # True mientras el personaje está delante de una puerta (OnTriggerStay2D)
var sourceDoorPosition: Vector2 # Posición de la puerta origen (en la que estoy), en píxeles de Godot
var sourceDoor: Node2D # Puerta delante de la que está el personaje; se anima al cruzarla

# Último instante (Time.time) en el que se movía a la derecha o a la izquierda
var lastTimeInLeftOrRightMovement: float = 0


## Deja al personaje quieto y sin ningún paso, caída o espera a medias, para que no siga el movimiento anterior
## después de recolocarlo. Lo llama LevelManager al colocar a los personajes en cada carga de nivel
## (recarga, nivel siguiente o anterior, selector y editor) y la tecla de recargar. Funciona también con el
## nodo desactivado (co-jugador en un nivel sin él).
func ReiniciaMovimiento() -> void:
	isStill = true
	isFalling = false
	wantMoveToRight = false
	wantMoveToLeft = false
	wantMoveToUp = false
	wantMoveToDown = false
	isMovingToRight = false
	isMovingToLeft = false
	isMovingUp = false
	isMovingDown = false
	isWaitingAfterHitRock = false
	bloqued = false
	waits = 0


## Decide y avanza el movimiento por pasos de una celda. Si el personaje está quieto (isStill), lee los
## controles (solo con el control y sobre algo firme o en una escalera) y empieza un paso, una caída, un golpe de
## guadaña a una roca, terreno o NPC, o cruza una puerta. Si está en mitad de un paso, lo avanza incrementoEnX o
## incrementoEnY y, al llegar, lo coloca justo en la celda de destino. No hace nada mientras bloqued es true.
## false si el fotograma se corta como en el original (golpe a una roca que solo ve el rayo de arriba)
func ProcessMovement() -> bool:
	# 0.2 unidades por cada 1/50 s (el paso de FixedUpdate): 10 unidades por segundo, sea cual sea el frame rate
	var deltaTime := get_process_delta_time()
	incrementoEnX = 0.2 * deltaTime * 50 # Introducido al pasar de FixedUpdate a Update
	incrementoEnY = 0.2 * deltaTime * 50 # Introducido al pasar de FixedUpdate a Update

	wantMoveToRight = false
	wantMoveToLeft = false
	wantMoveToUp = false
	wantMoveToDown = false
	var canMoveToRight := true
	var canMoveToLeft := true
	var canMoveToUp := true
	var canMoveToDown := true
	var canFall := true # Por defecto va a intentar caer

	var isGroundedOrOnLadder := downNearTerrain or downNearRock or downNearDemon or downNearWall or isOverLadder or downNearPlayer or isOnLadder

	# Solo atendemos a los controles si este personaje tiene el control y además está en un sitio sólido para moverse
	if playerControlID == GameManager.GetPlayerControlID() and isGroundedOrOnLadder:
		if input.keyRight: wantMoveToRight = true
		if input.keyLeft: wantMoveToLeft = true
		if input.keyUp: wantMoveToUp = true
		if input.keyDown: wantMoveToDown = true

	# Aquí usamos lo detectado en PhysicsCheck para ver qué can* pasan a false
	if downNearWall or downNearTerrain or downNearRock or downNearDemon or downNearPlayer:
		canMoveToDown = false
		canFall = false
	if upNearWall or upNearDemon or upNearRock or upNearPlayer or upNearTerrain: canMoveToUp = false
	if not isOnLadder: canMoveToUp = false # Solo vamos a permitir que suba cuando esté en una escalera
	if isOnLadder or isOverLadder: canFall = false # Si estoy en una escalera no voy a caer
	if canFall: # Si puede caer no se puede mover ni a derecha ni a izquierda
		canMoveToRight = false
		canMoveToLeft = false
	else:
		waits = 0 # Si después de todo no puede caer, reiniciamos el contador de esperas

	if rightNearWall or rightNearRock or rightNearDemon or rightNearPlayer:
		canMoveToRight = false

	if leftNearWall or leftNearRock or leftNearDemon or leftNearPlayer:
		canMoveToLeft = false

	if not bloqued:
		if isStill: # Si está quieto
			initialPositionX = _pos().x

			initialPositionY = _pos().y

			if canFall:
				isStill = false
				isFalling = true
				finalPositionY = _redondeaPar(initialPositionY - stepSize)
				if waits < 1:
					# Primera caída: espera waitingSecondsBeforeFalling antes de empezar a bajar
					initialTime = GameManager.time
					finalTime = initialTime + waitingSecondsBeforeFalling
				else:
					# Caídas seguidas: empieza a bajar en este mismo fotograma
					_ponPos(Vector2(_pos().x, _pos().y - incrementoEnY))
			else:
				isFalling = false

			if wantMoveToRight and not isMovingToLeft:
				if direction < 0:
					FlipCharacterDirection()
					if GameManager.time - lastTimeInLeftOrRightMovement < 0.5: # Si me he movido a izquierda o derecha hace menos de 0.5 segundos, espero en el giro
						blockMovement(waitingSecondsInDirectionChange)

				if not bloqued:
					# Paredes, rocas, NPC y el otro personaje impiden avanzar; el terreno no.
					# Las rocas, el terreno y los NPC además reciben el golpe de la guadaña
					if canMoveToRight:
						# Movemos a la derecha un paso
						isStill = false
						isMovingToRight = true
						finalPositionX = _redondeaPar(initialPositionX + stepSize)
						_ponPos(Vector2(_pos().x + incrementoEnX, _pos().y))

					if rightNearRock and not isFalling:
						# Empuja la roca una celda y espera waitingSecondsAfterHitRock antes de volver a moverse
						SetTrigger("Attack")
						AudioManager.PlayScytheVSRockHit()
						if rigthRockToHit == null:
							return false # el original da NullReferenceException (TryGetComponent sobre null) y corta su Update
						if rigthRockToHit.has_method("MoveToRight"): rigthRockToHit.call("MoveToRight", 1)
						isStill = false
						isWaitingAfterHitRock = true
						initialTime = GameManager.time
						finalTime = initialTime + waitingSecondsAfterHitRock

					if rightNearTerrain and not isFalling:
						# El terreno no bloquea: se disuelve mientras avanzamos hacia su celda (finalPositionX ya calculado arriba)
						SetTrigger("Attack")
						if rigthTerrainToHit.has_method("Dissolve"): rigthTerrainToHit.call("Dissolve")
						isStill = false
						isMovingToRight = true

					if rightNearDemon and not isFalling:
						# El NPC bloquea, pero al golpearlo va al cielo o al infierno y avanzamos hacia su celda
						SetTrigger("Attack")
						if rigthDemonToHit.has_method("GoToHeavenOrHell"): rigthDemonToHit.call("GoToHeavenOrHell", direction)
						isStill = false
						isMovingToRight = true
						finalPositionX = _redondeaPar(initialPositionX + stepSize)
				# Fin de if (!bloqued)

			# Fin de if (wantMoveToRight)
			elif wantMoveToLeft and not isMovingToRight:
				if direction > 0:
					FlipCharacterDirection()
					if GameManager.time - lastTimeInLeftOrRightMovement < 0.5: # Si me he movido a izquierda o derecha hace menos de 0.5 segundos, espero en el giro
						blockMovement(waitingSecondsInDirectionChange)

				if not bloqued:
					if canMoveToLeft:
						isStill = false
						isMovingToLeft = true
						finalPositionX = _redondeaPar(initialPositionX - stepSize)
						_ponPos(Vector2(_pos().x - incrementoEnX, _pos().y))

					if leftNearRock and not isFalling:
						SetTrigger("Attack")
						AudioManager.PlayScytheVSRockHit()
						if leftRockToHit == null:
							return false # como a la derecha
						if leftRockToHit.has_method("MoveToLeft"): leftRockToHit.call("MoveToLeft", 1)
						isStill = false
						isWaitingAfterHitRock = true
						initialTime = GameManager.time
						finalTime = initialTime + waitingSecondsAfterHitRock

					if leftNearTerrain and not isFalling:
						SetTrigger("Attack")
						if leftTerrainToHit.has_method("Dissolve"): leftTerrainToHit.call("Dissolve")
						isStill = false
						isMovingToLeft = true

					if leftNearDemon and not isFalling:
						SetTrigger("Attack")
						if leftDemonToHit.has_method("GoToHeavenOrHell"): leftDemonToHit.call("GoToHeavenOrHell", direction)
						isStill = false
						isMovingToLeft = true
						finalPositionX = _redondeaPar(initialPositionX - stepSize)
				# Fin de if (!bloqued)
			# Fin de else if (wantMoveToLeft)
			elif wantMoveToUp:
				if canMoveToUp:
					isStill = false
					isMovingUp = true
					finalPositionY = _redondeaPar(initialPositionY + stepSize)
					_ponPos(Vector2(_pos().x, _pos().y + incrementoEnY))
				elif isOnDoor: # Si no puede subir y está delante de una puerta, la cruza
					# Nos vamos a la primera puerta del nivel que no sea la puerta sobre la que estamos.
					# Usamos las instancias que creó LevelManager al dibujar el nivel: así no buscamos en la escena
					# y no se incluyen las puertas de pincel del editor de niveles
					var destinationDoor: DoorBehaviour = null
					var doorsList: Variant = LevelManager.doorsInstances()
					if doorsList != null:
						for door in doorsList:
							# Si la puerta está en otra posición y tiene DoorBehaviour, es la de destino
							if is_instance_valid(door) and door.global_position != sourceDoorPosition and door is DoorBehaviour:
								destinationDoor = door
								break

					if destinationDoor != null:
						# Si la puerta está bloqueada, emitimos sonido y no hacemos movimiento
						if destinationDoor.isBlocked:
							# Emitimos el sonido de intentar abrir la puerta
							AudioManager.PlayDoorBlocked()
						else: # Si no está bloqueada, abrimos la puerta origen y nos desplazamos
							var destinationPos := _aUnity(destinationDoor.global_position)

							# Emitimos el sonido de abrir la puerta
							AudioManager.PlayDoorOpen()
							if sourceDoor != null and is_instance_valid(sourceDoor) and sourceDoor is DoorBehaviour:
								(sourceDoor as DoorBehaviour).openDoor() # Animamos la puerta origen
							_ponPos(Vector2(destinationPos.x, destinationPos.y - 1)) # El pivote de la puerta está 1 unidad por encima de los pies del personaje
					# Quitamos el control durante un instante
					blockMovement(0.5) # TODO: revisar si hay algo más elegante
			# Fin de else if (wantMoveToUp)
			elif wantMoveToDown:
				if canMoveToDown:
					isStill = false
					isMovingDown = true
					finalPositionY = _redondeaPar(initialPositionY - stepSize)
					_ponPos(Vector2(_pos().x, _pos().y - incrementoEnY))
			# Fin de else if (wantMoveToDown)

		####################################################
		####	EN MOVIMIENTO
		####################################################
		else: # Si está en movimiento, !isStill
			if isMovingToRight:
				# Si está en movimiento, avanzamos hasta completar el paso
				if _pos().x < finalPositionX - incrementoEnX:
					_ponPos(Vector2(_pos().x + incrementoEnX, _pos().y))
					lastTimeInLeftOrRightMovement = GameManager.time

					# Si mira hacia el lado contrario al movimiento, lo giramos
					if incrementoEnX * direction < 0.0:
						FlipCharacterDirection()
				else:
					# Último tramo: lo colocamos justo en la celda de destino
					_ponPos(Vector2(finalPositionX, _pos().y))
					# Se ha detenido y lo marcamos como parado
					isStill = true
					isMovingToRight = false
					isMovingToLeft = false
			elif isMovingToLeft:
				# Si está en movimiento, avanzamos hasta completar el paso
				if _pos().x > finalPositionX + incrementoEnX:
					_ponPos(Vector2(_pos().x - incrementoEnX, _pos().y))
					lastTimeInLeftOrRightMovement = GameManager.time

					if -incrementoEnX * direction < 0.0:
						FlipCharacterDirection()
				else:
					_ponPos(Vector2(finalPositionX, _pos().y))
					# Se ha detenido y lo marcamos como parado
					isStill = true
					isMovingToRight = false
					isMovingToLeft = false
			elif isMovingUp:
				# Si está en movimiento, avanzamos hasta completar el paso
				if _pos().y < finalPositionY - incrementoEnY:
					_ponPos(Vector2(_pos().x, _pos().y + incrementoEnY))
				else:
					_ponPos(Vector2(_pos().x, finalPositionY))
					# Se ha detenido y lo marcamos como parado
					isStill = true
					isMovingUp = false
					isMovingDown = false
			elif isMovingDown:
				# Si está en movimiento, avanzamos hasta completar el paso
				if _pos().y > finalPositionY + incrementoEnY:
					_ponPos(Vector2(_pos().x, _pos().y - incrementoEnY))
				else:
					_ponPos(Vector2(_pos().x, finalPositionY))
					# Se ha detenido y lo marcamos como parado
					isStill = true
					isMovingUp = false
					isMovingDown = false
			elif isFalling:
				# Primera caída: durante la espera no se mueve
				if waits < 1 and GameManager.time < finalTime:
					# Si mientras espera resulta que ya no puede caer, lo detenemos
					if not canFall:
						isStill = true
						isFalling = false
				else:
					# Si está en movimiento, avanzamos hasta completar el paso
					if _pos().y > finalPositionY + incrementoEnY:
						_ponPos(Vector2(_pos().x, _pos().y - incrementoEnY))
					else:
						_ponPos(Vector2(_pos().x, finalPositionY))
						# Se ha detenido y lo marcamos como parado
						isStill = true
						isFalling = false
						waits += 1

			elif isWaitingAfterHitRock:
				if GameManager.time < finalTime:
					pass # No hace nada hasta que termina la pausa
				else:
					isStill = true
					isWaitingAfterHitRock = false
		# Fin del bloque if (isStill) ... else
	# Fin de if (!bloqued)
	return true


## Gira el personaje invirtiendo direction y la escala X
func FlipCharacterDirection() -> void:
	# Giramos el personaje invirtiendo la dirección
	direction *= -1
	# La escala X es la original por la dirección
	scale.x = originalXScale * direction


## Bloquea el movimiento del personaje durante un rato con una corrutina.
## Se usa al cambiar de dirección y al cruzar una puerta.
func blockMovement(waitSeconds: float) -> void:
	bloqued = true
	unlockMovementCR(waitSeconds)


## Corrutina auxiliar de blockMovement: espera y pone bloqued a false.
## No usar sin poner antes bloqued = true.
func unlockMovementCR(waitSeconds: float) -> void:
	if await _espera(waitSeconds, _generacion):
		bloqued = false


## OnTriggerStay2D / OnTriggerExit2D con las puertas (tag Door). En Unity el trigger de la puerta avisa al
## personaje en cada paso de física; aquí se pregunta, antes de cada Update, a los Area2D de las puertas si
## solapan el cuerpo del personaje (su lista de solapes se actualiza en cada paso de física, como en Unity).
func _compruebaPuertas() -> void:
	var enPuerta := false
	for door in get_tree().get_nodes_in_group("Door"):
		var trigger := door.get_node_or_null("Area2D") as Area2D
		if trigger != null and trigger.monitoring and trigger.overlaps_body(propioCollider):
			# OnTriggerStay2D: la guarda como puerta origen
			sourceDoor = door
			sourceDoorPosition = door.global_position
			enPuerta = true
	isOnDoor = enPuerta # sin solape: OnTriggerExit2D


# --- Animación (Player.controller, design D4) ---

## Reproduce un paso. Lo llama un evento de la animación Walking.
func PlayDeathFootStepClip() -> void:
	AudioManager.PlayDeathFootStepClip()


## Reproduce el sonido de trepar. Lo llama un evento de la animación Climbing.
func PlayDeathClimbing() -> void:
	AudioManager.PlayDeathClimbing()


## Reproduce el sonido de tocar el suelo tras caer. Lo llama ProcessAnimation.
func PlayDeathGrounding() -> void:
	AudioManager.PlayDeathGrounding()


var firstGrounding: bool = true # True desde que empieza a caer hasta que vuelve a tocar suelo y suena PlayDeathGrounding


## Pasa al Animator el estado calculado en este fotograma: si tiene el control, si está bajo una roca o NPC,
## cayendo, sobre suelo firme, en una escalera o andando. Al tocar suelo tras una caída reproduce el sonido de aterrizaje.
func ProcessAnimation() -> void:
	SetBool("NoControl", playerControlID != GameManager.GetPlayerControlID())

	# Si está debajo de algo pesado cambia a la animación de aguantar la roca
	SetBool("IsUnderRock", upNearDemon or upNearRock)

	# Si está cayendo
	SetBool("IsFalling", isFalling)
	if isFalling:
		firstGrounding = true # Al volver a tocar suelo sonará de nuevo el aterrizaje

	var isGrounded := downNearTerrain or downNearRock or downNearDemon or downNearWall or isOverLadder or downNearPlayer
	# Si está sobre algo firme
	SetBool("IsGrounded", isGrounded)
	# Reproducimos el sonido de tocar suelo solo la primera vez que lo toca
	if isGrounded and firstGrounding:
		PlayDeathGrounding()
		firstGrounding = false

	# Si quiere moverse en cualquier dirección sin estar sobre algo firme, es que está en una escalera:
	# los controles solo se atienden sobre suelo firme o en una escalera
	var wantMove := wantMoveToUp or wantMoveToDown or wantMoveToLeft or wantMoveToRight
	SetBool("IsMovingUpOrDown", wantMove and not isGrounded)
	SetBool("IsOnLadder", isOnLadder)
	# Si está sobre algo firme y se quiere mover a la derecha o a la izquierda
	SetBool("IsMovingRightOrLeft", (wantMoveToLeft or wantMoveToRight) and isGrounded)


## Activa el trigger AttackEnd del Animator. Lo llama un evento al final de la animación Attack.
func setTriggerAttackEnd() -> void:
	SetTrigger("AttackEnd")


## Estado inicial y parámetros de Player.controller (los bool empiezan en false y los trigger sin activar)
const ESTADO_INICIAL := "Stand"
const PARAMETROS_INICIALES := {
	"IsFalling": false, "IsGrounded": false, "IsOnLadder": false, "IsUnderRock": false,
	"IsMovingUpOrDown": false, "IsMovingRightOrLeft": false, "NoControl": false,
	"Attack": false, "AttackEnd": false,
}
const TRIGGERS := ["Attack", "AttackEnd"]

## Transiciones de Player.controller en el orden del controller (.port/animaciones.md): estado -> [destino,
## condiciones]. Todas sin tiempo de salida y de duración 0. Cada condición es [parámetro, valor]; para un trigger,
## [nombre, true] significa "activado", y la transición lo consume.
const TRANSICIONES := {
	"Stand": [
		["Falling", [["IsFalling", true]]],
		["Climbing", [["IsOnLadder", true], ["IsMovingUpOrDown", true]]],
		["StandUnderRock", [["IsUnderRock", true]]],
		["StandClimbing", [["IsOnLadder", true], ["IsMovingUpOrDown", false], ["IsGrounded", false]]],
		["Walking", [["IsMovingRightOrLeft", true], ["IsGrounded", true]]],
		["StandNoScythe", [["NoControl", true]]],
	],
	"Falling": [
		["Stand", [["IsGrounded", true]]],
	],
	"Climbing": [
		["Stand", [["IsGrounded", true]]],
		["Falling", [["IsFalling", true]]],
		["StandClimbing", [["IsMovingUpOrDown", false]]],
	],
	"StandUnderRock": [
		["Stand", [["IsUnderRock", false]]],
		["StandUnderRockNoScythe", [["NoControl", true], ["IsUnderRock", true]]],
	],
	"StandClimbing": [
		["Stand", [["IsGrounded", true]]],
		["Falling", [["IsFalling", true]]],
		["Climbing", [["IsMovingUpOrDown", true]]],
		["StandClimbingNoScythe", [["NoControl", true]]],
	],
	"Walking": [
		["Stand", [["IsMovingRightOrLeft", false], ["IsGrounded", true]]],
		["Falling", [["IsFalling", true]]],
		["StandClimbing", [["IsOnLadder", true], ["IsGrounded", false]]],
	],
	"Attack": [
		["Stand", [["AttackEnd", true]]],
	],
	"StandNoScythe": [
		["Stand", [["NoControl", false]]],
	],
	"StandClimbingNoScythe": [
		["StandClimbing", [["NoControl", false]]],
	],
	"StandUnderRockNoScythe": [
		["StandUnderRock", [["NoControl", false], ["IsUnderRock", true]]],
		["Stand", [["IsUnderRock", false]]],
	],
}
## AnyState -> Attack si Attack (CanTransitionToSelf: también desde Attack, reiniciándolo)
const TRANSICIONES_ANY_STATE := [
	["Attack", [["Attack", true]]],
]

var estadoAnimator: String = ESTADO_INICIAL
var parametrosAnimator: Dictionary = PARAMETROS_INICIALES.duplicate()


## animator.SetBool
func SetBool(nombre: String, valor: bool) -> void:
	parametrosAnimator[nombre] = valor


## animator.SetTrigger: queda activado hasta que lo consume una transición
func SetTrigger(nombre: String) -> void:
	parametrosAnimator[nombre] = true


## Actualización del Animator de Unity: tras los Update, una vez por fotograma. Primero las transiciones de
## AnyState y después las del estado actual, en el orden del controller; como mucho una transición por fotograma
## (todas son de duración 0). Al entrar en un estado su clip empieza desde el principio.
func _evaluaAnimator() -> void:
	for t in TRANSICIONES_ANY_STATE:
		if _cumple(t[1]):
			_cambiaEstado(t[0], t[1])
			return
	for t in TRANSICIONES.get(estadoAnimator, []):
		if _cumple(t[1]):
			_cambiaEstado(t[0], t[1])
			return


func _cumple(condiciones: Array) -> bool:
	for c in condiciones:
		if parametrosAnimator[c[0]] != c[1]:
			return false
	return true


func _cambiaEstado(destino: String, condiciones: Array) -> void:
	# Los trigger de las condiciones se consumen al disparar la transición
	for c in condiciones:
		if c[0] in TRIGGERS:
			parametrosAnimator[c[0]] = false
	estadoAnimator = destino
	if animator.current_animation == destino:
		animator.stop() # Transición al mismo estado (Attack): el clip vuelve a empezar
	animator.play(destino)


## El Animator vuelve a su estado inicial y a sus parámetros por defecto (al activarse el nodo)
func _reiniciaAnimator() -> void:
	estadoAnimator = ESTADO_INICIAL
	parametrosAnimator = PARAMETROS_INICIALES.duplicate()
	if animator != null:
		animator.stop()
		animator.play(ESTADO_INICIAL)


# --- Rayos de física (design D2) ---

## Posición del personaje al empezar el PhysicsCheck en curso; Raycast y RaycastTodos la usan como origen
var posicionPhysicsCheck: Vector2

## Collider de este personaje. Está en playerLayer, igual que el otro personaje, y hay que descartarlo: el
## personaje se mueve por su posición en Update y su cuerpo en el mundo físico se queda atrás hasta el siguiente
## paso de física (como en Unity sin sincronización automática). Al subir una escalera el rayo de debajo empezaba
## dentro de su propio collider (queriesStartInColliders) y daba downNearPlayer, como si pisara suelo
var propioCollider: CollisionObject2D

var _espacio: PhysicsDirectSpaceState2D
var _consultaRayo := PhysicsRayQueryParameters2D.new()

## Máximo de impactos de RaycastTodos. Un rayo de 0.2 unidades no toca más de dos o tres colliders: 8 es de sobra
const MAX_IMPACTOS := 8


## Physics2D.Raycast: lanza un rayo desde la posición del personaje más desplazamiento (offset del original, en unidades de Unity) y
## devuelve el primer impacto ({collider, distance}) o un diccionario vacío (el RaycastHit2D que vale false).
func Raycast(desplazamiento: Vector2, rayDirection: Vector2, length: float, mask: int) -> Dictionary:
	# Posición del personaje leída al empezar PhysicsCheck, único sitio desde el que se llama
	var desde := posicionPhysicsCheck + desplazamiento
	_consultaRayo.from = _aGodot(desde)
	_consultaRayo.to = _aGodot(desde + rayDirection * length)
	_consultaRayo.collision_mask = mask
	_consultaRayo.exclude = []
	var hit := _espacio.intersect_ray(_consultaRayo)
	if hit.is_empty():
		return hit
	return {"collider": hit["collider"], "distance": _distancia(desde, hit["position"])}


## Physics2D.Raycast con ContactFilter2D: devuelve todos los colliders de mask que toca el rayo, no solo el
## primero, con su distancia. intersect_ray solo da el primero: se repite excluyendo los ya encontrados.
## El collider propio se excluye desde el principio (ImpactoMasCercano del original lo descarta).
func RaycastTodos(desplazamiento: Vector2, rayDirection: Vector2, length: float, mask: int) -> Array:
	var desde := posicionPhysicsCheck + desplazamiento # Leída al empezar PhysicsCheck, único sitio desde el que se llama
	_consultaRayo.from = _aGodot(desde)
	_consultaRayo.to = _aGodot(desde + rayDirection * length)
	_consultaRayo.collision_mask = mask
	var excluidos: Array[RID] = [propioCollider.get_rid()]
	var impactos: Array = []
	while impactos.size() < MAX_IMPACTOS:
		_consultaRayo.exclude = excluidos
		var hit := _espacio.intersect_ray(_consultaRayo)
		if hit.is_empty():
			break
		impactos.append({"collider": hit["collider"], "distance": _distancia(desde, hit["position"])})
		excluidos.append(hit["rid"])
	return impactos


## Devuelve el impacto más cercano de impactos cuyo collider está en una de las capas de mask, o un diccionario
## vacío si no hay ninguno. Equivale a haber lanzado un rayo solo con esas capas. Descarta el collider de este
## mismo personaje.
func ImpactoMasCercano(impactos: Array, mask: int) -> Dictionary:
	var masCercano := {}
	for impacto in impactos:
		var collider: Object = impacto["collider"]
		if collider == propioCollider:
			continue # El propio personaje no cuenta
		var estaEnLaCapa := (mask & (collider as CollisionObject2D).collision_layer) != 0
		if estaEnLaCapa and (masCercano.is_empty() or impacto["distance"] < masCercano["distance"]):
			masCercano = impacto
	return masCercano


## collider.gameObject: el collider es un cuerpo o área hijo de la raíz del prefab (el GameObject de Unity)
func _elemento(impacto: Dictionary) -> Node:
	return (impacto["collider"] as Node).get_parent()


func _distancia(desdeUnity: Vector2, puntoGodot: Vector2) -> float:
	return desdeUnity.distance_to(_aUnity(puntoGodot))


# --- Utilidades (design D1, D5) ---

## transform.position en unidades de Unity
func _pos() -> Vector2:
	return _aUnity(global_position)


## transform.SetPositionAndRotation(posición, Quaternion.identity), en unidades de Unity
func _ponPos(posicion: Vector2) -> void:
	global_position = _aGodot(posicion)
	rotation = 0.0


static func _aUnity(p: Vector2) -> Vector2:
	return Vector2(p.x / PX, -p.y / PX)


static func _aGodot(p: Vector2) -> Vector2:
	return Vector2(p.x * PX, -p.y * PX)


## Mathf.Round: redondea al par en los empates (.5); round() de Godot redondea lejos del cero
static func _redondeaPar(v: float) -> float:
	var r := roundf(v)
	if absf(fmod(v, 1.0)) == 0.5:
		r = 2.0 * roundf(v / 2.0)
	return r


## yield return new WaitForSeconds(segundos) dentro de una corrutina iniciada con la generación gen.
## Unity reanuda la corrutina tras el Update del primer fotograma en que Time.time >= fin, así que su efecto se ve
## en el Update siguiente; aquí se reanuda al empezar el Update siguiente a ese (señal _fotograma).
## Devuelve false si la corrutina se ha cortado (nodo desactivado mientras esperaba).
func _espera(segundos: float, gen: int) -> bool:
	var fin := GameManager.time + segundos
	var anterior := GameManager.time
	while true:
		await _fotograma
		if gen != _generacion:
			return false
		if anterior >= fin:
			return true
		anterior = GameManager.time
	return false


## GameObject.SetActive: inactivo -> oculto y sin procesar
static func _setActive(n: Node, activo: bool) -> void:
	if n is CanvasItem:
		n.visible = activo
	n.process_mode = Node.PROCESS_MODE_INHERIT if activo else Node.PROCESS_MODE_DISABLED
