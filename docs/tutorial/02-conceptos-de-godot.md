# 2. Conceptos de Godot

> **Lo que aprenderás:**
> - Qué son los nodos, las escenas y el árbol de escena, con el jugador como ejemplo.
> - Cómo es un fichero `.tscn` por dentro.
> - Cómo se escribe un script: `extends`, `class_name`, `@export`, variables estáticas.
> - El ciclo de vida de un nodo: `_init`, `_ready`, `_process`, `_physics_process`, `_exit_tree`, `_notification`.
> - Señales, grupos e instanciación de escenas.
> - Las equivalencias básicas con Unity.
>
> **Ficheros:** [Player.tscn](../../scenes/prefabs/Player.tscn), [Door.tscn](../../scenes/prefabs/Door.tscn),
> [DoorBehaviour.gd](../../scripts/DoorBehaviour.gd), [TerrainBehaviour.gd](../../scripts/TerrainBehaviour.gd)

## Nodos: las piezas de todo

En Godot **todo es un nodo**. Un nodo es un objeto con un nombre, un tipo y una lista de hijos. El tipo decide qué
sabe hacer:

| Tipo de nodo | Qué hace | Dónde lo usa el juego |
|---|---|---|
| `Node` | Nada por sí mismo: sirve para colgar un script | `GameInputManager`, `LevelManager`, `UIManager` |
| `Node2D` | Tiene posición, rotación y escala en 2D | Raíz de `Main`, textos en el mundo, contenedores |
| `Sprite2D` | Dibuja una textura | Jugador, rocas, demonios, puertas |
| `AnimationPlayer` | Reproduce animaciones de propiedades | Animaciones del personaje, de los NPC y de las puertas |
| `Area2D` | Zona que detecta lo que entra y sale | Trigger de las puertas, clics del ratón |
| `AnimatableBody2D` / `StaticBody2D` | Cuerpo físico que no cae solo | Collider del jugador, de los NPC, del terreno |
| `CollisionShape2D` | La forma (rectángulo, círculo...) de un cuerpo o área | Hijo de cada cuerpo |
| `TileMapLayer` | Una capa de rejilla con tiles | Fondo, plataformas, escaleras |
| `Camera2D` | Decide qué parte del mundo se ve | La cámara principal de cada escena |
| `CanvasLayer` | Una capa de dibujo independiente de la cámara | La interfaz (textos de nivel, contador) |
| `Label` | Texto | Todos los textos |
| `Timer` | Cuenta un tiempo y avisa | El temporizador del arcade |

No hace falta memorizarlo: el editor tiene un buscador de nodos y la ayuda integrada (F1) describe cada uno.

## Escenas: nodos guardados en un fichero

Una **escena** es un árbol de nodos guardado en disco (`.tscn`). Puede ser una pantalla completa (`Main.tscn`, con
cientos de nodos) o algo pequeño que se repite (`Player.tscn`, con cinco). Esta segunda clase es lo que Unity llama
*prefab*; el proyecto conserva ese nombre en la carpeta [scenes/prefabs/](../../scenes/prefabs/).

Así es el jugador:

```
Player (Sprite2D, script PlayerMovementCR.gd)
├── AnimatableBody2D      ← cuerpo físico: los rayos de los demás lo encuentran
│   └── BoxCollider2D     ← su forma: un cuadrado de 32 × 32 px
├── AnimationPlayer       ← animaciones Stand, Walking, Climbing, Attack...
└── ColorController (Node, script ColorController.gd)  ← tiñe de amarillo al co-jugador
```

Y así se ve el fichero por dentro (es texto, puedes abrirlo con cualquier editor):

<!-- fuente: scenes/prefabs/Player.tscn -->
```ini
[ext_resource type="Script" path="res://scripts/PlayerMovementCR.gd" id="2_xd804"]
[ext_resource type="PackedScene" path="res://scenes/prefabs/scythe.tscn" id="3_aiawt"]
# ...
[node name="Player" type="Sprite2D" unique_id=367810393]
light_mask = 512
z_index = 800
texture = ExtResource("1_2ad00")
centered = false
offset = Vector2(-16, -44)
script = ExtResource("2_xd804")
scythePrefab = ExtResource("3_aiawt")

[node name="AnimatableBody2D" type="AnimatableBody2D" parent="." unique_id=1632909371]
collision_layer = 8192
collision_mask = 4294967295
sync_to_physics = false
```

Fíjate en varias cosas:

- `ext_resource` declara los ficheros que usa la escena (texturas, scripts, otras escenas).
- Cada `[node]` dice su nombre, su tipo y su padre (`parent="."` es "hijo de la raíz").
- Debajo van solo las propiedades que **no** tienen el valor por defecto.
- `offset = Vector2(-16, -44)` con `centered = false` coloca el sprite de forma que el **pivote** (la posición del
  nodo) queda en los pies del personaje. Por eso el código suma 1 unidad en Y para hablar del "centro" del cuerpo.
- `collision_layer = 8192` es `1 << 13`: la capa 14, `Player`.
- `z_index = 800`: el orden de dibujo. Más alto, más delante.
- `scythePrefab = ExtResource(...)`: una propiedad del **script**, rellenada desde la escena (lo explicamos con
  `@export` más abajo).

### Instanciar una escena

Para crear un jugador, una roca o un demonio durante la partida se **instancia** su escena: se carga como
`PackedScene` y se llama a `instantiate()`, que devuelve el nodo raíz con todos sus hijos. Después hay que meterlo
en el árbol con `add_child`. El `LevelManager` lo hace con cada elemento del nivel:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
static func Instantiate(prefab: PackedScene, posicion: Vector2) -> Node2D:
	var n := prefab.instantiate() as Node2D
	n.position = posicion
	instance.get_parent().add_child(n)
	return n
```

Se llama `Instantiate` por fidelidad con el `Object.Instantiate` de Unity. Las escenas que se instancian se asignan
en el inspector del `LevelManager` (sus `@export var rockPrefab: PackedScene`, etc.).

## El árbol de escena

Cuando el juego corre, todos los nodos vivos cuelgan de un único árbol, el **SceneTree**:

```
root (Window)
├── GameManagerSingleton        ← autoloads: siempre presentes
├── PersistenceManagerSingleton
├── AudioManagerSingleton
├── UnityInput
├── FPSLimitter
├── CursorVisibility
├── VentanaDesarrollo
├── CurtainsManager             ← nodos "persistentes" que el juego mueve a la raíz (capítulo 3)
└── Main                        ← la escena actual (current_scene)
    ├── Main Camera
    ├── Grid (los TileMapLayer)
    ├── LevelManager
    ├── Player, CoPlayer
    ├── Rock, Daemon, Door...   ← instanciados al dibujar el nivel
    └── ...
```

Cambiar de pantalla es cambiar la escena actual: Godot libera `Main` entera y carga otra (`Title`, por ejemplo).
Los autoloads no se tocan.

Algunas operaciones útiles del árbol que verás en el código:

| Código | Para qué |
|---|---|
| `get_node("AnimationPlayer")` | Un hijo por su nombre (o ruta: `"TextMesh/Label"`) |
| `get_parent()` | El padre |
| `get_tree()` | El SceneTree |
| `get_tree().get_nodes_in_group("Door")` | Todos los nodos de un grupo |
| `get_tree().change_scene_to_file(ruta)` | Cambiar de escena |
| `queue_free()` | Borrar el nodo al final del fotograma |

## Scripts en GDScript

Un **script** añade comportamiento a un nodo. Se "pega" al nodo (propiedad `script`) y **hereda** de su tipo. Este
es el script del terreno, casi completo:

<!-- fuente: scripts/TerrainBehaviour.gd -->
```gdscript
class_name TerrainBehaviour
extends Sprite2D

# ...
@export var explosionPrefab: PackedScene

# ...
func Dissolve() -> void:
	AudioManager.PlayTerrainHit()
	if explosionPrefab != null:
		var explosion := explosionPrefab.instantiate() as Node2D
		explosion.position = global_position
		explosion.rotation = global_rotation
		# Instantiate sin padre: a la raíz de la escena, como las demás instancias del nivel (al final de Main)
		get_parent().add_child(explosion)
	else:
		push_warning("TerrainBehaviour: explosionPrefab sin asignar en " + name)
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
```

Línea a línea:

- `extends Sprite2D`: el script **es** un `Sprite2D` con más cosas. Por eso puede usar `visible`, `global_position`
  o `get_parent()` sin más.
- `class_name TerrainBehaviour`: le da un nombre global. Otros scripts pueden escribir `TerrainBehaviour` como tipo
  (`if algo is TerrainBehaviour`) o llamar a sus funciones estáticas.
- `@export var explosionPrefab: PackedScene`: la variable aparece en el **inspector** del editor y su valor se guarda
  en la escena. Así se conecta el terreno con la escena de la explosión sin escribir rutas en el código.
- `var explosion := ...`: `:=` declara una variable e **infiere** su tipo. Los tipos (`-> void`, `: PackedScene`) son
  opcionales en GDScript, pero el proyecto los usa siempre: el editor avisa de errores antes de ejecutar y el código
  va más rápido.
- `push_warning`: escribe un aviso en la consola sin parar el juego. `push_error` es lo mismo para errores.
- `visible = false` + `process_mode = Node.PROCESS_MODE_DISABLED`: así se "desactiva" un nodo. Deja de dibujarse y de
  ejecutar su código, y su cuerpo físico sale del mundo físico, así que los rayos ya no lo ven. Es el equivalente al
  `SetActive(false)` de Unity; el proyecto lo encapsula en `_setActive` ([LevelManager.gd:1388](../../scripts/LevelManager.gd#L1388)).

### Variables y funciones estáticas

Una variable `static var` pertenece a la **clase**, no a cada nodo: hay una sola copia, compartida por todos y que
dura toda la ejecución. El juego las usa muchísimo para el estado global, como en el C# original:

<!-- fuente: scripts/GameManager.gd -->
```gdscript
## Nivel actual que se está jugando
static var currentLevel: int = 1
```

Desde cualquier script se lee como `GameManager.currentLevel`. Igual con las funciones: `static func` se llama con
el nombre de la clase, `LevelManager.siguienteNivel()`. Una función estática no puede usar `self` ni las variables
normales del nodo; por eso muchos managers guardan su propio nodo en `static var instance`.

> **En un proyecto nuevo** se suele preferir un autoload con variables normales (`GameState.current_level`) en vez de
> variables estáticas repartidas por clases. Las dos funcionan; el autoload se ve en el árbol y en el depurador.

## El ciclo de vida de un nodo

Godot llama a ciertas funciones de tu script en momentos concretos. Son las **funciones virtuales**, y empiezan por
guion bajo:

| Función | Cuándo se llama | Equivalente en Unity |
|---|---|---|
| `_init()` | Al crear el objeto, antes de entrar en el árbol | constructor |
| `_ready()` | Cuando el nodo **y todos sus hijos** han entrado en el árbol, una vez | `Awake` (y a menudo `Start`) |
| `_process(delta)` | Cada fotograma de dibujo; `delta` son los segundos desde el anterior | `Update` |
| `_physics_process(delta)` | Cada paso de física (aquí, 50 veces por segundo) | `FixedUpdate` |
| `_input(evento)` | Con cada evento de teclado, ratón o mando | — |
| `_exit_tree()` | Al salir del árbol (al borrarlo o cambiar de escena) | `OnDestroy` (aprox.) |
| `_notification(what)` | Notificaciones del motor, como activarse o desactivarse | `OnEnable` / `OnDisable` |

Un detalle que confunde al principio: `_ready` va **de los hijos al padre**. Cuando se ejecuta el `_ready` de
`Player`, su `AnimationPlayer` ya está listo, así que se puede pedir sin problemas:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
func _ready() -> void:
	animator = get_node("AnimationPlayer")
	propioCollider = get_node("AnimatableBody2D")
```

Godot **no tiene `Start`**. Unity llama a `Start` justo antes del primer `Update`, cuando ya han hecho su `Awake`
todos los objetos de la escena. El port lo imita así: una bandera `_startHecho` y una llamada al principio de
`_process` ([PlayerMovementCR.gd:101](../../scripts/PlayerMovementCR.gd#L101)), o una llamada diferida con
`call_deferred`, que espera al final del fotograma ([LevelManager.gd:188](../../scripts/LevelManager.gd#L188)).

Y para saber cuándo se desactiva un nodo, se escucha su notificación:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED:
		_generacion += 1
		if scythe != null and is_instance_valid(scythe):
			_setActive(scythe, false)
	elif what == NOTIFICATION_ENABLED:
		_reiniciaAnimator()
```

## Señales: avisar sin conocer al otro

Una **señal** es un aviso que emite un nodo ("me han pulsado", "ha entrado algo", "ha terminado el tiempo").
Cualquier otro código puede **conectarse** y recibir una llamada cuando ocurra. Así el que avisa no necesita saber
quién escucha.

La puerta se conecta a las señales de su `Area2D` para contar lo que tiene delante:

<!-- fuente: scripts/DoorBehaviour.gd -->
```gdscript
func _ready() -> void:
	animator = get_node("AnimationPlayer")
	var trigger: Area2D = get_node("Area2D")
	trigger.body_entered.connect(_entra)
	trigger.body_exited.connect(_sale)
	trigger.area_entered.connect(_entra)
	trigger.area_exited.connect(_sale)
```

`body_entered` es una señal de `Area2D`: se emite cuando un cuerpo físico entra en su forma, y pasa ese cuerpo como
argumento a `_entra`. También puedes declarar señales propias con `signal nombre` y emitirlas con
`nombre.emit()`. El personaje y los NPC lo hacen para sus corrutinas (capítulo [4](04-tiempo-y-bucle.md)):

<!-- fuente: scripts/NPCBehaviour.gd -->
```gdscript
signal _fotograma
```

## Grupos: etiquetas para encontrar nodos

Un **grupo** es una etiqueta de texto que puede llevar cualquier nodo, y un nodo puede estar en varios. Sirven para
buscar ("dame todas las puertas") sin guardar referencias a mano. En el `.tscn` se ven como
`groups=["Door"]`. Son el equivalente a los *tags* de Unity, y el port los usa justo para eso:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
func findAndLoadReferencedGameObjects() -> void:
	platformTilemap = buscaPorTag("PlatformsTileMap") as TileMapLayer
	laddersTilemap = buscaPorTag("LaddersTileMap") as TileMapLayer
	terrainTilemap = buscaPorTag("TerrainTileMap") as TileMapLayer
	backgroundTilemap = buscaPorTag("BackgroundTileMap") as TileMapLayer
```

`buscaPorTag` recorre `get_tree().get_nodes_in_group(tag)` y devuelve el primero activo
([LevelManager.gd:240](../../scripts/LevelManager.gd#L240)).

> **Buscar por grupo o por ruta.** Hay tres formas de que un script encuentre otro nodo: una ruta (`get_node`), un
> grupo, o una propiedad `@export var x: Node` asignada en el inspector. Las rutas se rompen si reorganizas la escena;
> los grupos son flexibles pero el error aparece al ejecutar; el `@export` es explícito y el editor lo comprueba. El
> proyecto usa las tres: `@export` para lo que está en la misma escena (la cámara del `LevelManager`) y grupos para
> lo que se crea en tiempo de ejecución o vive en otra escena.

## Recursos

Un **recurso** (`Resource`) es un dato que se guarda y se comparte: una textura, un sonido, una forma de colisión,
una animación, un `TileSet`, una escena empaquetada (`PackedScene`). Se cargan con `load("res://...")` o
`preload(...)` y Godot los mantiene en caché: si diez rocas usan la misma textura, solo hay una en memoria.

Cuidado con eso: si cambias un recurso compartido, cambia en todos los que lo usan. Por eso
[TextMeshUnity.gd](../../scripts/TextMeshUnity.gd) duplica el `LabelSettings` de un texto antes de cambiarle el
color.

Los scripts con `extends RefCounted` (en vez de un nodo) son objetos ligeros que se liberan solos cuando nadie los
usa. El proyecto los usa para datos y utilidades: [LevelDTO.gd](../../scripts/DTOs/LevelDTO.gd),
[DeteccionRejilla.gd](../../scripts/DeteccionRejilla.gd), [SceneManager.gd](../../scripts/SceneManager.gd).

## Unity → Godot en una tabla

| Unity | Godot | En el proyecto |
|---|---|---|
| GameObject + componentes | Nodo (un tipo) + nodos hijos | Cada componente extra es un nodo hijo con su script |
| Prefab | Escena (`.tscn`) instanciable | [scenes/prefabs/](../../scenes/prefabs/) |
| `MonoBehaviour` | Script que `extends` un nodo | Todo [scripts/](../../scripts/) |
| `Awake` / `Start` | `_ready` / emulado | Ver arriba |
| `Update` / `FixedUpdate` | `_process` / `_physics_process` | — |
| `[SerializeField]`, campo público | `@export var` | — |
| Tag | Grupo | `buscaPorTag` |
| `SetActive(false)` | `visible = false` + `process_mode` desactivado | `_setActive` |
| `Destroy(go)` | `queue_free()` | — |
| `DontDestroyOnLoad` | Autoload, o mover el nodo a `root` | Capítulo [3](03-arquitectura.md) |
| Corrutina (`yield`) | Función con `await` | Capítulo [4](04-tiempo-y-bucle.md) |
| `Invoke` | `Timer` o `get_tree().create_timer()` | [Invocacion.gd](../../scripts/Invocacion.gd) |
| `Rigidbody2D` | `RigidBody2D` / `CharacterBody2D` / propio | Capítulo [8](08-elementos-y-enemigos.md) |
| Trigger (`OnTriggerEnter2D`) | `Area2D` + señales | Puertas |
| `Physics2D.Raycast` | `PhysicsDirectSpaceState2D.intersect_ray` | Capítulo [7](07-el-personaje.md) |
| Tilemap + RuleTile | `TileMapLayer` (+ terrenos o código propio) | [RuleTile.gd](../../scripts/RuleTile.gd) |
| `Animator` | `AnimationPlayer` (+ `AnimationTree`) | Máquina de estados propia |
| `AudioSource` | `AudioStreamPlayer` | [AudioSource.gd](../../scripts/AudioSource.gd) |
| `SceneManager.LoadScene` | `change_scene_to_file` | [SceneManager.gd](../../scripts/SceneManager.gd) |
| `PlayerPrefs` | `ConfigFile` | [PlayerPrefs.gd](../../scripts/PlayerPrefs.gd) |

## Pruébalo tú

1. Abre `scenes/prefabs/Player.tscn` en el editor. Selecciona el nodo raíz y busca en el inspector `Scythe Prefab`:
   es el `@export` del script. Luego abre el mismo fichero con un editor de texto y compara.
2. En [TerrainBehaviour.gd](../../scripts/TerrainBehaviour.gd), añade `print("Terreno roto en ", global_position)` al
   principio de `Dissolve`. Juega el nivel 4 (tiene terreno) y mira la consola de salida.
3. Ejecuta el juego, ve a una partida y abre en el editor la pestaña *Remoto* del panel *Escena*: verás el árbol en
   vivo, con los autoloads arriba y los elementos del nivel colgando de `Main`.

## Resumen

- Todo es un nodo; una escena es un árbol de nodos guardado; instanciar una escena crea una copia de ese árbol.
- Un script hereda del tipo de su nodo; `class_name` lo hace visible en todo el proyecto; `@export` lo conecta con el
  inspector.
- `_ready` una vez, `_process` cada fotograma, `_physics_process` cada paso de física.
- Señales para avisar, grupos para encontrar, recursos para compartir datos.

Siguiente: [3. Arquitectura](03-arquitectura.md).
