# 4. El tiempo y el bucle de juego

> **Lo que aprenderás:**
> - Qué pasa en cada fotograma: proceso, física, dibujo.
> - Qué es `delta` y cómo se hace un movimiento independiente de los FPS.
> - En qué orden se ejecutan los nodos y cómo cambiarlo con `process_priority`.
> - Un reloj de juego propio (`GameManager.time`).
> - Corrutinas con `await`: esperar fotogramas, segundos y señales, y cómo cancelarlas.
> - `Timer` y `create_timer` para llamar a algo más tarde.
>
> **Ficheros:** [GameManager.gd](../../scripts/GameManager.gd), [GameInputManager.gd](../../scripts/GameInputManager.gd),
> [PlayerMovementCR.gd](../../scripts/PlayerMovementCR.gd), [NPCBehaviour.gd](../../scripts/NPCBehaviour.gd),
> [Invocacion.gd](../../scripts/Invocacion.gd)

## El bucle de juego

Un videojuego es un bucle que se repite decenas de veces por segundo: **leer la entrada → actualizar el mundo →
dibujar**. Cada vuelta es un **fotograma** (*frame*). Godot lo hace por ti y te avisa en dos ritmos distintos:

- `_process(delta)`: una vez por fotograma dibujado. Si el juego va a 60 FPS, 60 veces por segundo; a 144 FPS, 144.
- `_physics_process(delta)`: a un ritmo **fijo**, el de `physics_ticks_per_second` (50 en este juego). Si un fotograma
  tarda mucho, Godot hace varios pasos de física seguidos (hasta `max_physics_steps_per_frame`, que es 5) para no
  quedarse atrás.

`delta` son los segundos que han pasado desde la llamada anterior: unos 0,0167 a 60 FPS, exactamente 0,02 en la
física.

```mermaid
sequenceDiagram
    participant M as Motor
    participant F as _physics_process (50 Hz)
    participant P as _process (cada fotograma)
    participant D as Dibujo
    M->>F: 0, 1 o varios pasos de 0,02 s
    M->>P: una vez, con el delta real
    M->>D: dibuja el fotograma
```

## Movimiento independiente de los FPS

Si mueves un objeto "1 píxel por fotograma", a 60 FPS va a 60 píxeles por segundo y a 144 FPS, a 144. La solución
universal es multiplicar por `delta`: **velocidad × delta = distancia de este fotograma**.

El original de Unity movía al personaje en `FixedUpdate`, a 0,2 unidades por paso de 0,02 s. El port lo movió a
`_process` y lo convirtió así:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
	# 0.2 unidades por cada 1/50 s (el paso de FixedUpdate): 10 unidades por segundo, sea cual sea el frame rate
	var deltaTime := get_process_delta_time()
	incrementoEnX = 0.2 * deltaTime * 50 # Introducido al pasar de FixedUpdate a Update
	incrementoEnY = 0.2 * deltaTime * 50 # Introducido al pasar de FixedUpdate a Update
```

`0.2 * 50` = 10 unidades por segundo (160 px/s), da igual a cuántos FPS vaya el juego. Las rocas y los demonios usan
la forma directa, con una constante en unidades por segundo:

<!-- fuente: scripts/DemonBehaviour.gd -->
```gdscript
const velocidadCaida: float = 30.0
# ...
	incrementoEnY = velocidadCaida * get_process_delta_time() # independiente del framerate
```

> **Por qué no mover en `_physics_process`.** El juego no usa la física de Godot para mover nada: el personaje, las
> rocas y los enemigos cambian su posición a mano. Moverlos en `_process` da un movimiento suave en pantallas de
> cualquier frecuencia. La física (a 50 Hz) solo se usa para *consultar* (rayos) y para los NPC que salen volando.

### El paso "pegado a la celda"

Con `delta` variable, un paso de 2 unidades no cae justo en la celda: el último fotograma se pasaría un poco. El
patrón que usa todo el juego es avanzar mientras falte más de un incremento y, en el último tramo, **colocar el
objeto exactamente en su destino**:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
			if isMovingToRight:
				# Si está en movimiento, avanzamos hasta completar el paso
				if _pos().x < finalPositionX - incrementoEnX:
					_ponPos(Vector2(_pos().x + incrementoEnX, _pos().y))
# ...
				else:
					# Último tramo: lo colocamos justo en la celda de destino
					_ponPos(Vector2(finalPositionX, _pos().y))
					# Se ha detenido y lo marcamos como parado
					isStill = true
```

Así los errores de redondeo no se acumulan nunca: tras cada paso, todo vuelve a estar en una posición exacta de la
rejilla.

## El orden de ejecución

En cada fotograma Godot llama a `_process` de todos los nodos. ¿En qué orden? Primero por **`process_priority`**
(de menor a mayor) y, a igualdad, en el **orden del árbol** (de arriba abajo). El orden importa: si el jugador lee las
teclas antes de que alguien las actualice, va un fotograma tarde.

| Nodo | Prioridad | Por qué |
|---|---|---|
| [UnityInput.gd](../../scripts/UnityInput.gd) | `-1000` | Actualiza los ejes antes que nadie, como Unity actualiza la entrada antes de `Update` |
| [GameInputManager.gd](../../scripts/GameInputManager.gd) | `-100` | El `[DefaultExecutionOrder(-100)]` del original: lee las teclas antes que los personajes |
| Todos los demás | `0` | Orden del árbol |

<!-- fuente: scripts/GameInputManager.gd -->
```gdscript
func _init() -> void:
	process_priority = -100
```

Dentro de `Main`, `CoPlayer` está antes que `Player` en el árbol y por eso se procesa antes. Esto provocó un error
curioso que el port corrigió: con el co-jugador al control, pulsar X cargaba el siguiente nivel, la carga devolvía el
control a `Player` y `Player` veía la misma tecla en el mismo fotograma, saltando dos niveles. La solución es apuntar
el fotograma en que se atendió la tecla ([PlayerMovementCR.gd:215](../../scripts/PlayerMovementCR.gd#L215)).

### Teclas que duran hasta la física

[GameInputManager.gd](../../scripts/GameInputManager.gd) guarda las pulsaciones en banderas (`keyRight`,
`keyReload`...) y **no las borra hasta que ha pasado un paso de física**. Si en un fotograma no hay paso de física
(a 144 FPS pasa a menudo), la tecla sigue marcada en el siguiente:

<!-- fuente: scripts/GameInputManager.gd -->
```gdscript
func _process(_delta: float) -> void:
	#Clear out existing input values
	ClearInput()
# ...
func _physics_process(_delta: float) -> void:
	readyToClear = true


func ClearInput() -> void:
	#If we're not ready to clear input, exit
	if not readyToClear:
		return
```

Es un patrón clásico de Unity para que el código de `FixedUpdate` no pierda pulsaciones. Tiene una consecuencia: una
pulsación puede verse en **más de un** fotograma, y por eso las acciones de un solo disparo (GodGoku, salir) llevan un
tiempo mínimo entre pulsaciones.

## Un reloj de juego: `GameManager.time`

Muchas reglas del juego son "espera X segundos": la pausa antes de caer, el bloqueo al girarse, el tiempo entre
pulsaciones de menú. Godot no tiene un `Time.time` global de juego como Unity, así que el `GameManager` lleva uno:

<!-- fuente: scripts/GameManager.gd -->
```gdscript
static var time: float = 0.0


func _sumaTiempo() -> void:
	time += get_process_delta_time()
```

Se conecta en su `_ready` a la señal `process_frame` del árbol, que se emite **antes** del `_process` de todos los
nodos. Así, durante todo un fotograma, `GameManager.time` vale lo mismo para todos. Con él, un bloqueo se escribe
como en el original:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
	if levelInput.keyEnter and (tiempo() > initialtime + waitingSecondsInPulsations):
		initialtime = tiempo() #si hacemos alguna acción reseteamos el contador de tiempo de accion
```

`Time.get_ticks_msec()` de Godot daría el tiempo real; `GameManager.time` es tiempo de **juego**: se escala con
`Engine.time_scale` y es reproducible en las pruebas, que fijan el delta a 0,02 s (`--fixed-fps 50`).

## Corrutinas con `await`

Una **corrutina** es una función que se puede pausar a mitad y continuar más tarde, sin bloquear el juego. En
GDScript cualquier función se convierte en corrutina en cuanto usa **`await`**: `await algo` suspende la función
hasta que `algo` (una señal) se emite, y mientras tanto el juego sigue.

Las tres esperas más comunes, todas usadas en el proyecto:

```gdscript
# Ejemplo genérico, no del proyecto
await get_tree().process_frame                     # hasta el siguiente fotograma
await get_tree().create_timer(2.0).timeout         # 2 segundos
await otra_corrutina()                             # hasta que termine otra corrutina
```

Un ejemplo real: la transición entre niveles es una secuencia de pasos con esperas, escrita de arriba abajo como si
fuera síncrona:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
func enterLevelCurtains(coroutineName: String) -> void:
	if coroutineName == "nextLevelCR":
		await get_tree().create_timer(2.0, false).timeout
	else:
		await get_tree().create_timer(0.5, false).timeout
# ...
	await CurtainsManager.instance.closeCurtainsCR(CurtainsManager.defaultCurtainsSpeed)

	call(coroutineName) #StartCoroutine(nombre): no se espera

	#abrimos cortinas
	await CurtainsManager.instance.openCurtainsCR(CurtainsManager.defaultCurtainsSpeed)
```

- `create_timer(2.0, false)`: el segundo argumento, `process_always = false`, hace que el temporizador se pare si el
  juego está en pausa.
- `await closeCurtainsCR(...)` espera a que **termine** la corrutina del telón.
- `call(coroutineName)` la lanza **sin** `await`: arranca y la función sigue en el acto. Es el `StartCoroutine` de
  Unity, que no espera.

### Animar con un bucle y `await`

Las corrutinas son la forma más sencilla de hacer una animación por código. La guadaña vuela hacia el otro
personaje así:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
	while _aUnity(scythe.global_position).distance_to(_aUnity(target.global_position)) > 1.0 and GameManager.time < tiempoFinalGuadana:
		var dt := get_process_delta_time()
		# 20 unidades por segundo; usamos el delta porque depende de los fotogramas
		scythe.global_position = _aGodot(_aUnity(scythe.global_position).move_toward(finalPos, 20.0 * dt))
		# 1000 grados por segundo en sentido antihorario (Rotate en z de Unity); en Godot el positivo es horario
		scythe.rotation -= deg_to_rad(1000.0 * dt)
		await _fotograma # yield return null
		if gen != _generacion:
			return
```

Un bucle `while`, un movimiento con `delta` y un `await` por vuelta. Fíjate también en el **tiempo de seguridad**
(`tiempoFinalGuadana`, 2 segundos): si por lo que sea la guadaña no llegara, el bucle termina igual. Es una buena
costumbre en cualquier bucle que espera una condición.

> En Godot también existen los `Tween`, que animan una propiedad de un valor a otro en un tiempo dado
> (`create_tween().tween_property(nodo, "position", destino, 0.5)`). El port usa bucles porque copia la lógica del
> original fotograma a fotograma; en un proyecto nuevo, un `Tween` sería más corto.

### Cancelar una corrutina

Godot no tiene `StopCoroutine`. Si el nodo se borra, sus corrutinas pendientes desaparecen con él, pero si solo se
**desactiva** seguirían corriendo. Unity, en cambio, corta las corrutinas al desactivar un objeto. El personaje y los
NPC lo imitan con dos piezas:

1. **Una señal propia**, `_fotograma`, emitida al empezar su `_process`. Las corrutinas esperan esa señal en vez de
   `process_frame`: si el nodo está desactivado no hay `_process`, no se emite y la corrutina queda en pausa.
2. **Un contador de generación**, `_generacion`, que sube cada vez que el nodo se desactiva
   ([PlayerMovementCR.gd:90](../../scripts/PlayerMovementCR.gd#L90)). Cada corrutina guarda el valor con el que
   empezó y, tras cada `await`, comprueba si ha cambiado. Si cambió, termina.

Con eso se construye una espera de segundos cancelable:

<!-- fuente: scripts/NPCBehaviour.gd -->
```gdscript
func _espera(segundos: float, gen: int) -> bool:
	var fin := GameManager.time + segundos
	while true:
		await _fotograma
		if gen != _generacion:
			return false
		if _cumplido(fin):
			return true
	return false
```

Y se usa así, saliendo si la espera se canceló:

<!-- fuente: scripts/HellNPCBehaviour.gd -->
```gdscript
	if not await _espera(segundosPausaGolpe, gen): # pausa no bloqueante al estar en corrutina
		return
```

`_cumplido` compara con un margen de una millonésima ([NPCBehaviour.gd:205](../../scripts/NPCBehaviour.gd#L205)):
sumar cinco veces 0,02 en coma flotante puede dar 0,0999999 y no 0,1. Es un error clásico al comparar tiempos.

El mismo truco del contador de generación sirve para "la última llamada gana": el rótulo "+ 30" del arcade incrementa
`_generacionRotulo` y el fundido del rótulo anterior se detiene solo ([LevelManager.gd:1235](../../scripts/LevelManager.gd#L1235)).

## Llamar a algo más tarde: `Timer`

`Invoke("Metodo", segundos)` de Unity llama a una función pasado un tiempo. En Godot hay dos formas:

- `get_tree().create_timer(s).timeout` + `await`, que ya hemos visto, o conectado a una función.
- Un nodo `Timer`: se añade como hijo, se configura y emite `timeout`. Tiene una ventaja: **si se borra el nodo
  padre, el `Timer` se va con él** y la llamada no se hace, igual que un `Invoke` pendiente de un objeto destruido.

[Invocacion.gd](../../scripts/Invocacion.gd) lo empaqueta para los menús:

<!-- fuente: scripts/Invocacion.gd -->
```gdscript
static func invoca(nodo: Node, metodo: Callable, segundos: float) -> void:
	var t := Timer.new()
	t.name = "Invoke_" + metodo.get_method()
	t.one_shot = true
	t.wait_time = maxf(segundos, 0.001) # wait_time 0 no está permitido; Invoke(x, 0) espera al fotograma siguiente
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.timeout.connect(func():
		t.queue_free()
		metodo.call())
	nodo.add_child(t)
	t.start()
```

- `Callable` es una referencia a una función (`CargarEscenaTitulo`, sin paréntesis). `metodo.call()` la ejecuta.
- `func(): ...` es una **lambda**, una función sin nombre escrita en el sitio.
- `one_shot = true`: dispara una vez y para.

El temporizador del arcade es un `Timer` propio que se vuelve a arrancar cada segundo (capítulo
[12](12-arcade-y-efectos.md)).

## Pruébalo tú

1. Cambia el `0.2` de `incrementoEnX` en [PlayerMovementCR.gd:549](../../scripts/PlayerMovementCR.gd#L549) por `0.1`:
   el personaje anda a la mitad de velocidad. Vuelve a dejarlo.
2. Al final de `Start` en [FPSLimitter.gd](../../scripts/FPSLimitter.gd) añade temporalmente
   `DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)` y `Engine.max_fps = 15`. El juego se ve a
   saltos, pero el personaje tarda lo mismo en cruzar una celda: el movimiento es independiente de los FPS. (No uses
   `--fixed-fps` para esto: ese argumento fija el `delta` sin sincronizar con el reloj real, y el juego entero va más
   rápido o más lento. Es justo lo que quieren las pruebas, como verás en el capítulo 15.)
3. En `enterLevelCurtains`, cambia el `2.0` por `0.5` y completa un nivel: el rótulo de "nivel completado" apenas se
   ve antes de cerrarse el telón. Es un ajuste de *game feel*: el jugador necesita ese momento de recompensa.

## Resumen

- `_process` va a los FPS del juego; `_physics_process`, a 50 Hz fijos.
- Velocidad × `delta` = movimiento independiente de los FPS; el último tramo se pega a la celda.
- El orden lo decide `process_priority` y luego el árbol.
- `GameManager.time` es el reloj de juego compartido.
- `await` convierte una función en corrutina; `_fotograma` y `_generacion` permiten pausarla y cancelarla.
- `Timer` y `create_timer` llaman a algo más tarde.

Siguiente: [5. Entrada](05-entrada.md).
