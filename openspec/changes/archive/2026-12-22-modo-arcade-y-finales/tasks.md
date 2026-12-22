# Tasks

Notas:
- `<U>` = `D:\Dev\Unity\Unity Projects\CielitoLindo27PC` (solo lectura), `<G>` = este proyecto, `<GD>` = `D:\Dev\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe`.
- Las pruebas headless se ejecutan con `<GD> --headless --path <G> --fixed-fps 50 --script res://tests/<prueba>.gd` y deben salir con código 0, sin errores ni avisos de recursos sin liberar.
- Las pruebas usan su propia carpeta de datos y sus propias preferencias (`AyudaPruebas.carpetaDeDatos` y `AyudaPruebas.preferenciasDePrueba`), para no tocar el progreso ni las preferencias del jugador.
- Cada prueba nueva se comprueba con mutaciones del código que vigila (cambiar una constante o quitar una condición debe hacerla fallar), restaurando después el fichero.

## 1. Volcados

- [x] 1.1 Volcar en JSON con `dump_asset.py --json` `Ending10`, `Ending10Free`, `GameOver`, `EndingArcadeMode` y `Prefabs/GodGoku.prefab` a `.port/tmp/`, y volver a volcar `Main` si hace falta el campo `godGoku`. Verificar que existen los ficheros y que se leen con `JSON.parse_string`

## 2. Temporizador del arcade (D1, D2)

- [x] 2.1 Portar a `LevelManager.gd` la sección "Modo arcade" de `LevelManager.cs` sin truenos ni game over: `currentTimeInSeconds` (30), `timeExtension` (31), `penaltyTimeInReload` (9), `panicThreshold` (10), `textosTemporizador`, `muestraUIArcade`, `paraAnimacionTimer`, `startTimer` y `stopTimer` con un `Timer` propio (D1), `extendTime`, `penaltyInReloadTime`, `showAddedTime` y `fadeText` con generación (D2), `updateTimer` y `writeTimer`. Verificar que `Main` carga sin errores en modo historia y en arcade con `validate_resources.gd` y `test_main_escena`
- [x] 2.2 Quitar los `has_method` de `LevelManager.gd` y `PlayerMovementCR.gd` para las funciones de 2.1 y llamarlas directamente. Verificar con `grep -n has_method scripts/LevelManager.gd scripts/PlayerMovementCR.gd` que solo quedan los de grupos posteriores, y que pasan `test_movimiento_jugador`, `test_victoria` y `test_cambio_nivel`
- [x] 2.3 Crear `tests/test_arcade.gd`:
  - arranque en el nivel 1 con `0:30` y la interfaz visible, y la interfaz oculta en modo historia;
  - tic de 1 s y formato `m:ss` (`1:15`, `0:05`);
  - +31 s, rótulo `+ 30` verde que se desvanece en 2,5 s y `PlayLevelUp` al completar un nivel, con el temporizador parado durante la transición;
  - −9 s sin bajar de 0, rótulo `- 10` rojo en 2 s y `PlayPenaltyOnTimeClip` al reiniciar;
  - un rótulo nuevo corta el anterior;
  - pánico a 10 s (tono 1,1 y latido) y salida del pánico;
  - el progreso guardado y el nivel del modo historia no cambian.

  Verificar que pasa y que las mutaciones se detectan

## 3. Truenos, game over y fin del arcade (D2)

- [x] 3.1 Portar `numberOfThundersSetNumber`, `animateNumberOfThunders`, `gameOver` y `cargaEscenaFinArcade`, junto con la llamada a `gameOver` de `updateTimer` y la rama arcade de `siguienteNivel` hacia `EndingArcadeMode`. Quitar sus `has_method`. Ampliar `test_arcade.gd`:
  - 3 truenos al empezar y uno más cada 10 niveles, con `x4` en verde y latido durante 2 s tras 0,75 s;
  - a los 0 s, el jugador sin control, `PlayGameOverClip`, tono 1 y, 2 s después, el telón y `GameOver` con `InCredits` y `ArcadeMode_Back`;
  - un demonio que cae tras el game over no cuenta;
  - el último nivel lleva a `EndingArcadeMode`, con `nivelMax` de pago y Lite.

  Verificar que pasa y que las mutaciones se detectan

## 4. GodGoku (D3, D4, D5)

- [x] 4.1 Crear `scripts/EstelaUnity.gd` (`TrailRenderer` → `Line2D`, D4) y generar el nodo `GodGoku` de `Main` con `construir_main.gd`: sprite, estela con el ancho y el degradado del volcado, posición (44,8, 12,8) en un `CanvasLayer` que sigue a la cámara, y el `CanvasModulate` blanco de la luz global (D3). Regenerar `Main.tscn` y verificar con `git diff` (sin UID) que solo se añaden esos nodos, y que pasan `validate_resources.gd`, `test_main_escena` y `test_capturas_main`
- [x] 4.2 Portar `GodGoku`, `moveGodGoku` (con el parpadeo del `CanvasModulate`), `godGokuSweepCR`, `addPendientes` y `godGokuKillDistance` (4), y quitar el `has_method` de `PlayerMovementCR.gd`. Crear `tests/test_godgoku.gd`:
  - `G` en arcade gasta un trueno; sin truenos no se lanza, salvo en depuración;
  - el combo abajo + arriba + `C` fuera del arcade;
  - espera de 4,5 s entre lanzamientos;
  - `PlayMenuClip` y `PlayGodGoku`;
  - cruce de +30 a −30 respecto a la cámara a 16 u/s (unos 3,75 s), luz al azar entre 0 y 1,5 durante el cruce y blanca al final, y vuelta a la derecha sin estela 1 s después;
  - golpe hacia la izquierda por distancia (4) a demonios, gárgolas y santos, reintento de la gárgola que lo rechaza y fin del barrido al recargar el nivel;
  - en arcade, los demonios golpeados suman al contador y pueden completar el nivel.

  Verificar que pasa y que las mutaciones se detectan
- [x] 4.3 Añadir a `test_capturas_main.gd` una captura del GodGoku en mitad del cruce, con la luz fijada a 1 y a 1,5. Comprobar que en GL Compatibility un `CanvasModulate` mayor que 1 aclara la imagen; si no, anotar la diferencia en `.port/notas.md` (D3). Verificar que la prueba pasa y que se generan las capturas

## 5. Pantallas finales (D5, D6)

- [x] 5.1 Generar `scenes/Ending10.tscn` y `scenes/Ending10Free.tscn` con `construir_menus.gd`, por la misma rama que las intros: imagen `Intro10_lite`, `StoryText` con su clave y `HistoryModeInput` hacia `Title`, sin botón táctil. Crear `tests/test_finales.gd`:
  - texto letra a letra con la clave de cada versión, empezando a 1 s y a 0,07 s por letra;
  - `Enter` carga `Title` con `InTitle` a los 0,5 s, una sola vez;
  - `Escape` no hace nada.

  Verificar que pasa
- [x] 5.2 Portar `UpdateCounters.cs`, `PlayAudioForGameOverScene.cs` y `PlayAudioForArcadeModeEndingScene.cs` a `scripts/`, y generar `scenes/GameOver.tscn` y `scenes/EndingArcadeMode.tscn`: cámara con su color de fondo, los cuatro textos, el santo y el demonio animados, `FondoCalaveras`, `EscapeGotoScene` y el nodo de música con `OpenCourtainsOnSceneLoad`. Ampliar `test_finales.gd`:
  - contadores "Niveles completados: N" y "Daemons: N" en castellano y en inglés;
  - la música de cada escena y el telón que se abre;
  - `- Volver -` latiendo;
  - `Enter` con `PlayMenuClip` y `Title` a los 0,25 s con `ArcadeMode`, y `Escape` al momento con `ArcadeMode`.

  Verificar que pasa
- [x] 5.3 Borrar el desvío de `SceneManager` (D6) y adaptar `test_escenas.gd` para que compruebe que `Ending10` se abre. Añadir a `test_victoria.gd` que completar el último nivel con todo resuelto abre `Ending10` en la versión de pago y `Ending10Free` en la Lite. Verificar que pasan y que `grep -n "no portad" scripts/SceneManager.gd` no encuentra nada
- [x] 5.4 Añadir las cuatro escenas a `test_capturas_menus.gd`, en castellano y en inglés, con los contadores fijados. Verificar que pasa y que se generan las capturas

## 6. Verificación frente al original

- [x] 6.1 Tomar con el MCP de Unity (solo Play y capturas, sin guardar) capturas de las cuatro escenas y del GodGoku en mitad del cruce, a los mismos segundos que las de Godot. Montar la comparación en `user://comparacion_unity/`, corregir las diferencias visibles y verificar que el usuario la revisa
- [x] 6.2 Recorrido con ventana junto con el usuario: entrar en el arcade, completar un nivel, reiniciar, lanzar el GodGoku con `G`, dejar que se acabe el tiempo, volver al título desde `GameOver` con `Enter` y con `Escape`, y llegar a `Ending10` completando el último nivel. Para eso, antes se hace una copia del progreso del usuario y se escribe uno con todos los niveles resueltos y el último como nivel actual; al terminar se restaura la copia. Verificar que no hay errores en la salida y que el usuario lo da por bueno frente a la versión Unity
- [x] 6.3 Actualizar `.port/notas.md`: temporizador con `Timer` propio, generación de los rótulos, `CanvasModulate` como luz global, `EstelaUnity` y fin del desvío de `SceneManager`. Quitar de `LevelManager.gd` y `construir_main.gd` los comentarios que decían que el arcade y GodGoku llegaban en otro cambio. Ejecutar todas las pruebas de `tests/` y verificar que pasan

## Workflow follow-up

- Archivar el cambio con `openspec archive modo-arcade-y-finales` cuando el usuario haya revisado las capturas y el recorrido, y crear la spec principal `arcade-mode` y los requisitos nuevos de `level-gameplay` y `menus-navigation`.
