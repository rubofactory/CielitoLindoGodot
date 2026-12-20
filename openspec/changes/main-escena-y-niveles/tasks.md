# Tasks

Notas: `<U>` = `D:\Dev\Unity\Unity Projects\CielitoLindo27PC` (solo lectura), `<G>` = este proyecto, `<GD>` = `D:\Dev\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe`, `<SK>` = `.claude/skills/unity2d-to-godot/scripts`. Los volcados de escenas y prefabs van a `<G>/.port/tmp/` (ignorada por git). Las pruebas headless se ejecutan con `<GD> --headless --path <G> --script res://tests/<prueba>.gd` y deben salir con código 0.

## 1. RuleTile en la skill (D4)

- [x] 1.1 Escribir `<SK>/export_ruletiles.py` (solo biblioteca estándar, con `ensure_outside_source`): convierte un `RuleTile` `.asset` en JSON con el sprite por defecto, y por cada regla sus 8 vecinos (`DontCare`/`This`/`NotThis`), su sprite, su transformación y su salida. Avisar si alguna regla usa transformación, salida aleatoria o animada, o posiciones de vecino no estándar. Ejecutarlo sobre `PlatformsRuleTileGrey` y `PlaformsRuleTile`, y verificar que el JSON tiene 15 reglas con los mismos vecinos que el `.asset`
- [x] 1.2 Escribir `scripts/RuleTile.gd` con la lógica de `<U>/Assets/Addons/Tilemap/Tiles/Rule Tile/Scripts/RuleTile.cs` (primera regla que encaja, `This` = misma tile, refresco de la celda y sus 8 vecinas) y `SetTile`/`SetTilesBlock` sobre una `TileMapLayer`; crear `tests/test_ruletile.gd` con vecindades a mano (aislada, fila, columna, esquinas) y su sprite esperado según el JSON; verificar que pasa
- [x] 1.3 Documentar en `SKILL.md` y `references/asset-conversion.md` de la skill el soporte de `RuleTile` (exportación, evaluador y forma de comprobarlo con `m_TileSpriteArray`); verificar que el flujo descrito se puede seguir tal cual

## 2. Tilemaps de `Main` (D2, D3)

- [x] 2.1 Ejecutar `dump_asset.py` sobre `Main.unity` y `export_tilemaps.py` sobre la misma escena; crear con `build_tilemaps.gd` los TileSets (en `assets/Tilemaps/`) y las 7 `TileMapLayer` (`Background`, `Platforms`, `Ladders`, `Terrain`, `Demons`, `Ref`, `Editor`), con el dato personalizado `tile` = nombre del asset de Unity, `z_index` por sorting layer (D2), y colisión en `Platforms` (sólida, capa `Platforms`) y `Ladders` (área, capa `Ladders`) como sus `TilemapCollider2D`/`CompositeCollider2D`; verificar con `validate_resources.gd` y contando que cada capa tiene el mismo número de celdas que su `Tilemap` en el volcado (`Background` 702, `Platforms` 506, `Ref` 1730, `Editor` 88)
- [x] 2.2 Añadir a `tests/test_ruletile.gd` la comprobación de D4: evaluar las reglas sobre las 506 celdas fijas de `Platforms` y comparar con el sprite que Unity guardó en `m_TileSpriteArray` para cada celda; verificar que coinciden las 506

## 3. Prefabs (D1, D5)

- [x] 3.1 Volcar con `dump_asset.py` y construir en `scenes/prefabs/` las escenas de `Rock`, `Terrain`, `Door`, las 8 decoraciones de `Decorators/`, `Daemon`, `Saint`, `Gargoyle`, `Player` (con `ColorController` desactivado), `LevelNumberSelect` y `Selector`: sprites con su pivote, `AnimationPlayer` con su librería y el estado por defecto del controlador, colisiones, capas y cuerpos (congelados si son dinámicos, D1) y sin scripts de comportamiento; verificar con `validate_resources.gd` y con una prueba que instancia cada uno y comprueba sprite, animación en curso, forma y capa contra el volcado
- [x] 3.2 Construir los 10 telones de `Prefabs/Transitions/` y verificar igual que en 3.1
- [x] 3.3 Construir `LuzInfernal` y `LuzCelestial` como `PointLight2D` (D5) con su textura, color, energía, radio y máscara de capas; verificar con `validate_resources.gd`

## 4. Escena `Main` y scripts de apoyo (D1, D7, D8, D9)

- [x] 4.1 Crear `scripts/SceneManager.gd` (`LoadScene` con desvío a `Arranque`) y el script provisional de `Arranque` (bloque `#if UNITY_EDITOR`, `--pantalla=selector|editor`); verificar con una prueba que `LoadScene("Title")` carga `Arranque` y avisa, y que `Arranque` pone `currentGameState` según el argumento
- [x] 4.2 Crear `scenes/Main.tscn` con la jerarquía y los nombres de `.port/tmp/Main.txt`: cámara (`Camera2D`, zoom 2,5, con `FPSLimitter`), `Lightning`, el grid de 2.1, `InGameCanvas` y `KeyControlCanvas` (D8, con `UITextI18n`), `LevelCompletedText` oculto, `CurtainsManager`, `UIManager`, `GameInputManager`, `EscapeGotoTitle`, `CursorVisibility` y las instancias `Player` y `CoPlayer` (este con `ColorController` activo y su override de posición); grupos en lugar de tags; los nodos del editor solo como marcadores vacíos; verificar con una prueba que comprueba nombres, grupos y posiciones de cada nodo contra el volcado
- [x] 4.3 Portar `GameInputManager.cs` entero salvo `ProcessTouchInputs` (D7) y añadir a `tests/test_ejes.gd` o a una prueba nueva los casos de teclas por pantalla (en el selector `Return` y `KeypadEnter` dan `keyEnter`; `X`/`Z` solo en depuración; `G` solo en arcade o depuración) y de limpieza en `_physics_process`; verificar que pasa
- [x] 4.4 Portar `CurtainsManager.cs` con sus 5 pares de prefabs y `initialize`/`openCurtainsCR`/`closeCurtainsCR` como funciones `await` (D6); crear `tests/test_telon.gd` con tiempo simulado: se elige un par al azar y se guarda en `GameManager.curtainIndex`, se abre el mismo par tras 0,5 s cerrado, posiciones finales ±10 y ±35 de la cámara, velocidad 40 u/s y sonidos de cierre y apertura; verificar que pasa
- [x] 4.5 Portar `UIManager.cs` (solo PC), `EscapeGotoTitle.cs`, `ColorController.cs`, `FPS.cs` y `UITextI18n.cs`; añadir pruebas del panel de teclas por pantalla y de `Espacio`, de la tecla `G`, del elemento de menú y del bloqueo de 1,5 s de `Escape`, del tinte amarillo y de que `FPS` solo se ve en depuración; verificar que pasan

## 5. `LevelManager` en la escena (D3, D6, D10)

- [x] 5.1 Añadir a `LevelDTO.gd` las listas de instancias del original y a `LevelManager.gd` `instance`, `Awake` (`findAndLoadReferencedGameObjects`, `buscaPorTag`, `buscaOpcionalPorTag`, `showPCControlsInfo`), `levelStatusArray` y el resto de campos que no son del arcade, en el mismo orden; verificar que las pruebas de `formato-niveles` siguen pasando y que `<GD> --headless --path <G> --quit-after 120` no da errores
- [x] 5.2 Portar `dibujaNivel`, `celdaAMundo`, `pintaTiles` (vía `RuleTile.gd`), `instanciaElementos`, `colocaPersonaje` y `clearLevel` con `destruyeInstancias` y `vaciaLista`; crear `tests/test_dibujo_nivel.gd`, que instancia `Main`, con los escenarios de `level-display` (posiciones de los niveles 1 y 200, fondo bajo los elementos, orden de creación, co-jugador fuera e inactivo, del 200 al 1 sin restos, columna 14 que se queda); verificar que pasa
- [x] 5.3 Completar `cargaNivelDesdeCsv` (D10) y portar `actualizaTextoDemons`, `actualizaTextoEstado`, `cargaYDibujaNivel`, `cargaYDibujaNivelFromEditor`, `siguienteNivel` y `nivelesCompletadosEnMemoria` (sin la rama del arcade, que llega con `elementos-de-nivel`), `nivelAnterior` y `siguienteNivelNoCompletado`; añadir al test los escenarios de inicio de nivel con textos en castellano e inglés, siguiente, anterior y siguiente sin completar, `Ending10`/`Ending10Free` pedidos a `SceneManager` y el último nivel cargado de `level-format`; verificar que pasa y que `tests/test_formato_niveles.gd` sigue pasando
- [x] 5.4 Portar `Start` (con el bloque `#if UNITY_EDITOR` de D9) y `Update` (textos cada 4 fotogramas y `keyExit` en el editor); añadir al test la cámara por pantalla al entrar, la carga del progreso, la música de juego solo en partida y la visibilidad de los textos por pantalla; verificar que pasa

## 6. Selector de niveles

- [x] 6.1 Portar `dibujaSelectorDeNiveles`, `dibujaRecuadrosNiveles`, `getPosicionCursor` y `posicionaCursor`; crear `tests/test_selector.gd` con la rejilla (recuadros 1, 4, 5 y 6 en sus celdas, plataforma alrededor, fondo verde de los resueltos, 50 recuadros en la versión gratuita y 200 en la de pago); verificar que pasa
- [x] 6.2 Portar `ProcessSelectorMovement` y `moveCursorCR`; añadir al test con entrada simulada los bordes, las filas de 4, la flecha mantenida, el bloqueo durante el desplazamiento, la llegada en 0,2 s, la velocidad doble desde un múltiplo de 4, la cámara que sigue al cursor, el sonido de menú también en el borde y los bloqueos de 1 s de `Enter` y `Q`; verificar que pasa

## 7. Transiciones

- [x] 7.1 Portar `ExitToTitle`, `enterLevelCurtains`, `openCurtainsFromTitle`, `closeCurtainsAndExit`, `nextLevelCR`, `enterLevelFromSelectorCR`, `enterEditorFromLevelCR` y `enterLevelFromEditorCR` (D6); añadir en `tests/test_transiciones.gd` (prueba nueva: `test_telon.gd` usa una escena sintética sin Main) con tiempo simulado la espera de 0,5 s o 2 s, que textos y ayuda se ocultan con el telón en marcha y vuelven al abrirse, el cambio de cámara y de música en cada transición, y la salida al título con `currentLevel`, `loadSceneFromGame` y el elemento de menú; verificar que pasa

## 8. Cierre

- [x] 8.1 Ejecutar todas las pruebas headless y `<GD> --headless --path <G> --quit-after 120`, y con el MCP de Godot ejecutar `Main` en partida y en el selector; verificar código de salida 0, ningún error en la salida y que el MCP devuelve la salida sin errores
- [x] 8.2 Crear `tests/test_capturas_main.gd` (con ventana) que guarda capturas de los niveles 1, 2, 100 y 200, del selector en el nivel 1 y en el 50, y del panel de teclas en partida y en el selector en `user://capturas_main/`; pedir al usuario que las compare con la versión Unity y anotar en `.port/notas.md` las diferencias que señale y cómo se resolvieron (luces incluidas, D5); verificar que el usuario da su visto bueno
- [x] 8.3 Anotar en `.port/notas.md` lo provisional de `Arranque` y `SceneManager` (D9) y la discrepancia de la ayuda de controles; marcar en `.port/inventario/port-checklist.md` `Main.unity` y `LevelManager.cs` como parciales y como portados los prefabs y scripts de este cambio (`CurtainsManager`, `GameInputManager`, `UIManager`, `EscapeGotoTitle`, `ColorController`, `FPS`, `UITextI18n`); hacer commit

## Workflow follow-up

- Revisar con el usuario y archivar el cambio (`openspec archive main-escena-y-niveles`).
- Siguiente cambio previsto: `movimiento-jugador`.
