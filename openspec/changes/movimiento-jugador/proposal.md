# Proposal

## Why

`main-escena-y-niveles` dibuja cualquier nivel y deja recorrerlos, pero la Muerte no se mueve: el juego aún no se puede jugar. Este es el segundo de los tres cambios de la jugabilidad de `Main`. Porta el controlador del personaje (`PlayerMovementCR`), que es lo que convierte la escena en un juego. `elementos-de-nivel` añadirá después cómo reaccionan rocas, terreno, demonios, santos y gárgolas.

## What Changes

- **`scripts/PlayerMovementCR.gd`**, port del controlador de los dos personajes (`PL` y `CP`):
  - movimiento por celdas con las flechas, giro con pausa, escaleras, gravedad con espera antes de caer y apoyo sobre el otro personaje;
  - detección del entorno como el original: casillas de los tilemaps de plataformas y escaleras, y rayos cortos contra rocas, terreno, NPC y el otro personaje;
  - golpe de guadaña: animación, sonido, pausa tras golpear una roca y avance a la celda del terreno o del NPC golpeado. Llama a `MoveToRight`/`MoveToLeft`, `Dissolve` y `GoToHeavenOrHell` del elemento si el elemento las tiene;
  - viaje entre puertas y aviso de puerta bloqueada;
  - cambio de personaje con `C` y la guadaña volando hasta el otro;
  - teclas de partida: `R` reinicia el nivel, `Q` sale al título, y `X`/`Z` pasan al nivel siguiente o al anterior en modo de depuración;
  - sonidos de pasos, escalera y aterrizaje.
- **Animaciones del personaje.** La máquina de estados de `Player.controller` (11 estados, parámetros y disparadores `Attack`/`AttackEnd`) pasa a código. Las animaciones ya convertidas se reproducen con sus eventos (`PlayDeathFootStepClip`, `setTriggerAttackEnd`...).
- **`scripts/DoorBehaviour.gd`**, port de `DoorBehaviour`: la puerta está bloqueada mientras algo ocupa su trigger, y se abre con su animación cuando el personaje la cruza.
- **Prefabs.** Se construye la guadaña (`scythe.prefab`). `Player.tscn` y `Door.tscn` reciben sus scripts y lo que necesitan para detectar (capas de los rayos, trigger de puerta).
- **`LevelManager`.** La llamada a `ReiniciaMovimiento` al colocar a los personajes pasa a ser directa. Se exponen las listas que usa el personaje (`doorsInstances`, `levelHasCoPlayer`).

Queda para `elementos-de-nivel` cómo reacciona cada elemento al golpe: rocas que se desplazan y caen, terreno que se disuelve, NPC que suben al cielo o bajan al infierno, y el estado "golpeado" de los NPC. También el GodGoku (`G` y el combo abajo + arriba + `C`), la condición de victoria y el modo arcade (incluida la penalización de tiempo al reiniciar). Hasta ese cambio:
- las rocas no se mueven al golpearlas;
- el terreno golpeado no desaparece;
- los demonios, santos y gárgolas no frenan al personaje, porque el original solo cuenta como obstáculo a un NPC con `NPCBehaviour` sin golpear.

Las pruebas comprueban el lado del personaje con dobles que implementan esas funciones.

## Capabilities

### New Capabilities
- `player-movement`: movimiento por la rejilla del personaje controlado, interacción con lo que tiene al lado (guadaña, puertas) y reparto del control entre los dos personajes.

### Modified Capabilities
- `level-gameplay`: se añaden reiniciar el nivel con `R`, salir al título con `Q` durante la partida y saltar de nivel con `X`/`Z` en modo de depuración. Esas teclas viven en `PlayerMovementCR` y no estaban en el cambio anterior.

## Impact

- **Nuevos:** `scripts/PlayerMovementCR.gd`, `scripts/DoorBehaviour.gd`, `scenes/prefabs/scythe.tscn` y pruebas en `tests/`.
- **Modificados:**
  - `tools/construir_prefabs_main.gd`, que construye la guadaña y pone los scripts y exports del jugador y la puerta;
  - los prefabs regenerados `Player.tscn` y `Door.tscn`;
  - `tools/construir_main.gd`, que da a `PL` y `CP` su `playerControlID`, su `target` y sus tilemaps;
  - `scripts/LevelManager.gd`.
- **Sin cambios:** la entrada (`GameInputManager` ya lee todas las teclas de partida).
- **Skill `unity2d-to-godot`:** se amplía con cómo portar una máquina de estados de `Animator` a código y con las diferencias de los rayos de física de Unity frente a Godot.
