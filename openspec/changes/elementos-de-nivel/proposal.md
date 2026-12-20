# Proposal

## Why

Con `movimiento-jugador` la Muerte ya recorre los niveles y golpea, pero lo golpeado no responde: las rocas no se mueven, el terreno no se rompe, los demonios, santos y gárgolas ni frenan ni mueren, y ningún nivel se puede terminar. Es el último de los tres cambios de la jugabilidad de `Main`. Porta el comportamiento de los elementos y la victoria del nivel, con lo que el modo historia queda jugable de principio a fin.

## What Changes

- **Rocas (`RockMovement`).** Se desplazan una celda al golpearlas si están apoyadas y el destino está libre, y caen celda a celda cuando no tienen nada firme debajo.
- **Terreno (`TerrainBehaviour`).** Se deshace al golpearlo, con su sonido y la explosión de partículas, y deja libre su celda.
- **NPC (`NPCBehaviour`, `HellNPCBehaviour`, `DemonBehaviour`, `SaintBehaviour`, `GargoyleBehaviour`):**
  - Los demonios caen cuando no tienen apoyo. Las gárgolas suben, semitransparentes e intocables mientras esperan o vuelan. Los santos se quedan fijos.
  - Al golpearlos, demonios y gárgolas saltan y caen a la lava girando, con grito y salpicón. Los santos suben al cielo con coro y una luz celestial.
  - En los dos casos el NPC deja de bloquear al instante y, 1,5 s después, se descuenta del contador.
  - El movimiento de muerte, que en Unity hace el `Rigidbody2D`, se reproduce con los mismos impulsos, giro y gravedad.
- **Efectos.** Se construyen la explosión del terreno (`TerrainExplosion2`), los dos salpicones de lava (`SalpiconLava`, `SalpiconLava2`) y la luz que aparece cuando un santo sube al cielo (`LuzAscensoCono`, con `DestroyGameObject`).
- **Victoria (`LevelManager`).** Se porta `restaUnDemonYEvaluaEstado` y `evaluaEstado` fuera del arcade. Al llegar a cero el contador:
  - suena el nivel completado, se muestra el rótulo con el número del nivel y nadie tiene el control;
  - en un nivel del juego, el nivel se marca como resuelto y, tras el telón, se carga el siguiente;
  - en un nivel de usuario se vuelve al editor.

  También se porta `killAllDaemons`. En Unity solo lo llama un botón del inspector de `LevelManager`; aquí sirve a las pruebas.
- **Prefabs y escena.** `Rock.tscn`, `Terrain.tscn`, `Daemon.tscn`, `Saint.tscn` y `Gargoyle.tscn` reciben su script con los valores del original. Los generadores construyen los prefabs de efectos y la luz celestial.

Queda fuera, para un cambio posterior:
- el GodGoku (tecla `G` y el combo abajo + arriba + `C`);
- el modo arcade completo: temporizador, truenos, penalización al reiniciar, contadores, game over y escena final. La rama arcade de `evaluaEstado` queda con las llamadas protegidas, como ahora.

No se portan, porque nada del juego los usa:
- `CelestialController` y `LuzCelestial.prefab`: ningún prefab ni escena los instancia;
- `LuzSalpiconLava.prefab`: su `Instantiate` está comentado en el original;
- `TerrainExplosion.prefab` y `LuzAscensoCelestial.prefab`: sin referencias.

## Capabilities

### New Capabilities
- `level-elements`: comportamiento de las rocas, el terreno y los tres tipos de enemigo (demonios, santos y gárgolas): cómo se mueven por la rejilla, cómo responden al golpe del personaje y cuándo dejan de contar como enemigos.

### Modified Capabilities
- `level-gameplay`: se añaden el descuento del contador de enemigos y el nivel completado. Al eliminar al último enemigo se muestra el rótulo, se retira el control, se guarda el nivel como resuelto y se pasa al siguiente (o se vuelve al editor con un nivel de usuario).

## Impact

- **Nuevos:**
  - `scripts/RockMovement.gd`, `scripts/TerrainBehaviour.gd`, `scripts/NPCBehaviour.gd`, `scripts/HellNPCBehaviour.gd`, `scripts/DemonBehaviour.gd`, `scripts/SaintBehaviour.gd`, `scripts/GargoyleBehaviour.gd`, `scripts/DestroyGameObject.gd`;
  - un auxiliar de detección compartido por rocas y NPC (rayos y casillas de tilemap);
  - escenas de efectos y de la luz celestial en `scenes/prefabs/FX/`;
  - pruebas en `tests/`.
- **Modificados:**
  - `tools/construir_prefabs_main.gd`, que pone los scripts y construye los efectos;
  - los prefabs regenerados;
  - `scripts/LevelManager.gd` (`restaUnDemonYEvaluaEstado`, `evaluaEstado`, `killAllDaemons`);
  - `.port/notas.md`, `.port/inventario/port-checklist.md` y la skill.
- **Sin cambios:** `PlayerMovementCR.gd`. Ya llama por nombre a `MoveToRight`/`MoveToLeft`, `Dissolve` y `GoToHeavenOrHell`, y lee la propiedad `hit`.
- **Pruebas existentes:** las que usaban dobles (`test_movimiento_jugador`, `test_animacion_jugador`) siguen poniéndolos. Las que cargan niveles reales pasan a ver rocas que caen y NPC que bloquean, y puede hacer falta ajustarlas.
