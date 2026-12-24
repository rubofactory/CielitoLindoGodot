# 3. Arquitectura

> **Lo que aprenderás:**
> - Qué es un autoload y qué hace cada uno de los siete del juego.
> - Cómo se guarda el estado global (nivel, modo, quién tiene el control) y por qué con variables estáticas.
> - La máquina de estados del juego (`GameState`) y cómo una sola escena, `Main`, sirve de partida, selector y editor.
> - El flujo entre escenas y cómo se cambia de una a otra.
> - El patrón *singleton* y cómo sobrevive un nodo a un cambio de escena.
>
> **Ficheros:** [GameManager.gd](../../scripts/GameManager.gd), [SceneManager.gd](../../scripts/SceneManager.gd),
> [CurtainsManager.gd](../../scripts/CurtainsManager.gd), [MenuItemRoll.gd](../../scripts/MenuItemRoll.gd),
> [project.godot](../../project.godot)

## El problema: datos que viven más que una escena

Cuando pasas del título a la partida, Godot borra la escena `Title` entera y carga `Main`. Todo lo que guardaban
sus nodos desaparece. Pero hay cosas que deben sobrevivir: en qué nivel estás, si juegas en modo arcade, la música
que suena, el idioma. Hay tres herramientas para eso:

1. **Autoloads**: nodos que Godot crea al arrancar, fuera de las escenas, y que nunca se borran.
2. **Variables estáticas**: pertenecen a una clase, no a un nodo, así que no se borran con él.
3. **Nodos movidos a la raíz**: un nodo de una escena que se "saca" de ella antes de que se borre.

El juego usa las tres.

## Los autoloads

Se declaran en *Proyecto → Configuración → Globales* (sección `[autoload]` de `project.godot`). El asterisco del
valor (`"*res://..."`) significa "créalo como nodo". Godot los añade a `root` **en este orden y antes de la primera
escena**:

| Autoload | Script o escena | Qué hace |
|---|---|---|
| `GameManagerSingleton` | [GameManager.gd](../../scripts/GameManager.gd) | Estado global del juego, reloj de juego, nivel máximo |
| `PersistenceManagerSingleton` | [PersistenceManager.gd](../../scripts/PersistenceManager.gd) | Guarda y carga el progreso (capítulo [11](11-persistencia.md)) |
| `AudioManagerSingleton` | [AudioManager.tscn](../../scenes/autoload/AudioManager.tscn) | Toda la música y los efectos (capítulo [9](09-audio.md)) |
| `UnityInput` | [UnityInput.gd](../../scripts/UnityInput.gd) | Ejes suavizados de teclado y mando (capítulo [5](05-entrada.md)) |
| `FPSLimitter` | [FPSLimitter.gd](../../scripts/FPSLimitter.gd) | V-Sync o límite de 60 FPS según la pantalla |
| `CursorVisibility` | [CursorVisibility.gd](../../scripts/CursorVisibility.gd) | Oculta el ratón salvo en el editor de niveles |
| `VentanaDesarrollo` | [VentanaDesarrollo.gd](../../scripts/VentanaDesarrollo.gd) | Ventana en vez de pantalla completa al jugar desde el editor |

Un autoload puede ser un script o una **escena**: el `AudioManager` es una escena porque así se le pueden asignar
los clips de audio en el inspector (sus `@export var ...Clip: AudioStream`).

El nombre del autoload es también una variable global: desde cualquier script, `UnityInput.GetAxis("Vertical")`
llama a la función del nodo `UnityInput`. Los demás autoloads se usan a través de su `class_name`
(`GameManager.currentLevel`, `AudioManager.PlayMenuClip()`), por eso su nombre de autoload lleva el sufijo
`Singleton`: si se llamaran igual que la clase, chocarían.

### El patrón singleton

Un **singleton** es una clase de la que solo debe existir una instancia, accesible desde cualquier sitio. Todos los
managers del juego siguen el mismo patrón, heredado de Unity:

<!-- fuente: scripts/GameManager.gd -->
```gdscript
static var current: GameManager
# ...
func _ready() -> void:
	if current != null and current != self:
		queue_free()
		return
	current = self
```

Si ya hay una instancia, la nueva se destruye; si no, se guarda en una variable estática. Con un autoload la
comprobación sobra (Godot solo crea uno), pero es una red de seguridad útil y es la misma forma que usan los
singletons **de escena**, que sí pueden duplicarse: `LevelManager.instance` y `GameInputManager.instance` viven en
`Main` y se crean y destruyen con ella. Para que no quede una referencia a un nodo ya borrado, la limpian al salir:

<!-- fuente: scripts/GameInputManager.gd -->
```gdscript
func _exit_tree() -> void:
	if instance == self:
		instance = null
```

## `GameManager`: el estado global

[GameManager.gd](../../scripts/GameManager.gd) es casi solo una lista de variables estáticas. Las más importantes:

<!-- fuente: scripts/GameManager.gd -->
```gdscript
enum GameState {
	InTitle, InGame, InLevelSelector, InOptions, InCredits, InIntro, InLevelEditor, InLanguageSelection
}
```

<!-- fuente: scripts/GameManager.gd -->
```gdscript
## Nivel actual que se está jugando
static var currentLevel: int = 1
# ...
static var playerControlID: GameInputManager.PlayerControlID = GameInputManager.PlayerControlID.MainPlayer

static var currentGameState: GameState = GameState.InTitle

static var currentMenuItem: MenuItem = MenuItem.StartAtLevel
# ...
static var debugMode: bool = false

## Modo arcade: lo fija MenuItemRoll al entrar en Main desde el título
static var arcadeMode: bool = false
```

- `currentGameState`: en qué pantalla estamos. Muchos scripts hacen `if GameManager.currentGameState == ...` para
  saber si deben actuar.
- `currentMenuItem`: qué opción de menú está seleccionada. Al volver al título se pone a la opción desde la que se
  salió, para que el cursor aparezca en el mismo sitio.
- `playerControlID`: quién tiene el control, el jugador, el co-jugador o nadie. Quitar el control a todos es la forma
  de "congelar" la partida durante una transición.
- `nivelMax`: el número de niveles. Lo calcula `calculateNivelMax` al arrancar, leyendo el número más alto de la
  primera columna del CSV de niveles; en la versión Lite es 50 ([GameManager.gd:130](../../scripts/GameManager.gd#L130)).

Un `enum` es una lista de nombres que en realidad son enteros (`InTitle` = 0, `InGame` = 1...). El comentario del
enum `MenuItem` avisa de algo importante: **las escenas guardan esos enteros**, así que los valores nuevos se añaden
al final para no cambiar los que ya existen.

El `GameManager` también hace dos trabajos cada fotograma:

<!-- fuente: scripts/GameManager.gd -->
```gdscript
func _process(_delta: float) -> void:
	if currentGameState != GameState.InGame:
		setPlayerControlIDToNoControl()
```

Fuera de la partida nadie tiene el control. Y suma el **reloj de juego** `GameManager.time`, que veremos en el
capítulo [4](04-tiempo-y-bucle.md).

## Las escenas y el flujo entre ellas

```mermaid
flowchart LR
    Logo --> Title
    Title -->|Empezar, nivel 1| Intro10 --> Intro20 --> Intro30 --> Main
    Title -->|Continuar / Seleccionar / Arcade / Editor| Main
    Title --> Options
    Options --> Language
    Options --> DeleteProgress
    Title -->|Info| InfoScrolled
    Main -->|Q o Escape| Title
    Main -->|200 niveles resueltos| Ending10
    Main -->|Lite: 50 niveles| Ending10Free
    Main -->|Arcade: tiempo agotado| GameOver
    Main -->|Arcade: último nivel| EndingArcadeMode
    Ending10 --> Title
    Ending10Free --> Title
    GameOver --> Title
    EndingArcadeMode --> Title
    Options --> Title
    Language --> Title
    InfoScrolled --> Title
```

Todas están en [scenes/](../../scenes/). La escena inicial (`run/main_scene`) es `Logo`.

### Una escena, tres pantallas

`Main` no es solo la partida. Es **la partida, el selector de niveles y el editor de niveles a la vez**: los tres
están dibujados en zonas distintas del mismo mundo 2D, y la cámara se coloca sobre la que toca según
`currentGameState`:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
	if GameManager.currentGameState == GameManager.GameState.InGame:
		#Posicionamos la cámara sobre el nivel a jugar
		_colocaCamara(15, 12)
		if GameManager.arcadeMode:
			muestraUIArcade(true)
	elif GameManager.currentGameState == GameManager.GameState.InLevelSelector:
		#Posicionamos la cámara en el selector de niveles
		_colocaCamara(15, _aUnity(getPosicionCursor(nivel)).y)
	elif GameManager.currentGameState == GameManager.GameState.InLevelEditor:
		#Posicionamos la cámara en el editor de niveles
		_colocaCamara(16, 42)
```

Así, pasar del selector a la partida no carga nada: se cierra el telón, se dibuja el nivel, se cambia el estado y
se mueve la cámara. Es rápido y conserva el estado de la escena.

> **Diseño.** Juntar varias pantallas en una escena es un truco clásico cuando comparten muchos recursos (aquí, los
> tilemaps y el telón). La alternativa limpia es una escena por pantalla y un autoload que guarde lo común. La
> primera carga menos; la segunda es más fácil de entender y de probar por separado.

### Cambiar de escena

Godot cambia de escena con `get_tree().change_scene_to_file("res://scenes/Title.tscn")`. El juego lo envuelve en
[SceneManager.gd](../../scripts/SceneManager.gd), con el nombre y la firma de Unity:

<!-- fuente: scripts/SceneManager.gd -->
```gdscript
static func LoadScene(sceneName: String) -> void:
	ultimaEscenaPedida = sceneName
	escenasPedidas.append(sceneName)
	if soloRegistrar:
		return
	var arbol := Engine.get_main_loop() as SceneTree
	arbol.change_scene_to_file.call_deferred(RutaDeEscena(sceneName))
```

Tres detalles valen oro:

- `Engine.get_main_loop()` devuelve el SceneTree desde una función estática, que no tiene `get_tree()`.
- `call_deferred` retrasa el cambio al final del fotograma. `change_scene_to_file` saca la escena actual del árbol
  en el acto; si lo llamaras directamente, el código que va detrás de `LoadScene` se encontraría con nodos fuera del
  árbol. Unity también cambia de escena al final del fotograma, así que el port se comporta igual.
- `escenasPedidas` y `soloRegistrar` existen para las **pruebas**: permiten comprobar qué escena pidió un script sin
  cargarla de verdad (capítulo [15](15-pruebas.md)).

## Nodos que sobreviven al cambio de escena

Unity tiene `DontDestroyOnLoad(objeto)`: el objeto no se borra al cambiar de escena. En Godot la escena actual es
un hijo de `root`; si un nodo se mueve a `root`, ya no forma parte de la escena y sobrevive. Lo hacen el telón
([CurtainsManager.gd](../../scripts/CurtainsManager.gd)) y la navegación de los menús
([MenuItemRoll.gd](../../scripts/MenuItemRoll.gd)):

<!-- fuente: scripts/CurtainsManager.gd -->
```gdscript
func _ready() -> void:
	if instance != null and is_instance_valid(instance) and instance != self:
		# Si ya existe otro, destruimos este y salimos: solo puede haber un CurtainsManager
		queue_free()
		return
	# Establecemos la referencia estática a este objeto
	instance = self
	# Mantenemos el objeto vivo entre diferentes cargas de escena
	_dontDestroyOnLoad.call_deferred()
# ...
func _dontDestroyOnLoad() -> void:
	var raiz := get_tree().root
	if get_parent() != raiz:
		var posicion := global_position
		reparent(raiz)
		global_position = posicion
```

- `reparent` cambia el padre de un nodo sin borrarlo.
- Se llama diferido porque durante `_ready` el padre está todavía montando sus hijos y no se le pueden quitar.
- Cada escena de menú trae su propio `CurtainsManager`; el primero que llega se queda y los siguientes se destruyen
  solos gracias al patrón singleton.

¿Por qué no hacerlos autoloads? Porque necesitan datos de la escena: el `CurtainsManager` lleva asignadas en el
inspector las escenas de las cortinas, y el `MenuItemRoll` no debe existir antes del primer título (en Unity tampoco
existía). Es fidelidad; en un proyecto nuevo un autoload sería lo directo.

## Cómo se hablan los scripts

Verás estas cinco formas de comunicación, de más a menos acoplada:

| Forma | Ejemplo | Cuándo conviene |
|---|---|---|
| Llamada estática | `LevelManager.siguienteNivel()` | Managers únicos y conocidos |
| Referencia por `@export` | `target.call("GetControl")` en el jugador | Objetos de la misma escena |
| Búsqueda por grupo | `get_nodes_in_group("Door")` | Objetos que se crean en tiempo de ejecución |
| Llamada por nombre | `if roca.has_method("MoveToRight"): roca.call("MoveToRight", 1)` | No conocer el tipo exacto del otro |
| Señal | `trigger.body_entered.connect(_entra)` | Avisar sin saber quién escucha |

La llamada por nombre merece un comentario: el personaje golpea "lo que tenga delante" sin saber si es una roca, un
terreno o un demonio, y le pide a cada uno su función (`MoveToRight`, `Dissolve`, `GoToHeavenOrHell`). Es *duck
typing*: si tiene la función, se la llama. Lo verás en el capítulo [7](07-el-personaje.md).

## Pruébalo tú

1. Con el juego en marcha, abre la pestaña *Remoto* del panel *Escena* y pasa del título a la partida. Observa que
   `CurtainsManager` y `MenuItemRoll` cuelgan de `root`, no de `Main`.
2. Pon `print(GameManager.currentGameState)` en el `_process` de [UIManager.gd](../../scripts/UIManager.gd) y ve del
   selector a la partida: verás cambiar el número (2 → 1).
3. Lee el `_process` de [MenuItemRoll.gd](../../scripts/MenuItemRoll.gd) y dibuja en papel la máquina de estados del
   título: cada opción, a cuál va con arriba y abajo, y qué carga con Enter.

## Resumen

- Siete autoloads viven siempre; el resto vive con su escena.
- El estado global está en variables estáticas de `GameManager`; `currentGameState` decide qué hace cada script.
- `Main` contiene partida, selector y editor; la cámara elige cuál se ve.
- `SceneManager.LoadScene` cambia de escena de forma diferida.
- Un nodo movido a `root` sobrevive al cambio de escena.

Siguiente: [4. El tiempo y el bucle de juego](04-tiempo-y-bucle.md).
