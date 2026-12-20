## Port de CurtainsManager.cs.
## Gestiona el telón de las transiciones: dos cortinas (A por la izquierda y B por la derecha) que se cierran
## sobre la cámara antes de cambiar de escena o de nivel y se abren después.
## Hay varios pares de cortinas (5 en las escenas); al cerrar se elige uno al azar y se guarda en
## GameManager.curtainIndex para abrir con el mismo par tras la carga.
## Es un singleton DontDestroyOnLoad: el primero que se carga se mueve a la raíz del árbol y sobrevive a los
## cambios de escena; los de las escenas siguientes se destruyen. Las cortinas instanciadas no son persistentes:
## van a la escena actual, se destruyen con ella e initialize las vuelve a crear.
class_name CurtainsManager
extends Node2D

## Instancia única que persiste entre escenas.
static var instance: CurtainsManager

var cameraX: float # Posición X de la cámara principal al llamar a initialize, en unidades de mundo
var cameraY: float # Posición Y de la cámara principal al llamar a initialize, en unidades de mundo

## Prefabs de las cortinas izquierdas (A). Cada índice forma pareja con el mismo índice de curtainBPrefab.
@export var curtainAPrefab: Array[PackedScene] = []
var curtainA: Array[Node2D] = [] # Instancias de curtainAPrefab en la escena actual; Awake ajusta su tamaño
## Prefabs de las cortinas derechas (B). Cada índice forma pareja con el mismo índice de curtainAPrefab.
@export var curtainBPrefab: Array[PackedScene] = []
var curtainB: Array[Node2D] = [] # Instancias de curtainBPrefab en la escena actual; Awake ajusta su tamaño

# Posiciones X de las cortinas, en unidades de mundo, calculadas respecto a la cámara
var curtainAOpenX: float # Cortina A abierta: initialDistanceX a la izquierda de la cámara
var curtainAClosedX: float # Cortina A cerrada: 10 a la izquierda de la cámara
var curtainBOpenX: float # Cortina B abierta: initialDistanceX a la derecha de la cámara
var curtainBClosedX: float # Cortina B cerrada: 10 a la derecha de la cámara
var curtainsY: float # Altura de las cortinas: la Y de la cámara

## Velocidad por defecto de las cortinas, en unidades de mundo por segundo. La usan todos los que abren o cierran el telón.
static var defaultCurtainsSpeed: float = 40.0

var initialDistanceX: float = 35 # Distancia en X, en unidades de mundo, de la cámara a cada cortina abierta (fuera de la vista)

## Número de pares completos de cortinas: si los arrays tienen distinto tamaño, sobran las del más largo
func curtainPairsCount() -> int:
	return mini(curtainAPrefab.size(), curtainBPrefab.size())


## Awake: patrón singleton con DontDestroyOnLoad
func _ready() -> void:
	if instance != null and is_instance_valid(instance) and instance != self:
		# Si ya existe otro, destruimos este y salimos: solo puede haber un CurtainsManager
		queue_free()
		return
	# Establecemos la referencia estática a este objeto
	instance = self
	# Mantenemos el objeto vivo entre diferentes cargas de escena
	_dontDestroyOnLoad.call_deferred()
	curtainA.resize(curtainPairsCount())
	curtainB.resize(curtainPairsCount())


func _dontDestroyOnLoad() -> void:
	var raiz := get_tree().root
	if get_parent() != raiz:
		var posicion := global_position
		reparent(raiz)
		global_position = posicion


## Calcula las posiciones de las cortinas respecto a la cámara principal y las coloca abiertas.
## Si alguna cortina no existe (por ejemplo, porque se destruyó al cambiar de escena), la instancia de nuevo.
## Devuelve true si todas las cortinas están listas; false si no hay cámara principal o falló la instanciación.
func initialize() -> bool:
	# Camera.main: la primera cámara con la etiqueta MainCamera
	var camara := get_tree().get_first_node_in_group("MainCamera") as Node2D
	if camara == null:
		push_warning("CurtainsManager: no hay cámara principal (grupo MainCamera); no se puede usar el telón")
		return false
	cameraX = camara.global_position.x / 16.0
	cameraY = -camara.global_position.y / 16.0
	curtainAOpenX = cameraX - initialDistanceX
	curtainAClosedX = cameraX - 10
	curtainBOpenX = cameraX + initialDistanceX
	curtainBClosedX = cameraX + 10
	curtainsY = cameraY
	var escena := _escenaActual()
	if escena == null:
		push_warning("CurtainsManager: no hay escena actual donde poner las cortinas")
		return false
	for i in curtainPairsCount():
		if curtainAPrefab[i] == null or curtainBPrefab[i] == null:
			# Por ejemplo, un prefab sin asignar
			push_error("CurtainsManager: falta el prefab de cortina %d" % i)
			return false
		if not is_instance_valid(curtainA[i]):
			curtainA[i] = curtainAPrefab[i].instantiate()
			escena.add_child(curtainA[i])
		_coloca(curtainA[i], curtainAOpenX)
		if not is_instance_valid(curtainB[i]):
			curtainB[i] = curtainBPrefab[i].instantiate()
			escena.add_child(curtainB[i])
		_coloca(curtainB[i], curtainBOpenX)
	return curtainPairsCount() > 0


## Abre el telón lanzando openCurtainsCR sin esperarlo.
func openCurtains(stepX: float) -> void:
	openCurtainsCR(stepX)


## Coloca cerrado el par de cortinas de GameManager.curtainIndex, lo mantiene así 0.5 segundos
## y lo abre a la velocidad stepX con su sonido. Si las cortinas no están listas, no hace nada.
func openCurtainsCR(stepX: float) -> void:
	if not initialize():
		return
	# Al abrir las cortinas leemos el índice usado para cerrarlas
	var index := GameManager.curtainIndex
	if index < 0 or index >= curtainPairsCount():
		index = 0
	# Mantenemos un poco de tiempo cerradas las cortinas
	_coloca(curtainA[index], curtainAClosedX)
	_coloca(curtainB[index], curtainBClosedX)
	await get_tree().create_timer(0.5, false).timeout
	# Reproducimos el sonido de apertura
	AudioManager.PlayOpenCurtainClip()
	# Abrimos las cortinas: cada frame se mueven stepX * Time.deltaTime hasta llegar a la posición abierta
	var positionAX := curtainAClosedX
	var positionBX := curtainBClosedX
	while positionAX >= curtainAOpenX and positionBX <= curtainBOpenX:
		if not _parValido(index):
			return
		_coloca(curtainA[index], positionAX)
		_coloca(curtainB[index], positionBX)
		await get_tree().process_frame
		positionAX = positionAX - stepX * get_process_delta_time()
		positionBX = positionBX + stepX * get_process_delta_time()
	# El bucle se queda corto según deltaTime: colocamos las cortinas justo en la posición abierta
	if not _parValido(index):
		return
	_coloca(curtainA[index], curtainAOpenX)
	_coloca(curtainB[index], curtainBOpenX)
	await get_tree().process_frame


## Cierra el telón lanzando closeCurtainsCR sin esperarlo.
func closeCurtains(stepX: float) -> void:
	closeCurtainsCR(stepX)


## Elige al azar un par de cortinas, lo guarda en GameManager.curtainIndex para la apertura
## y lo cierra a la velocidad stepX con su sonido. Si las cortinas no están listas, no hace nada.
func closeCurtainsCR(stepX: float) -> void:
	if not initialize():
		return
	# Al cerrar las cortinas elegimos un índice de cortina aleatorio; se usará también al abrirlas
	var index := randi_range(0, curtainPairsCount() - 1) # Random.Range(0, n) con enteros excluye n
	# Se guarda en GameManager (estático) para que openCurtainsCR use el mismo par tras cargar la escena
	GameManager.curtainIndex = index
	# Reproducimos el sonido de cierre
	AudioManager.PlayCloseCurtainClip()
	# Cerramos las cortinas: cada frame se mueven stepX * Time.deltaTime hasta llegar a la posición cerrada
	var positionAX := curtainAOpenX
	var positionBX := curtainBOpenX
	while positionAX <= curtainAClosedX and positionBX >= curtainBClosedX:
		if not _parValido(index):
			return
		_coloca(curtainA[index], positionAX)
		_coloca(curtainB[index], positionBX)
		await get_tree().process_frame
		positionAX = positionAX + stepX * get_process_delta_time()
		positionBX = positionBX - stepX * get_process_delta_time()
	# El bucle se pasa o se queda corto según deltaTime: colocamos las cortinas justo en la posición cerrada
	if not _parValido(index):
		return
	_coloca(curtainA[index], curtainAClosedX)
	_coloca(curtainB[index], curtainBClosedX)
	await get_tree().process_frame


## SetPositionAndRotation(new Vector3(x, curtainsY, 0)) en unidades de Unity
func _coloca(cortina: Node2D, x: float) -> void:
	cortina.global_position = Vector2(x * 16.0, -curtainsY * 16.0)
	cortina.rotation = 0


## En Unity, mover una cortina destruida (la escena cambió con el telón en marcha) lanza una excepción que
## termina la corrutina; aquí la corrutina comprueba esto antes de cada movimiento y termina igual
func _parValido(index: int) -> bool:
	return is_instance_valid(curtainA[index]) and is_instance_valid(curtainB[index])


func _escenaActual() -> Node:
	var arbol := get_tree()
	return arbol.current_scene
