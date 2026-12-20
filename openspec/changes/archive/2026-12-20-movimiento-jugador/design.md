# Design

## Context

- **Prefabs ya hechos.** `main-escena-y-niveles` dejó `Player.tscn` y `Door.tscn` con su física, sin scripts:
  - `Player.tscn`: `Sprite2D` raíz con `AnimatableBody2D` en la capa 14 (bit 13, `playerLayer` 8192), `AnimationPlayer` con `Player_lib` y `ColorController`.
  - `Door.tscn`: `Area2D` trigger en la capa 1 y grupo `Door`.
- **Capas del resto de elementos:**

  | Elemento | Nodo físico | Capa (bit) | Máscara del original |
  |---|---|---|---|
  | Rocas | `Area2D` (trigger en Unity) | 11 | `rocksLayer` 2048 |
  | Demonios, santos y gárgolas | `AnimatableBody2D` | 10 | `demonsLayer` 1024 |
  | Terreno | `StaticBody2D` | 12 | `terrainLayer` 4096 |

  Las máscaras son las de `Player.prefab`.
- **Main.** Ya coloca a `Player` y `CoPlayer` y le da al CoPlayer el collider de 1,8 de ancho. Las referencias `target`, `laddersTilemap`, `platformTilemap` y `playerControlID` vienen de los overrides del volcado y aún no se usan.
- **`LevelManager.colocaPersonaje`** ya llama a `ReiniciaMovimiento` si existe.
- **Ritmo y física del original:**
  - física a 50 Hz (`Fixed Timestep` 0,02), igual que el port (`physics_ticks_per_second=50`); `GameInputManager` limpia las teclas tras cada paso de física;
  - en Physics2D, `queriesHitTriggers` y `queriesStartInColliders` activos y `autoSyncTransforms` apagado;
  - el personaje no usa `Rigidbody2D`: mueve su transform en `Update` y pregunta a la física con rayos de 0,2 unidades.

## Goals / Non-Goals

**Goals:**
- Port fiel de `PlayerMovementCR`, con su orden por fotograma: teclas de nivel, cambio de personaje, `PhysicsCheck`, `ProcessMovement`, `ProcessAnimation`. Mismos incrementos (10 unidades/s), redondeos y esperas.
- Que `elementos-de-nivel` solo tenga que añadir scripts a rocas, terreno y NPC con las funciones que el personaje ya llama, sin tocar `PlayerMovementCR.gd`.

**Non-Goals:**
- Comportamiento de rocas, terreno y NPC, GodGoku, arcade, botón táctil de cambio de personaje (`ButtonCHANGEPLAYER`, que no se porta).
- Los rayos de depuración (`drawDebugRaycasts`, solo dibujan en la vista Scene del editor de Unity).

## Decisions

### D1. Unidades de Unity dentro del script

`PlayerMovementCR.gd` trabaja en unidades de Unity (Y hacia arriba) con dos auxiliares: `_pos()` lee `global_position` y lo convierte, y `_ponPos(v)` convierte y escribe. Así se pueden copiar tal cual del C# los incrementos (`0.2 * delta * 50`), los objetivos (`round(y - stepSize)`) y los desplazamientos de los rayos (`+1`, `+3`, `±1.1`, `playerHeight - 0.1`).

Alternativa descartada: pasar todo a píxeles. Habría que reescribir cada constante, y es fácil equivocarse con el signo de Y.

`Mathf.Round` redondea al par en los empates (.5); `round()` de Godot redondea lejos del cero. El personaje siempre llega a coordenadas enteras, así que no hay empates. Aun así se usa un auxiliar `_redondeaPar` (como el `Mathf.RoundToInt` que anota el inventario), para que un caso raro no se separe del original.

### D2. Detección con rayos de física, como el original

`PhysicsCheck` hace las mismas consultas que el original:
- **Rayos** con `PhysicsDirectSpaceState2D.intersect_ray`, con `collide_with_areas = true` (las rocas son triggers, `queriesHitTriggers`), `hit_from_inside = true` (`queriesStartInColliders`) y la máscara de capas correspondiente.
- **`RaycastTodos`** (todos los impactos de un rayo) se imita repitiendo el rayo y excluyendo cada collider ya encontrado, hasta 8. `ImpactoMasCercano` descarta el collider propio y elige el más cercano por capa.
- **Plataformas y escaleras:** `TileMapLayer.get_cell_source_id(local_to_map(...)) != -1`, que equivale a `HasTile(WorldToCell(...))`.

Las consultas se hacen en `_process`, como en el `Update` del original. La física de Godot va en el hilo principal (por defecto) y permite consultar el estado del espacio fuera de `_physics_process`. Como en Unity con `autoSyncTransforms` apagado, un cuerpo movido por transform en este fotograma se ve en la física tras el siguiente paso. Se mantiene igual porque el original depende de ello: el comentario de `propioCollider` describe ese desfase.

Alternativa descartada: sustituir los rayos por consultas lógicas a la rejilla (qué instancia ocupa cada celda). Sería más simple, pero rocas, demonios y la guadaña se mueven entre celdas en `elementos-de-nivel`. Con rayos el personaje ve lo mismo que en Unity en cada fotograma intermedio.

### D3. Interfaz hacia los elementos por nombre de función

El personaje llama, si existen:
- `MoveToRight(1)` / `MoveToLeft(1)` en el nodo raíz de la roca;
- `Dissolve()` en el terreno;
- `GoToHeavenOrHell(direction)` en el NPC;
- `isBlocked` y `openDoor()` en la puerta.

"NPC sin golpear" se lee como en el original: el nodo raíz tiene la propiedad `hit` y vale false (`CacheNpc.EstaVivo`). Un NPC sin ese script no cuenta como vivo. Desde un collider se llega al elemento subiendo al padre del cuerpo, que es la raíz del prefab (el `GameObject` de Unity).

Las pruebas usan dobles: scripts de prueba con esas funciones, puestos en instancias reales de `Rock.tscn`, `Terrain.tscn` y `Daemon.tscn`, que apuntan las llamadas recibidas.

### D4. Máquina de estados del `Animator` en código

`Player.controller` tiene 11 estados, transiciones sin tiempo de salida y de duración 0, y `Attack` desde cualquier estado (`AnyState`, con `CanTransitionToSelf`). Se porta así:
- Los parámetros son variables (`SetBool` es asignar; `SetTrigger` pone una bandera que se consume al disparar su transición).
- Una función `_evaluaAnimator()` evalúa, una vez por fotograma tras `ProcessAnimation`, primero `AnyState` y después las transiciones del estado actual, en el orden del controller. Hace como mucho una transición por fotograma, como Unity.
- Al cambiar de estado se llama a `AnimationPlayer.play(clip)`. `Attack` se reinicia con `stop()` + `play()` aunque ya esté sonando.
- Los eventos de animación (`PlayDeathFootStepClip`, `PlayDeathClimbing`, `PlayDeathGrounding`, `setTriggerAttackEnd`) ya son pistas de método sobre la raíz, donde vive el script.

Alternativa descartada: `AnimationTree` con `AnimationNodeStateMachine`. Sus condiciones se expresan como `advance_expression` y no consumen disparadores como Unity. `AnyState` no existe y habría que repetir la transición en cada estado. Además, depurarla en pruebas headless es más opaco. Si en el juego hay más controllers parecidos, la evaluación se puede sacar a un auxiliar genérico (la skill lo recogerá).

### D5. Corrutinas y tiempo

- `throwScythe`, `unlockReload` y `unlockMovementCR` pasan a funciones con `await` sobre la señal propia `_fotograma`, que el personaje emite al empezar su `_process`: `yield return null` es un `await _fotograma` y `WaitForSeconds` es `_espera(t)`, que cuenta con `GameManager.time`. Al depender del `_process` del personaje, se paran mientras está desactivado y no se reanudan si se libera. Un contador de generación, que sube al desactivarse, las corta al reactivarse.
- `Time.time` es `GameManager.time`, y el delta de fotograma es `get_process_delta_time()`.
- `OnDisable`, que oculta la guadaña, pasa a la notificación de pausa o desactivación (`NOTIFICATION_DISABLED`), porque `LevelManager` desactiva al CoPlayer con `PROCESS_MODE_DISABLED`.

### D6. Puertas

- `DoorBehaviour.gd` va en la raíz de `Door.tscn`. Su `Area2D` cuenta lo que entra y sale (`body_entered`/`area_entered` y sus salidas), como `OnTriggerEnter2D`/`OnTriggerExit2D`. Detecta cuerpos y áreas de todas las capas, como un trigger de Unity, que reacciona con todo lo que tiene `Rigidbody2D` o es trigger.
- El personaje sabe que está delante de una puerta preguntando, en cada fotograma, por las áreas del grupo `Door` que solapan su cuerpo (`OnTriggerStay2D`/`OnTriggerExit2D`).
- `openDoor` dispara el clip de apertura de `Door_lib` según el controller de la puerta.

### D7. Escena y prefabs

- `construir_prefabs_main.gd` añade:
  - `scythe.tscn`: sprite, orden de dibujo y luz del original;
  - el script de `Player.tscn`, con las máscaras de capa como exports y `scythePrefab`;
  - el script de `Door.tscn`.
- `construir_main.gd` pasa a las dos instancias los overrides del volcado: `playerControlID`, `target`, `laddersTilemap` y `platformTilemap`.
- `LevelManager.colocaPersonaje` llama a `ReiniciaMovimiento` directamente.

## Risks / Trade-offs

- [Las consultas de física de Godot no son las de Box2D: `intersect_ray` con `hit_from_inside` informa del punto de entrada de otra manera, y la detección de solapes en `Area2D` llega con un paso de física de retraso] → Las pruebas comparan, con niveles reales del CSV, qué detecta el personaje celda a celda frente a lo esperado del original. Una diferencia se corrige en la consulta, no en las reglas de movimiento.
- [Sin `elementos-de-nivel`, el juego se ve raro: las rocas no se mueven, el terreno no desaparece y los NPC no frenan] → Es el comportamiento del original con esos scripts ausentes. Se anota en `.port/notas.md` como estado intermedio y las pruebas usan dobles.
- [Fotogramas largos: con `delta` grande, `incrementoEnX` supera el resto del paso y el original lo coloca directamente en la celda] → Se reproduce la misma comparación (`x < final - incremento`), así que el comportamiento coincide. Las pruebas usan `--fixed-fps 50` para que el delta sea exacto.
- [La máquina de estados en código puede separarse del controller si alguien cambia el `.controller`] → La tabla de transiciones se escribe en el mismo orden que `.port/animaciones.md`, y una prueba recorre los estados con combinaciones de parámetros.
