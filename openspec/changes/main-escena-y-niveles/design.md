# Design

## Context

Motivación y alcance en `proposal.md`; comportamiento en `specs/`.

Lo que ya hay en el port: los datos de nivel (`LevelManager.cargaNivelDesdeCsv`, `LevelDTO`), `GameManager` con su estado estático e `InGameCanvasEnabled`, `PersistenceManager`, `AudioManager`, `I18n`, las acciones del InputMap con el nombre de cada `KeyCode`, `UnityInput`, las 32 animaciones y 17 controladores convertidos a `.tres` y todas las texturas en `assets/` (PPU 16; los tiles miden 32 × 32 px = 2 unidades). No hay ningún prefab, TileSet ni escena de juego. La escena principal es `scenes/Arranque.tscn`, vacía.

En el original, `Main.unity` contiene la partida, el selector y el editor en zonas distintas del mismo grid: partida con la cámara en (15, 12), selector bajo y = −2 y editor en (16, 42). `LevelManager` es un `MonoBehaviour` con casi todo estático y corrutinas lanzadas por nombre.

Convenciones ya fijadas en el port (skill `unity2d-to-godot` y `base-proyecto`): posición Godot = (x · 16, −y · 16); `Camera2D.zoom` = 2,5 para tamaño ortográfico 9; capas físicas con el mismo índice + 1.

## Goals / Non-Goals

**Goals:**
- Que cualquier nivel dibujado en el port sea indistinguible del original en una captura, plataformas con reglas incluidas.
- Que la escena, los prefabs y `LevelManager` tengan ya la forma que necesitan `movimiento-jugador` y `elementos-de-nivel`: esos cambios solo añaden scripts de comportamiento a nodos que ya existen.

**Non-Goals:**
- Comportamiento de personajes y elementos, `evaluaEstado`, modo arcade, GodGoku, interfaz del editor.
- Portar `Title` u otras escenas: la entrada y la salida de `Main` son provisionales (D9).

## Decisions

### D1. Una escena por escena y un `.tscn` por prefab

`scenes/Main.tscn` reproduce la jerarquía de `Main.unity` con los mismos nombres de nodo, tomados del volcado de `dump_asset.py`, y los grupos de Godot hacen de tags (`PlatformsTileMap`, `LevelText`...). Así `buscaPorTag` se porta tal cual con `get_tree().get_first_node_in_group(tag)`. Los prefabs van a `scenes/prefabs/` con la misma subcarpeta que en Unity (`Decorators/`, `Transitions/`, `LevelEditor/`...), construidos con la tabla de componentes de la skill: `SpriteRenderer` pasa a `Sprite2D`, `Animator` a `AnimationPlayer` con su `AnimationLibrary`, `BoxCollider2D` a `CollisionShape2D`, y `Rigidbody2D` según su tipo.

Los prefabs llevan ya colisiones, capas y cuerpos físicos, aunque nadie los use hasta los cambios siguientes. Sus scripts de comportamiento no se añaden. Con su `AnimationPlayer` reproducen el estado por defecto de su controlador, para que se vean igual que al empezar un nivel en Unity.

Alternativa descartada: construir solo sprites ahora y rehacer los prefabs después. Habría que tocar dos veces cada `.tscn` y repetir la comparación visual.

### D2. Orden de dibujo

Las sorting layers del original (`Background`, `Platforms`, `Shadows`, `Doors`, `Terrain`, `Rocks`, `Ladders`, `Demons`, `Player`, `Default`) pasan a `z_index` = índice × 100 y el `sortingOrder` se suma a ese valor. Las instancias del mismo `z_index` se dibujan en orden de árbol, que es el de creación, como en Unity con mismo orden y misma Z. Por eso `dibujaNivel` crea los elementos en el mismo orden que el original.

### D3. Tilemaps y TileSets

`export_tilemaps.py` exporta las celdas fijas de los 7 tilemaps de `Main` y `build_tilemaps.gd` crea los TileSets y las capas. Las celdas de Unity `(x, y)` pasan a celdas Godot `(x, −y − 1)`, y `LevelManager` usa un auxiliar `celdaGodot(Vector3i)` en lugar de repetir la conversión. Cada tile del TileSet lleva el dato personalizado `tile` con el nombre del asset de Unity (`PlatformsRuleTileGrey`, `Background_Grey`...): sirve para comparar tiles al evaluar reglas (D4) y en las pruebas. `CellToWorld` se porta como esquina inferior izquierda de la celda en unidades de Unity, para que `celdaAMundo` siga siendo `(x + 1, y + desplazamientoY)`.

### D4. RuleTile

`PlatformsRuleTileGrey` (y `PlaformsRuleTile`, que no se usa en `Main` pero se exporta igual) tiene 15 reglas de vecindad 3 × 3 sin transformaciones. Se porta la lógica de `RuleTile.cs` del original:
- La primera regla cuyos 8 vecinos encajan da el sprite. `This` significa misma tile en la vecina, `NotThis` otra tile o vacía, y `DontCare` no mira la vecina. Si ninguna regla encaja, se usa el sprite por defecto.
- Al poner o quitar una celda se refrescan ella y sus 8 vecinas.

Un script nuevo de la skill, `export_ruletiles.py`, convierte el `.asset` en un JSON de reglas. `scripts/RuleTile.gd` lo carga y ofrece `SetTile(capa, celda, tile)` y `SetTilesBlock(capa, zona, tiles)`, que actualizan el `atlas_coords` del sprite resultante. `pintaTiles` y `clearLevel` pasan por él.

Comprobación: Unity guarda en la escena el sprite calculado de cada celda fija (`m_TileSpriteArray`). Evaluar las reglas sobre las 506 celdas fijas de `Platforms` debe dar exactamente esos sprites, sin depender de capturas.

Alternativa descartada: el terreno automático (*terrains*) de Godot. Usa otro algoritmo (bits de esquina y lado) y no garantiza el mismo sprite que la regla del original en cada vecindad.

### D5. Luces 2D

`Global Light 2D` es global, blanca y de intensidad 1. Con el material *Sprite-Lit* da el mismo resultado que sin luz, así que no se porta. `LuzInfernal` (roja, intensidad 1, con su animador desactivado) y `LuzCelestial` (inactiva) pasan a `PointLight2D`, con la textura de caída y el radio del original. Las sorting layers a las que afectan se traducen a `range_item_cull_mask`, y cada capa de dibujo recibe su bit en `light_mask`. El resultado se compara a ojo con el original (tarea de comparación visual), porque el modelo de luz de URP y el de Godot no son idénticos.

### D6. Corrutinas, tiempo y aleatorio

Cada `IEnumerator` pasa a una función con `await`: `yield return null` es `await get_tree().process_frame`, `WaitForSeconds(t)` es `await get_tree().create_timer(t, false).timeout` y `yield return StartCoroutine(x)` es `await x()`. `StartCoroutine(nombre)` se porta como `call(nombre)` sin `await`, igual que el original, que no espera. `Time.deltaTime` es `get_process_delta_time()`, `Time.time` es `Time.get_ticks_msec() / 1000.0`: el original nunca cambia `Time.timeScale` (en `FPSLimitter`, `tweakEnabled` está a 0 en todas las escenas), así que el tiempo escalado coincide con el real, y solo se usa para restar instantes y `Time.frameCount % 4` es `Engine.get_process_frames() % 4`. `Random.Range(0, n)` es `randi_range(0, n − 1)`.

### D7. `GameInputManager`

Pasa de solo tener el enum a portarse entero, salvo `ProcessTouchInputs`, como nodo de `Main` con `instance`. `[DefaultExecutionOrder(-100)]` se porta como `process_priority = -100`, para que lea las teclas antes que los demás nodos. `readyToClear` se pone en `_physics_process`, igual que en `FixedUpdate`. `GetKey` es `Input.is_action_pressed` y `GetKeyDown` es `Input.is_action_just_pressed`, con las acciones que ya existen.

### D8. Interfaz

`InGameCanvas` (Screen Space Overlay, escala con referencia 800 × 600 por anchura) y `KeyControlCanvas` (tamaño de píxel constante) pasan a `CanvasLayer` con un `Control` raíz. El primero se escala con la anchura de la ventana, como `CanvasScaler`. `Text` pasa a `Label` con la fuente `ELRIOTT2`, el tamaño, el color y la alineación del original, `Image` a `TextureRect`, y `UITextI18n` es un script pequeño que pone el texto de su clave en cada fotograma, como el original en su `Update`. `LevelCompletedText` es un `TextMesh` en el mundo: pasa a `Label` dentro de un `Node2D` con la escala 0,25, oculto. Lo mostrará `evaluaEstado` en `elementos-de-nivel`.

### D9. Entrada y salida provisionales de `Main`

`scripts/SceneManager.gd` porta `SceneManager.LoadScene(nombre)` a `res://scenes/<nombre>.tscn`. Si esa escena todavía no existe, avisa en el log y carga `Arranque`. `Arranque` recibe un script provisional que hace lo mismo que el bloque `#if UNITY_EDITOR` de `LevelManager.Start`: si el nivel actual no se ha leído del progreso, lo lee, pone la pantalla en partida y carga `Main`. Con el argumento `-- --pantalla=selector` o `-- --pantalla=editor` entra en esa pantalla, para probarlas sin `Title`. El bloque `#if UNITY_EDITOR` de `Start` se porta también, con `OS.has_feature("editor_runtime")`, para poder lanzar `Main` directamente desde el editor (F6). `.port/notas.md` anota que al portar `Title` hay que quitar el script de `Arranque` y el desvío de `SceneManager`.

### D10. Fin de `cargaNivelDesdeCsv`

`levelStatusArray` pasa a `static var` de `LevelManager`, de 300 posiciones, y lo carga `Start`. Al final de `cargaNivelDesdeCsv` se añaden, en el sitio del comentario de `formato-niveles`, `GuardarProgresoDeNiveles(levelStatusArray, nivelACargar)` (si no es nivel de usuario ni modo arcade) y `actualizaTextoDemons()`. Las pruebas de `formato-niveles` cargan niveles sin escena: `actualizaTextoDemons` no hace nada si `demonsText` es `null`, y esas pruebas usan modo arcade o una carpeta de datos propia, para no escribir el progreso real.

### D11. Pruebas

- **Headless, sobre `Main` instanciada en la prueba:** posiciones de jugador y elementos en varios niveles, recuento de tiles e instancias tras dibujar y tras borrar (del 200 al 1), co-jugador inactivo, celdas de la columna 14 que se quedan, textos de nivel y demonios por idioma, rejilla del selector (posición de los recuadros 1, 4, 5 y 6, fondo verde, versión gratuita con 50), cursor (bordes, filas, bloqueo durante el desplazamiento, llegada en 0,2 s, cámara), siguiente, anterior y siguiente sin completar, y el guardado del último nivel cargado.
- **RuleTile:** las 506 celdas fijas de `Platforms` frente a `m_TileSpriteArray`, y reglas sueltas con vecindades a mano.
- **Telón y transiciones:** con tiempo simulado, que se elige un par, que se abre el mismo y que el cierre y la apertura llegan a ±10 y ±35 de la cámara.
- **Visual, con ventana:** capturas de los niveles 1, 2, 100 y 200, del selector y del panel de teclas. El usuario las compara con las de la versión Unity, porque el original no se puede ejecutar desde aquí.

## Risks / Trade-offs

- [El volcado de `Main` no muestra algún override de prefab o componente] → Cada nodo se compara con su entrada en `.port/tmp/Main.txt`, y las capturas detectan lo que se escape.
- [Las luces 2D no se ven igual que en URP] → D5. Si la diferencia es visible, se ajusta la intensidad o la energía a ojo y se anota en `.port/notas.md`.
- [`Arranque` provisional y `SceneManager` con desvío] → Quedan anotados en `.port/notas.md` y se quitan al portar `Title`. Mientras tanto, volver al título reinicia `Main` en partida.
- [La spec del original describe una ayuda de controles con `C` solo si hay segundo jugador (`PCControlsInfoTextBehaviour`), pero ninguna escena usa ese script] → Se porta lo que se ve en el juego: el panel de `UIManager`, que en partida muestra siempre la tecla de pasar guadaña. La discrepancia queda en `.port/notas.md`.
- [Los prefabs llevan física sin scripts: un `RigidBody2D` dinámico caería solo] → Al construirlos resultó que ningún prefab de `Main` tiene un `Rigidbody2D` dinámico (son cinemáticos o solo colisionadores), así que no hace falta congelar nada.
