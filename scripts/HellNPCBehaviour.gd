## Port de HellNPCBehaviour.cs (elementos-de-nivel, design D2 a D4): base de los NPC que van al infierno al ser
## golpeados, DemonBehaviour y GargoyleBehaviour. Reúne lo que comparten:
##   - los tilemaps;
##   - el bucle de movimiento celda a celda (cada subclase implementa PhysicsCheck y ProcessMovement);
##   - la caída al infierno y el salpicón de lava;
##   - los rayos de detección.
## luzSalpiconLavaPrefab no se porta: su Instantiate está comentado en el original.
class_name HellNPCBehaviour
extends NPCBehaviour

## Dibujar las comprobaciones del entorno (solo informativo: no se dibujan)
@export var drawDebugRaycasts: bool = false

## Primer prefab del salpicón de lava que se instancia cuando el NPC golpeado llega al fondo. Los efectos se borran
## solos al terminar
@export var salpiconLavaPrefab: PackedScene
## Segundo prefab del salpicón de lava, en la misma posición que salpiconLavaPrefab
@export var salpiconLava2Prefab: PackedScene

## Capas de las rocas, el terreno, el jugador y los demonios, para detectar lo que tiene al lado
@export_flags_2d_physics var rocksLayer: int = 1 << 11
@export_flags_2d_physics var terrainLayer: int = 1 << 12
@export_flags_2d_physics var playerLayer: int = 1 << 13
@export_flags_2d_physics var demonsLayer: int = 1 << 10

@export_group("Caída al infierno")
## Impulso hacia arriba del pequeño salto que da al ser golpeado
@export var impulsoSalto: float = 5.0
## Segundos entre el salto y el empujón hacia abajo
@export var segundosAntesDeCaer: float = 0.2
## Par de giro que se aplica al caer. El signo lo decide el sentido del golpe
@export var torqueGiro: float = 500.0
## Impulso hacia abajo con el que cae al infierno
@export var impulsoCaida: float = 15.0
## Segundos desde el empujón hasta que se desactiva y se descuenta de demonsAlive
@export var segundosHastaDesactivar: float = 1.5
@export_group("")

var laddersTilemap: TileMapLayer
var platformTilemap: TileMapLayer

var disableMainPhysicsAndMovement: bool = false # true tras el golpe o si faltan los tilemaps: deja de ejecutar PhysicsCheck y ProcessMovement
var stepSize: float = 2.0 # movimiento permitido en cada paso: una celda del tilemap, que mide 2 unidades de mundo
var lava: bool = false # para que el salpicón solo se instancie una vez

var _det: DeteccionRejilla


## Awake: además de los nodos comunes, busca por grupo los tilemaps de escaleras y plataformas. Si falta alguno,
## avisa y desactiva el movimiento. Start (Rigidbody2D en Kinematic) no hace falta: dinamico empieza a false
func _ready() -> void:
	super()
	laddersTilemap = buscaTilemap("LaddersTileMap")
	platformTilemap = buscaTilemap("PlatformsTileMap")
	if laddersTilemap == null or platformTilemap == null:
		disableMainPhysicsAndMovement = true
	_det = DeteccionRejilla.new(self)


## TileMapLayer del nodo con el grupo (tag) indicado, o null (con un error en consola)
func buscaTilemap(etiqueta: String) -> TileMapLayer:
	var objeto := get_tree().get_first_node_in_group(etiqueta) as TileMapLayer
	if objeto == null:
		push_error("%s: no hay ningún TileMapLayer con el grupo %s" % [name, etiqueta])
	return objeto


## Mientras está vivo, comprueba el entorno y procesa el movimiento. Tras el golpe, cuando baja de y = 2,5 (el fondo
## del nivel), suena la salpicadura y se instancia el salpicón de lava una sola vez
func Update() -> void:
	if not disableMainPhysicsAndMovement:
		PhysicsCheck()
		ProcessMovement()

	var pos := DeteccionRejilla.aUnity(global_position)
	if pos.y < 2.5 and hit and not lava:
		# controlamos que haya sido golpeado: útil en las pruebas porque hay demonios por debajo de 0
		lava = true
		var variablePos := randf_range(-0.75, 0.75) # la altura del salpicón es variable
		var lavaPosition := Vector2(pos.x, 1.0 + variablePos)
		AudioManager.PlayDemonSplash()
		instanciaEfecto(salpiconLavaPrefab, lavaPosition)
		instanciaEfecto(salpiconLava2Prefab, lavaPosition)


## Instancia prefab en posicion (unidades de Unity), sin girar. Si no está asignado, avisa y no hace nada
func instanciaEfecto(prefab: PackedScene, posicion: Vector2) -> void:
	if prefab == null:
		push_warning("%s: falta asignar un prefab del salpicón de lava" % name)
		return
	var efecto := prefab.instantiate() as Node2D
	efecto.position = DeteccionRejilla.aGodot(posicion)
	# Instantiate sin padre: a la raíz de la escena, como las demás instancias del nivel (al final de Main)
	get_parent().add_child(efecto)


## Revisa lo que rodea al NPC y actualiza sus indicadores de entorno. Lo implementa cada subclase
func PhysicsCheck() -> void:
	pass


## Mueve al NPC una celda (stepSize) de forma progresiva según lo detectado. Lo implementa cada subclase
func ProcessMovement() -> void:
	pass


## Grito propio del NPC al empezar la caída al infierno. Lo implementa cada subclase
func reproduceGrito() -> void:
	pass


## Inicia la caída al infierno. GoToHeavenOrHell ya ha comprobado y marcado hit
func iniciaMuerte(direction: int) -> void:
	AudioManager.PlayDeathImpactDemon()
	disableMainPhysicsAndMovement = true # desactivamos las físicas propias del juego
	GoToHeavenOrHellMovementCR(direction)


## Corrutina que manda al NPC al infierno: grita, espera segundosPausaGolpe, prepara la salida, trae el sprite al
## frente, da un pequeño salto y, segundosAntesDeCaer después, gira y se empuja hacia abajo.
## Programa desactivaYRestaDemon a los segundosHastaDesactivar.
## direction: si es positivo gira en sentido horario y, si no, en sentido antihorario
func GoToHeavenOrHellMovementCR(direction: int) -> void:
	var gen := _generacion
	reproduceGrito()

	if not await _espera(segundosPausaGolpe, gen): # pausa no bloqueante al estar en corrutina
		return
	preparaSalidaDelNivel()
	# sortingLayerName = "Default": traemos el sprite al frente para que no quede detrás del jugador. Las luces 2D
	# del original iluminan por capa de orden: pasa también a las luces de Default
	z_index = Z_DEFAULT
	light_mask = LUZ_DEFAULT

	AddImpulse(DeteccionRejilla.ARRIBA * impulsoSalto) # pequeño salto antes de caer
	if not await _espera(segundosAntesDeCaer, gen):
		return

	# le añadimos un giro y una fuerza
	AddTorque(-torqueGiro if direction > 0 else torqueGiro)
	AddImpulse(DeteccionRejilla.ABAJO * impulsoCaida)
	invoca(desactivaYRestaDemon, segundosHastaDesactivar) # esperamos a que salga de la pantalla para desactivarlo


## Raycast desde la posición del NPC desplazada desplazamiento (el offset del original, en unidades de Unity). {} si no choca con nada de mask
func Raycast(desplazamiento: Vector2, rayDirection: Vector2, length: float, mask: int) -> Dictionary:
	return _det.raycast(DeteccionRejilla.aUnity(global_position) + desplazamiento, rayDirection, length, mask)


## Raycast que devuelve todos los colliders de mask que toca, no solo el primero
func RaycastTodos(desplazamiento: Vector2, rayDirection: Vector2, length: float, mask: int) -> Array:
	return _det.raycastTodos(DeteccionRejilla.aUnity(global_position) + desplazamiento, rayDirection, length, mask)


## Impacto más cercano de impactos cuyo collider está en una de las capas de mask, o {} si no hay ninguno
func ImpactoMasCercano(impactos: Array, mask: int) -> Dictionary:
	return _det.impactoMasCercano(impactos, mask)
