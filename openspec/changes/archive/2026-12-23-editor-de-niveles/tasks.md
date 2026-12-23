# Tasks

Notas:
- `<U>` = `D:\Dev\Unity\Unity Projects\CielitoLindo27PC` (solo lectura), `<G>` = este proyecto, `<GD>` = `D:\Dev\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe`.
- Las pruebas headless se ejecutan con `<GD> --headless --path <G> --fixed-fps 50 --script res://tests/<prueba>.gd` y deben salir con código 0, sin errores ni avisos de recursos sin liberar.
- Las pruebas usan su propia carpeta de datos y sus propias preferencias (`AyudaPruebas.carpetaDeDatos` y `AyudaPruebas.preferenciasDePrueba`), para no tocar el progreso, los niveles de usuario ni las preferencias del jugador.
- Cada prueba nueva se comprueba con mutaciones del código que vigila (cambiar una constante o quitar una condición debe hacerla fallar), restaurando después el fichero.
- El MCP de Unity solo se usa para consultar, entrar en Play y hacer capturas, sin guardar nada. Antes de entrar en `Main` en el original se copia su carpeta de datos (`%USERPROFILE%\AppData\LocalLow\RuboFactory\CielitoLindo`), y se restaura y se compara al terminar.

## 1. Comprobaciones en el original

- [x] 1.1 Con el MCP de Unity, en Play en el editor de niveles del original: colocar una roca, hacer clic sobre ella con la brocha de demonio y comprobar que la celda pasa a tener un demonio y que el selector no se mueve (D1). Buscar en `<U>/Assets/Scripts` qué se hace con la etiqueta `MobileInput` y mirar en una captura si `LevelEditorCanvas` se ve en PC (D7). Anotar los dos resultados en `.port/notas.md`. Si el clic va al elemento colocado, parar y proponer el cambio de la spec antes de seguir. Verificar que la carpeta de datos del original queda igual que su copia
- [x] 1.2 Volcar con `dump_asset.py --json` los prefabs de `<U>/Assets/Prefabs/LevelEditor/` a `.port/tmp/prefabs/LevelEditor/`, y volver a volcar `Main` con `--full` si al volcado le faltan campos de `LevelEditor`. Verificar que existen los ficheros y que se leen con `JSON.parse_string`

## 2. Clics como en Unity (D1)

- [x] 2.1 Añadir a `BoxCollider2DRaton.gd` la `profundidad` (z de mundo de Unity), el reparto de cada clic al collider activo de menor profundidad que contiene el punto, y `OnMouseUp` al soltar, dirigido al mismo destinatario. Los colliders de nodos ocultos o desactivados no cuentan. Hacer que `construir_menus.gd` ponga la `profundidad` desde el volcado y regenerar los menús. Verificar con `git diff` (sin UID) que en las escenas solo cambia `profundidad`, y que pasan `test_cursor`, `test_menu_opciones`, `test_menu_titulo` y `test_prefabs_menus`
- [x] 2.2 Crear `tests/test_raton.gd` con colliders de prueba solapados:
  - solo recibe `OnMouseDown` el de menor profundidad;
  - con empate, el primero en el árbol;
  - `OnMouseUp` llega al mismo aunque se suelte fuera;
  - un collider oculto o con `process_mode` desactivado no recibe el clic;
  - con el cursor capturado se usa el centro del viewport.

  Verificar que pasa y que las mutaciones se detectan

## 3. Prefabs y escena (D3, D6, D7)

- [x] 3.1 Generar en `scenes/prefabs/LevelEditor/` los once prefabs de brocha y `SelectorEditor`: `Sprite2D` con su sprite y su pivote, `BoxCollider2DRaton` de 2 × 2 y el nodo `LevelEditorBrush` con `brush`. Crear `scripts/LevelEditorBrush.gd`: `OnMouseDown` elige la brocha y mueve el selector encima, o avisa si no tiene selector. Verificar con `validate_resources.gd` y con una prueba de los prefabs (sprite, collider y brocha de cada uno)
- [x] 3.2 Generar en `construir_main.gd` el nodo `LevelEditor` (D6): los avisos con su grupo, su renderer oculto y la animación `LevelCompletedText`; `UserLevelText`; los rótulos fijos `- Jugar -`, `- Guardar -` y `- Borrar -`; los seis botones con su collider y el nodo `EditorButton` con `type`; la paleta con `selector` apuntando a `SelectorEditor`; y el nodo `LevelEditorManager` con sus ocho prefabs y sus dos tiles. También el nodo `EditorTileMap` y el collider en la capa `Editor` del `Grid`, y `LevelEditorCanvas` según 1.1. Regenerar `Main.tscn` y verificar con `git diff` (sin UID) que solo cambia `LevelEditor` y la capa `Editor`, y que pasan `validate_resources.gd` y `test_main_escena`, ampliada con la `profundidad` de la rejilla, los botones y las brochas

## 4. Colocación (D2, D3, D4)

- [x] 4.1 Portar el resto de `LevelEditorManager.cs`:
  - `Awake`, con las referencias por grupo, el registro de `instance` y el reinicio de contadores, reserva y brocha;
  - `showCantAddElementText` y `MuestraAvisoNoSePuedeAnadir`, con la generación (D4);
  - `PonTile`, `IniciaLote` y `TerminaLote` (D2);
  - `ObtenInstancia` y `DevuelveInstancia` (D3);
  - `PlaceLevelElementOnGrid`, `LoadUserLevelFromCSV`, `CargaCeldasDesdeCsv`, `ClearUserLevel` y `VaciaNivel`;
  - el guardado de `PlayerPrefs` en `_exit_tree` y en pausa (D5).

  Crear `scripts/EditorTileMap.gd` (clic → celda → `PlaceLevelElementOnGrid`) y actualizar el comentario de `EditorElement.gd`. Verificar que `Main` en `InLevelEditor` carga el nivel de usuario de la carpeta de la prueba sin errores
- [x] 4.2 Crear `tests/test_editor.gd` con clics reales:
  - al entrar, `Nivel: U1` (y el número de `CurrentUserLevel` si está guardado), brocha de plataforma y selector sobre ella;
  - elegir cada brocha mueve el selector;
  - colocar cada elemento en la celda pulsada (tile o dibujo en el centro), sustituir lo que haya y borrar con el borrador;
  - plataformas contiguas unidas como en la partida;
  - límites de 1 jugador, 1 co-jugador y 2 puertas con el aviso traducido 2 s, un aviso que corta al anterior y el hueco que queda al quitar uno;
  - cargar un `U{n}.csv` con todos los códigos y volver a generar el mismo CSV;
  - la reserva reutiliza las instancias.

  Verificar que pasa y que las mutaciones se detectan

## 5. Botones (D4, D5)

- [x] 5.1 Crear `scripts/EditorButton.gd` con el enum `EditorButtonType`:
  - aspecto al pulsar (95 % y naranja) y al soltar;
  - `PlayMenuClip` en cada pulsación;
  - las esperas entre acciones: 2 s, 1,5 s, 0,5 s y 0,125 s;
  - `ShowTextAndSave` (1 s) y `ShowTextAndPlay` (guardar, `PlayerPrefs.Save`, 0,75 s y `enterLevelCurtains` con `enterLevelFromEditorCR`);
  - borrar, nivel anterior y siguiente (de 1 a 200, `CurrentUserLevel` solo en memoria) y salir (`ExitToTitle` con `LevelEditor` e `InTitle`).

  Verificar que `Main` carga sin errores en `InLevelEditor`
- [x] 5.2 Ampliar `tests/test_editor.gd`:
  - cada botón con su aspecto, su sonido y su espera (dos pulsaciones seguidas solo actúan una vez);
  - guardar escribe el fichero y muestra `¡Nivel guardado!` 1 s;
  - borrar (la acción del botón, desactivado en PC) vacía la rejilla sin tocar el fichero, y los botones de borrar y salir no reciben clics;
  - anterior y siguiente sin salir de 1 a 200, sin guardar el nivel que se deja, manteniendo la brocha y recordando el número;
  - jugar guarda, muestra `¡A jugar!` 0,75 s y entra en la partida con `Nivel: U<n>`;
  - completar el nivel vuelve al editor con el mismo nivel y sin tocar el progreso del modo historia;
  - salir con `Q` y con `Escape` (y la acción del botón de salir) lleva al título con la opción del editor;
  - los avisos en castellano y en inglés.

  Verificar que pasa y que las mutaciones se detectan

## 6. Verificación frente al original

- [x] 6.1 Añadir a `test_capturas_main.gd` capturas del editor: vacío, con un elemento de cada brocha y plataformas contiguas, con el aviso de límite y con `¡Nivel guardado!`. Tomar con el MCP de Unity las mismas capturas del original, montar la comparación en `user://comparacion_unity/`, corregir las diferencias visibles y verificar que el usuario la revisa
- [x] 6.2 Recorrido con ventana junto con el usuario: entrar en el editor desde el título, elegir brochas y colocar elementos, chocar con los límites, guardar, borrar, cambiar de nivel de usuario, probar el nivel, completarlo, volver al editor y salir. Antes se copian el progreso, los `U{n}.csv` y las preferencias del usuario, y al terminar se restauran y se comparan con la copia. Verificar que no hay errores en la salida y que el usuario lo da por bueno frente a la versión Unity
- [x] 6.3 Actualizar `.port/notas.md`: reparto de clics por profundidad y `OnMouseUp`, reserva de instancias, lotes de tiles y rótulos sin traducir. Quitar de `LevelEditorManager.gd`, `EditorElement.gd` y `construir_main.gd` los comentarios que decían que el editor llegaba en otro cambio. Ejecutar todas las pruebas de `tests/` y verificar que pasan

## Workflow follow-up

- Archivar el cambio con `openspec archive editor-de-niveles` cuando el usuario haya revisado las capturas y el recorrido, y crear la spec principal `level-editor`.
