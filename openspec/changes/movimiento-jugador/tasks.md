# Tasks

Notas:
- `<U>` = `D:\Dev\Unity\Unity Projects\CielitoLindo27PC` (solo lectura), `<G>` = este proyecto, `<GD>` = `D:\Dev\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe`.
- Las pruebas headless se ejecutan con `<GD> --headless --path <G> --fixed-fps 50 --script res://tests/<prueba>.gd` y deben salir con código 0, sin errores ni avisos de recursos sin liberar.
- Las que abren Main usan `AyudaPruebas.carpetaDeDatos` y los dobles de D3.

## 1. Prefabs y escena (D3, D7)

- [x] 1.1 Construir `scenes/prefabs/scythe.tscn` desde `<U>/Assets/Prefabs/scythe.prefab` con `construir_prefabs_main.gd` (sprite, pivote, orden de dibujo y máscara de luz); añadirlo a `tests/test_prefabs_main.gd` comparando con su volcado; verificar que pasa y que `validate_resources.gd` no da errores
- [x] 1.2 Crear `scripts/PlayerMovementCR.gd` con los campos y exports del original:
  - las máscaras `rocksLayer` 2048, `terrainLayer` 4096, `demonsLayer` 1024 y `playerLayer` 8192;
  - `playerControlID`, `scythePrefab`, `target`, `laddersTilemap` y `platformTilemap`;
  - `Start`, `ReiniciaMovimiento` y `GetControl`.

  Ponerlo en la raíz de `Player.tscn` desde el generador y pasar desde `construir_main.gd` los overrides de `Player` y `CoPlayer`. Hacer que `LevelManager.colocaPersonaje` llame a `ReiniciaMovimiento` directamente. Ampliar `tests/test_main_escena.gd` para comprobar las referencias de cada instancia (el `target` de cada una es la otra). Verificar que pasa junto con `test_dibujo_nivel`
- [x] 1.3 Crear `tests/dobles_elementos.gd` con los scripts de prueba de D3:
  - roca con `MoveToRight`/`MoveToLeft`;
  - terreno con `Dissolve`;
  - NPC con `hit` y `GoToHeavenOrHell`.

  Cada uno apunta las llamadas recibidas. Añadir a `AyudaPruebas` una función que coloque a un personaje y elementos (reales o dobles) en celdas dadas de un nivel vacío. Verificar con una prueba mínima que los dobles reciben una llamada hecha a mano

## 2. Detección del entorno (D1, D2)

- [x] 2.1 Portar `PhysicsCheck`, `Raycast`, `RaycastTodos` e `ImpactoMasCercano` con `intersect_ray` (áreas incluidas, `hit_from_inside`, excluyendo el collider propio) y `CacheNpc`. Las consultas de casillas van sobre los tilemaps de plataformas y escaleras. Crear `tests/test_deteccion_jugador.gd`, que coloca al personaje junto a cada tipo de elemento en las cuatro direcciones y comprueba los flags `*Near*`, `isOnLadder`, `isOverLadder` y los objetos `*ToHit`:
  - un NPC con `hit` verdadero solo cuenta debajo;
  - el otro personaje cuenta en las cuatro direcciones;
  - el collider propio no cuenta;
  - la roca a la altura de la cabeza bloquea pero no se golpea.

  Verificar que pasa
- [x] 2.2 Añadir a `test_deteccion_jugador.gd` la detección en los niveles 1 y 200 del CSV, en la posición inicial del jugador y tras moverlo a mano a cada celda vecina, comparando con lo que dice el CSV de esas celdas; verificar que pasa

## 3. Movimiento (D1, D5)

- [x] 3.1 Portar `ProcessMovement` (paso, caída, escaleras, giro con `FlipCharacterDirection`, `blockMovement`) y `_process` con el orden del original. Crear `tests/test_movimiento_jugador.gd` con entrada simulada y tiempo de 0,02 s por fotograma:
  - paso de una celda en 0,2 s y alineado;
  - flecha mantenida sin paradas;
  - muro, roca, NPC vivo y el otro personaje bloquean, y el terreno no;
  - sin flechas mientras cae;
  - giro con pausa de 0,2 s solo si se movió en horizontal en el último medio segundo;
  - subir solo en escalera y con la celda de arriba libre, bajar hasta una escalera inferior, no caer sobre una escalera;
  - caída con espera de 0,1 s solo en la primera celda, y que no cae si aparece apoyo durante la espera;
  - apoyo sobre el otro personaje;
  - solo responde el personaje con el control;
  - `ReiniciaMovimiento` a mitad de un paso.

  Verificar que pasa
- [x] 3.2 Añadir a `test_movimiento_jugador.gd` un recorrido del nivel 1 con una secuencia de teclas grabada a mano a partir del original (posiciones esperadas celda a celda); verificar que pasa

## 4. Golpe de guadaña y puertas (D3, D6)

- [x] 4.1 Portar las ramas de golpe de `ProcessMovement` con los dobles de 1.3:
  - la roca recibe `MoveToRight(1)`/`MoveToLeft(1)`, suena `PlayScytheVSRockHit` y el personaje espera 0,25 s sin moverse;
  - el terreno recibe `Dissolve` y el personaje avanza a su celda;
  - el NPC recibe `GoToHeavenOrHell(direction)` y el personaje avanza;
  - no hay golpe si está cayendo.

  Añadir estos casos a `test_movimiento_jugador.gd` y verificar que pasa
- [x] 4.2 Crear `scripts/DoorBehaviour.gd` (contador de lo que hay en el trigger, `isBlocked`, `openDoor` con el clip de apertura) y ponerlo en `Door.tscn` desde el generador. Portar la rama de puertas de `ProcessMovement` y la detección de puerta delante. Crear `tests/test_puertas.gd`:
  - viaje a la otra puerta con sonido y animación de la de origen;
  - aviso con la de destino ocupada por una roca y sin moverse;
  - bloqueo de 0,5 s en los dos casos;
  - arriba en una escalera delante de una puerta sube y no viaja;
  - un nivel con una sola puerta no hace nada.

  Verificar que pasa

## 5. Animación y sonidos (D4)

- [x] 5.1 Portar `ProcessAnimation` y la máquina de estados de `Player.controller` en el orden de `.port/animaciones.md`:
  - `AnyState` → `Attack` reiniciable;
  - disparadores que se consumen;
  - una transición por fotograma.

  Portar también los eventos `PlayDeathFootStepClip`, `PlayDeathClimbing`, `PlayDeathGrounding` y `setTriggerAttackEnd`, y el sonido de aterrizaje una sola vez por caída. Crear `tests/test_animacion_jugador.gd` que recorra cada transición del controller con sus parámetros y compruebe el clip en curso, la vuelta de `Attack` a `Stand` al acabar el clip, las variantes sin guadaña sin control y el giro del sprite. Verificar que pasa

## 6. Cambio de personaje y teclas de partida (D5)

- [x] 6.1 Portar `ProcessPlayerChange` y `throwScythe`:
  - `C` solo con segundo jugador y con el control;
  - nadie tiene el control mientras vuela;
  - 20 u/s y 1000 °/s;
  - límite de 2 s;
  - espera de 0,1 s y `GetControl` del otro;
  - la guadaña se reutiliza y se oculta al desactivarse el personaje;
  - `GameManager.players` 1 o 2 según el nivel.

  Crear `tests/test_cambio_personaje.gd` con un nivel con `CP` del CSV y verificar que pasa, comprobando también que la ayuda de controles en partida pasa a la de dos jugadores
- [x] 6.2 Portar `ProcessLevelChange` sin la parte de GodGoku y arcade, que se deja con una llamada a `LevelManager.GodGoku` solo si existe:
  - `X`/`Z` con sonido de menú en depuración;
  - `R` con `ReiniciaMovimiento`, recarga del nivel del juego o del de usuario según `loadFromEditor`, y bloqueo de 0,5 s;
  - `Q` con sonido, música parada, `ExitToTitle`, elemento de menú y bloqueo de 1,5 s;
  - solo el personaje con el control.

  Añadir a `tests/test_transiciones.gd` o a una prueba nueva los escenarios del delta de `level-gameplay`: reinicio, dos `R` seguidas, nivel de usuario, `Q` en el nivel 8, `X` en el 3, `Z` en el 1 y `X` sin depuración. Verificar que pasa

## 7. Cierre

- [x] 7.1 Ejecutar todas las pruebas, `<GD> --headless --path <G> --quit-after 120` y, con el MCP de Godot, `Main` en partida. Verificar el código de salida 0 y ningún error ni aviso en la salida
- [x] 7.2 Pedir al usuario que juegue con ventana los niveles 1 a 5 y uno con segundo jugador, y que compare el movimiento con la versión Unity. Anotar en `.port/notas.md` las diferencias que señale y cómo se resolvieron. Verificar que el usuario da su visto bueno
- [x] 7.3 Anotar en `.port/notas.md` el estado intermedio hasta `elementos-de-nivel` (rocas, terreno y NPC sin reacción) y las diferencias de física de D2. Marcar en `.port/inventario/port-checklist.md` `PlayerMovementCR.cs`, `DoorBehaviour.cs` y `scythe.prefab` como portados, y `Player.prefab` y `Door.prefab` como completos. Ampliar la skill con la máquina de estados del Animator en código (D4) y los rayos de física (D2). Hacer commit

## Workflow follow-up

- Revisar con el usuario y archivar el cambio (`openspec archive movimiento-jugador`).
- Siguiente cambio previsto: `elementos-de-nivel` (rocas, terreno, demonios, santos, gárgolas, GodGoku y condición de victoria).
