# Design

## Context

La motivación está en `proposal.md` y el comportamiento en la spec `level-editor` del cambio. Lo que ya hay en el port:

- `LevelEditorManager.gd` tiene el enum `Brush`, el diccionario `levelElements` y la parte de ficheros: `SaveCurrentUserLevel`, `MakeTextFile`, `LeeCeldasDesdeCsv`, `LeeLineas` y `generateLevelCSVString` (cambio `formato-niveles`). `EditorElement.gd` está completo.
- `LevelManager.gd` ya tiene todo lo del editor que queda fuera de él:
  - `enterEditorFromLevelCR`, `enterLevelFromEditorCR` y `cargaYDibujaNivelFromEditor`;
  - los textos ocultos en `InLevelEditor`;
  - la salida con `keyExit` (`Q` o `Escape`) hacia el título con la opción `LevelEditor`;
  - la vuelta al editor al completar un nivel de usuario.
- Fuera de `LevelManager`:
  - `MenuItemRoll.gd` entra en el editor desde el título y lo salta en la Lite;
  - `CursorVisibility.gd` muestra el puntero en `InLevelEditor`;
  - `LevelNumber.gd` lee `CurrentUserLevel` de `PlayerPrefs`.
- `Main_tilemaps.tscn` ya tiene la capa `Editor` (grupo `EditorTileMap`) con el mismo TileSet que el resto. `RuleTile.gd` ya pinta tiles por su nombre de asset de Unity, une las plataformas y pinta bloques con `SetTilesBlock`.
- `construir_main.gd` genera `LevelEditor` como marcadores vacíos con sus grupos.
- `BoxCollider2DRaton.gd` (de `menus`) llama a `OnMouseDown` de sus hermanos si el clic cae en su rectángulo. Usa el centro del viewport cuando el cursor está capturado. Cada collider atiende el clic por su cuenta, y no existe `OnMouseUp`.
- En el volcado de `Main`:
  - el collider de la capa `Editor` mide 21,8 × 15,67 unidades con centro en (11,02, 41,99), es decir, el área de 11 × 8 celdas de 2 unidades;
  - los botones tienen su `BoxCollider2D` y su `EditorButton` con `type`;
  - las brochas son instancias de `Prefabs/LevelEditor/*Brush.prefab` con el campo `selector` apuntando a `SelectorEditor`.
- Cada prefab de brocha tiene `SpriteRenderer`, un `BoxCollider2D` de 2 × 2 y `LevelEditorBrush`. `LevelEditorManager` usa los mismos prefabs como gráficos de lo colocado, así que cada elemento de la rejilla también tiene collider y `LevelEditorBrush` (con `selector` a null).

## Goals / Non-Goals

**Goals:**
- Portar línea a línea `EditorTileMap.cs`, `LevelEditorBrush.cs`, `EditorButton.cs` y el resto de `LevelEditorManager.cs`, con los mismos tiempos, textos y orden de llamadas.
- Generar todo el nodo `LevelEditor` y los prefabs del editor desde los volcados, sin editar escenas a mano.
- Repartir los clics como Unity cuando los colliders se solapan, sin cambiar el comportamiento de los menús, donde no se solapan.

**Non-Goals:**
- No se traducen los rótulos `- Jugar -`, `- Guardar -` y `- Borrar -`, que en el original son `TextMesh` fijos en castellano.
- No se cambia el formato de `U{n}.csv` ni la carga de niveles de usuario en la partida.
- No se portan los objetos del editor que solo sirven en móvil, si los hay (D7).

## Decisions

### D1. Un solo destinatario por clic, el más cercano a la cámara, y `OnMouseUp` al mismo

Unity manda `OnMouseDown` al primer collider que encuentra el rayo desde la cámara (`SendMouseEvents`, con `Physics2D.GetRayIntersection`). Con la cámara en z = −10 mirando hacia +z, gana el collider con la z de mundo más baja. `OnMouseUp` llega al mismo objeto al soltar el botón, esté donde esté el ratón.

En el editor, cada elemento colocado se pone en la z de la rejilla + 1. Por tanto, el collider de la rejilla debería quedar delante y el clic sustituir el elemento, como pide la spec. Antes de implementarlo se comprueba con el MCP de Unity (solo Play): un clic sobre una roca colocada con la brocha de demonio deja un demonio.

En el port:
- `BoxCollider2DRaton` tendrá `profundidad`: la z de mundo de Unity, que ponen los generadores y, para lo colocado en la rejilla, `LevelEditorManager`.
- Al pulsar, el primer collider que procesa el evento reúne todos los colliders activos del grupo `BoxCollider2DRaton` que contienen el punto y llama a `OnMouseDown` solo en el de menor `profundidad`. Con empate decide el orden del árbol. Marca el evento como resuelto para ese fotograma.
- Guarda ese destinatario y le manda `OnMouseUp` al soltar.
- Un collider de un nodo oculto o desactivado (un elemento devuelto a la reserva, D3) no cuenta, como un GameObject inactivo en Unity.

Alternativas descartadas:
- Usar el picking de física de Godot (`input_pickable`). Ordena por capa de lienzo y no por la z de Unity, y en Godot 4.8 avisa a varios objetos a la vez.
- Desactivar el collider de lo colocado. Cambiaría el original: el `LevelEditorBrush` de lo colocado seguiría sin recibir clics por la profundidad, pero un clic fuera de la rejilla y dentro de ese collider sí lo recibiría.

### D2. Tiles del editor con `RuleTile` y lotes con `SetTilesBlock`

`PonTile` llama a `RuleTile.SetTile(editorTilemap, celda, nombre)` con `PlatformsRuleTileGrey` o `Ladders2`, y con "" para vaciar. `IniciaLote` lee el bloque de la zona (x de 0 a 10, y de 17 a 24, en celdas de Unity) a un array. `PonTile` escribe en él mientras dura el lote, y `TerminaLote` lo pinta con `RuleTile.SetTilesBlock`, como el `GetTilesBlock`/`SetTilesBlock` del original. Las celdas de Unity se pasan a Godot con `LevelManager._celda`, como en el dibujo de niveles.

### D3. Prefabs de brocha como `PackedScene` y reserva con visibilidad y proceso

Los once prefabs de `Prefabs/LevelEditor/` y `SelectorEditor` se generan en `scenes/prefabs/LevelEditor/`. Cada brocha es un `Sprite2D` con un `BoxCollider2DRaton` de 2 × 2 unidades y un nodo `LevelEditorBrush` con `brush`. `LevelEditorManager` tendrá las ocho referencias de prefab como `PackedScene` exportadas. La paleta de `Main` son instancias de esos mismos prefabs con `selector` apuntando al nodo `SelectorEditor`.

`ObtenInstancia` saca una instancia de la pila de su brocha o instancia el prefab bajo `LevelEditor`. La coloca en el centro de la celda (la esquina de la celda + (1, 1) en Unity, pasada a Godot con `_aGodot`), con `profundidad` igual a la de la rejilla + 1. `DevuelveInstancia` la oculta y le pone `process_mode = DISABLED`, el equivalente de `SetActive(false)`, y la apila.

### D4. Corrutinas con `await` y generación

- `showCantAddElementText` pasa a una función con `await get_tree().create_timer(segundos, false).timeout`. El `StopCoroutine` del aviso anterior es un contador de generación, como el de `showAddedTime` en `modo-arcade-y-finales`: el aviso cortado no oculta el texto al terminar.
- `ShowTextAndSave` y `ShowTextAndPlay` de `EditorButton` también pasan a `await`.
- La entrada en la partida se lanza en `LevelManager.instance` (`enterLevelCurtains` con `enterLevelFromEditorCR`), como en el original.
- La espera entre acciones de cada botón usa el mismo reloj que el resto del port (`GameManager.time`) en lugar de `Time.time`.

### D5. `PlayerPrefs` del nivel de usuario

Los botones de nivel anterior y siguiente hacen `PlayerPrefs.SetInt("CurrentUserLevel", n)`, que en el original queda solo en memoria. El `PlayerPrefs` del port escribe en disco en cada `Set*` (D5 de `base-proyecto`), así que el número ya queda guardado al cambiar; los guardados de abajo se portan igual por fidelidad. `LevelEditorManager` guarda los `PlayerPrefs` en `_exit_tree` (el `OnDestroy` del original) y con `NOTIFICATION_APPLICATION_PAUSED` (el `OnApplicationPause`). Jugar llama a `PlayerPrefs.Save()` antes de entrar en la partida.

### D6. Generación de `LevelEditor` en `construir_main.gd`

`_levelEditor()` genera desde el volcado de `Main`:
- los `TextMesh` con `_textMeshDe`, con sus grupos (`LevelSavedText`, `PlayLevelText`, `CantAddElementText`, `UserLevelText`) y el renderer de los tres avisos oculto. Los avisos llevan el `AnimationPlayer` con la librería de `LevelCompletedText`, que ya usa el rótulo de nivel completado;
- los seis botones como `Sprite2D` con `BoxCollider2DRaton` (tamaño y desplazamiento del volcado) y el nodo `EditorButton` con `type`. En el `Main` de PC, `editorDeleteButton`, `editorExitButton` y los rótulos `PlayText`, `SaveText` y `DeleteText` están inactivos y ningún script los activa: se generan inactivos, y la salida queda en `Q` y `Escape`;
- la paleta y el selector como instancias de los prefabs de D3;
- el nodo `LevelEditorManager` con sus referencias.

A la capa `Editor` del `Grid` se le añade el nodo `EditorTileMap` con `grid` y su `BoxCollider2DRaton`. Cada `profundidad` sale de la z de mundo del volcado.

### D7. `LevelEditorCanvas`

En el volcado, `LevelEditorCanvas` tiene la etiqueta `MobileInput` y un `Text` `LevelText` con `Nivel: 0`. Antes de generarlo se busca en los scripts del original qué hace con la etiqueta `MobileInput` en PC y se mira en la captura de Unity si se ve. Si no se ve en PC, no se genera, como los demás controles táctiles.

### D8. Pruebas

- `test_editor.gd` (sin ventana, `--fixed-fps 50`) usa clics reales: `InputEventMouseButton` en la posición de pantalla de cada celda o botón, con el cursor visible. Usa su propia carpeta de datos y sus propias preferencias.
- Los menús que usan el ratón (`test_cursor`, `test_menu_opciones` y las demás que hagan clic) deben seguir pasando con D1.
- Las capturas del editor se toman con ventana en `test_capturas_main.gd` y se comparan con capturas del original tomadas con el MCP de Unity (solo Play y capturas, sin guardar nada).

## Risks / Trade-offs

- [D1 cambia `BoxCollider2DRaton`, que usan todos los menús] → Las pruebas de menús con ratón se ejecutan en cuanto se cambia, antes de seguir con el editor.
- [La profundidad del original podría no dar el resultado esperado] → Se comprueba en Unity con el MCP antes de implementar D1. Si gana el elemento colocado, se sigue al original y se corrige la spec.
- [Godot no tiene z de mundo: si un generador olvida poner `profundidad`, el orden sería el del árbol] → `test_main_escena` comprueba la `profundidad` de la rejilla, los botones y las brochas.
- [Las plataformas del editor podrían unirse distinto que en la partida, si la capa `Editor` tiene otras reglas] → Captura del editor con plataformas contiguas, comparada con Unity.
- [Probar el editor usa la carpeta de datos real si una prueba se olvida de la suya] → Todas las pruebas nuevas usan `AyudaPruebas.carpetaDeDatos`. Antes de los recorridos con ventana se hace una copia del progreso y de los `U{n}.csv` del jugador, y se restaura al terminar.
