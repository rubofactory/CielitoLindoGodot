# Proposal

## Why

La opción «Editor de niveles» del título ya entra en `Main` en el estado `InLevelEditor`: la cámara va a la zona del editor, el puntero se ve y `Q` o `Escape` vuelven al título. Pero en esa zona no hay nada con lo que trabajar, porque `construir_main.gd` deja `LevelEditor` como marcadores vacíos y `LevelEditorManager.gd` solo tiene la parte de ficheros (`U{n}.csv`). Este cambio porta la parte visual y la interacción del editor. Con él, el único sistema del original que queda sin portar es la licencia y la exportación (`game-license`).

## What Changes

- **Rejilla del editor (`EditorTileMap.cs`).** Un clic en la capa `Editor` del `Grid` convierte la posición del ratón en celda y llama a `LevelEditorManager.PlaceLevelElementOnGrid`. La clase `EditorElement` ya está portada.
- **Colocación (`LevelEditorManager.cs`, resto del script).** Se porta línea a línea lo que falta:
  - `Awake`, con las referencias por grupo: rejilla, número de nivel de usuario y aviso.
  - `PlaceLevelElementOnGrid`: sustituye lo que haya en la celda. Plataforma y escalera se pintan como tiles (la plataforma es la `RuleTile` gris). Las demás brochas instancian su prefab en el centro de la celda.
  - Contadores de jugador, co-jugador y puertas (como máximo 1, 1 y 2), con el aviso traducido durante 2 s, que se reinicia si llega otro.
  - `LoadUserLevelFromCSV`, `ClearUserLevel` y `VaciaNivel`, con el pintado por lotes (`IniciaLote`/`TerminaLote`) y la reserva de instancias por brocha (`ObtenInstancia`/`DevuelveInstancia`).
  - El guardado de los `PlayerPrefs` al salir de la escena.
- **Brochas (`LevelEditorBrush.cs`).** Los once botones de la paleta (`Prefabs/LevelEditor/*Brush.prefab`) eligen la brocha con un clic y mueven el selector (`SelectorEditor.prefab`) encima. Los mismos prefabs son los gráficos que se colocan en la rejilla.
- **Botones (`EditorButton.cs`).** Jugar, guardar, borrar, nivel anterior y siguiente, y salir. Al pulsar encogen al 95 % y se tiñen de naranja, y al soltar recuperan su aspecto. Suenan siempre, pero solo actúan si ha pasado su espera desde la última acción: jugar 2 s, guardar y salir 1,5 s, borrar 0,5 s y cambiar de nivel 0,125 s.
  - Guardar muestra «¡Nivel guardado!» 1 s.
  - Jugar guarda, muestra «¡A jugar!» 0,75 s y entra en la partida con el telón (`enterLevelFromEditorCR`, ya portado).
  - Cambiar de nivel va del 1 al 200, recuerda el número en `PlayerPrefs` y no guarda el nivel que se deja.
  - Salir vuelve al título con la opción del editor.
- **Escena `Main` (`construir_main.gd`).** El nodo `LevelEditor` deja de ser un marcador y se genera desde el volcado:
  - los avisos animados (`LevelSavedText`, `PlayLevelText`, `CantAddElementText`, con la animación `LevelCompletedText`);
  - los seis botones con su sprite y su collider;
  - el selector y la paleta de brochas;
  - el número de nivel de usuario (`UserLevelText`);
  - los rótulos «- Jugar -», «- Guardar -» y «- Borrar -», que en el original no se traducen.

  La capa `Editor` del `Grid` recibe el script y el collider de `EditorTileMap`. Los prefabs de las brochas y del selector se generan en `scenes/prefabs/LevelEditor/`.
- **Clics como en Unity (`BoxCollider2DRaton`).** Hasta ahora ningún collider de los menús se solapaba con otro, y cada uno atendía el clic por su cuenta. En el editor sí se solapan: cada elemento colocado lleva el collider y el `LevelEditorBrush` de su prefab, encima del collider de la rejilla. Como en el `SendMouseEvents` de Unity, el clic irá solo al collider más cercano a la cámara. `OnMouseUp` llegará al mismo objeto que recibió el `OnMouseDown`, al soltar el botón en cualquier sitio. Qué collider queda delante se comprueba en el original con el MCP de Unity (solo Play) antes de implementarlo.

## Capabilities

### New Capabilities
- `level-editor`: el editor de niveles de usuario. Cubre la entrada con el último nivel de usuario, las brochas y la colocación en la rejilla de 11 × 8, los límites de jugador, co-jugador y puertas con su aviso, guardar y borrar, cambiar de nivel de usuario, probar el nivel y salir del editor.

### Modified Capabilities
Ninguna. `level-gameplay` ya cubre la parte del editor que está fuera de él: la cámara en (16, 42), los textos ocultos, la ayuda de controles con solo «salir», `Escape` hacia el título, `R` que recarga el nivel de usuario y la vuelta al editor al completarlo. `menus-navigation` ya cubre la opción del título y que se oculte en la versión Lite. `level-format` ya cubre el formato de `U{n}.csv`.

## Impact

- Scripts nuevos: `EditorTileMap.gd`, `LevelEditorBrush.gd` y `EditorButton.gd`.
- Scripts que cambian:
  - `LevelEditorManager.gd`, que se completa;
  - `BoxCollider2DRaton.gd`, que pasa a un solo destinatario por clic y añade `OnMouseUp`;
  - `EditorElement.gd`, que solo cambia de comentario.
- Generadores: `construir_main.gd` genera el nodo `LevelEditor` y el collider de la capa `Editor`. Los prefabs de `Prefabs/LevelEditor/` se generan con `construir_prefabs_main.gd` o con un generador propio. Se regenera `Main.tscn`.
- Las pruebas de menús que usan el ratón (`test_cursor` y las de opciones e idioma) deben seguir pasando con el nuevo reparto de clics. Pruebas nuevas del editor: colocación, límites, guardar, borrar, cambio de nivel, botones y probar el nivel. También capturas del editor para compararlas con Unity.
- Solo se lee el progreso del jugador. Las pruebas escriben sus `U{n}.csv` en su propia carpeta de datos.
- `.port/notas.md`: reparto de clics, reserva de instancias y decisiones del editor.
