# Proposal

## Why

`formato-niveles` ya convierte cualquier nivel en datos, pero el port todavía no tiene la escena `Main` ni puede enseñar un nivel. Es el primero de los tres cambios en que se reparte la jugabilidad de `Main`: este monta la escena y deja dibujar, limpiar y recorrer niveles; `movimiento-jugador` y `elementos-de-nivel` añadirán después el comportamiento sobre esta base. Sin movimiento, todo lo de aquí se puede comparar con capturas del original nivel a nivel.

## What Changes

- **Escena `Main`** (`scenes/Main.tscn`) con la jerarquía del original: cámara, grid con sus tilemaps (`Background`, `Platforms`, `Ladders`, `Terrain`, `Demons`, `Ref` inactivo) y sus celdas fijas, `InGameCanvas`, `KeyControlCanvas`, `LevelCompletedText`, `Lightning`, jugador y segundo jugador. Del grupo `LevelEditor` solo entra lo que necesita la cámara; el resto llega con el cambio del editor.
- **Tiles y prefabs.** TileSets de los tiles que usa `Main`. El tile de plataformas es un `RuleTile` cuyo dibujo depende de las 8 celdas vecinas: se porta su evaluación de reglas del original (`Addons/Tilemap/Tiles/Rule Tile/Scripts/RuleTile.cs`). Escenas `.tscn` de los prefabs que instancia `Main`: roca, terreno, puerta, las 8 decoraciones, demonio, santo, gárgola, jugador, número y recuadro del selector y los 10 telones. Cada una lleva sprites, animaciones, colisiones y capas, pero no los scripts de comportamiento, que añaden los dos cambios siguientes.
- **`LevelManager`:** `Awake`, `Start` y `Update`, `cargaYDibujaNivel`, `cargaYDibujaNivelFromEditor`, `siguienteNivel`, `nivelAnterior`, `siguienteNivelNoCompletado`, `clearLevel`, `dibujaNivel` y sus auxiliares, los textos de nivel y demonios, el selector de niveles completo y las transiciones con telón entre selector, partida y editor. Se completa el final de `cargaNivelDesdeCsv` que dejó pendiente `formato-niveles`: guardar el último nivel cargado y `actualizaTextoDemons`.
- **Scripts de apoyo:** `CurtainsManager`, `GameInputManager` (lectura de teclas, sin táctil), `UIManager` (panel de teclas, sin táctil), `EscapeGotoTitle`, `ColorController` y `FPS`. `PCControlsInfoTextBehaviour` no se porta, porque ninguna escena lo usa.
- **Entrada provisional a `Main`.** Hasta que se porte `Title`, `Arranque` abre `Main` en partida, o en el selector o el editor si se pide por línea de comandos. Salir al título vuelve a `Arranque`. Lo mismo hace el original al darle a Play en el editor de Unity con `Main` abierta.

No se incluyen, y quedan para los cambios siguientes, el movimiento de los personajes y las teclas de partida que viven en `PlayerMovementCR` (`R`, `Q`, `C`, `X`/`Z`, `G`), el comportamiento de rocas, terreno, demonios, santos, gárgolas y puertas, la condición de victoria y el rótulo de nivel completado (`evaluaEstado`), el modo arcade (temporizador, truenos, GodGoku) y la interfaz del editor de niveles.

## Capabilities

### New Capabilities
- `level-display`: cómo se dibuja un nivel en `Main` a partir de sus datos (celdas, tiles con reglas, elementos y personajes) y cómo se borra al cambiar de nivel.
- `level-gameplay`: ciclo de un nivel dentro de `Main`. Este cambio cubre el inicio de un nivel, el paso al siguiente y al anterior, las transiciones con telón, la ayuda de controles y la salida al título con `Escape`. Los dos cambios siguientes añadirán el resto de requisitos.
- `level-selector`: rejilla de niveles con los resueltos en verde, cursor, entrada en un nivel y salida del selector.

### Modified Capabilities
- `level-format`: al cargar un nivel del juego fuera del modo arcade, el juego guarda ese nivel como último cargado. Es la parte de `cargaNivelDesdeCsv` que se dejó pendiente.

## Impact

- Nuevos: `scenes/Main.tscn`, `scenes/prefabs/*.tscn`, TileSets en `assets/Tilemaps/`, `scripts/RuleTile.gd`, `scripts/CurtainsManager.gd`, `scripts/UIManager.gd`, `scripts/EscapeGotoTitle.gd`, `scripts/ColorController.gd`, `scripts/FPS.gd`, pruebas en `tests/`.
- `scripts/LevelManager.gd` pasa de solo datos a nodo de la escena (`instance`, referencias, corrutinas como funciones `await`). `scripts/GameInputManager.gd` pasa a ser un nodo de `Main`. `scripts/DTOs/LevelDTO.gd` gana las listas de instancias.
- `scenes/Arranque.tscn` gana un script de arranque provisional. `.port/notas.md` recoge qué hay que cambiar al portar `Title`.
- Skill `unity2d-to-godot`: se amplía con el soporte de `RuleTile` (exportación de reglas y evaluador), que sirve para otros juegos.
