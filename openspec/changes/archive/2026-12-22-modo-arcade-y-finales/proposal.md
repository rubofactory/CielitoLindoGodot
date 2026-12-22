# Proposal

## Why

El juego ya se recorre como el original desde el logo hasta la partida, pero las dos maneras de terminarla siguen sin portar. Al completar todos los niveles del modo historia, `SceneManager` desvía al título porque `Ending10` y `Ending10Free` no existen. La opción "Modo arcade" del título entra en `Main` con `arcadeMode` activado, pero `Main` no tiene temporizador, truenos ni fin de partida, y `GameOver` y `EndingArcadeMode` tampoco existen. Además, el GodGoku de la tecla `G` (o del combo fuera del arcade) no hace nada, porque `LevelManager` aún no tiene `GodGoku`. Este cambio porta todo eso, y con él solo quedan el editor de niveles visual, la versión Lite y la exportación.

## What Changes

- **Finales del modo historia (`Ending10.unity`, `Ending10Free.unity`).** Pantallas como las de la introducción: imagen, texto traducido que aparece letra a letra (`StoryTextI18n`) y `Enter` o el botón principal para volver al título (`HistoryModeInput`). Se generan con `tools/construir_menus.gd`, como las intros. El botón táctil NEXT_SCENE no se porta.
- **Temporizador del modo arcade (`LevelManager`, sección "Modo arcade").** Empieza en 30 s y se muestra como `m:ss`. Al completar un nivel suma 31 s, con el rótulo verde "+ 30". Al recargar el nivel resta 9 s (sin bajar de 0), con el rótulo rojo "- 10" y su sonido. Con 10 s o menos, la música se acelera a 1,1 y el marcador late. Al llegar a 0 llega el game over. Se porta línea a línea: `startTimer`, `stopTimer`, `extendTime`, `penaltyInReloadTime`, `showAddedTime`, `fadeText`, `updateTimer`, `writeTimer`, `gameOver` y `cargaEscenaFinArcade`. Los ganchos que ya llaman a estas funciones (`PlayerMovementCR`, `evaluaEstado`, cambios de nivel) se conectan directamente, sin `has_method`.
- **Truenos y GodGoku.** En arcade se empieza con 3 truenos y se gana uno cada 10 niveles completados, con la animación verde del contador (`numberOfThundersSetNumber`, `animateNumberOfThunders`). `GodGoku` cruza la pantalla de derecha a izquierda con su estela, hace parpadear la luz global y golpea a demonios, gárgolas y santos a medida que pasa junto a ellos (`moveGodGoku`, `godGokuSweepCR`, `godGokuKillDistance` = 4). Se lanza con `G` en arcade (gasta un trueno) y en depuración, y con el combo abajo + arriba + `C` fuera del arcade. Se añade a `Main` el prefab `GodGoku` (sprite y `TrailRenderer` → `Line2D`).
- **Fin del arcade (`GameOver.unity`, `EndingArcadeMode.unity`).** Rótulo ("Game Over" o "¡Has terminado el juego en el modo arcade!"), niveles completados y demonios eliminados (`UpdateCounters`), un santo y un demonio animados de adorno y "- Volver -" con latido (`MenuItemPCBehaviour`, opción `ArcadeMode_Back`). `Enter` o `Escape` vuelven al título con la opción "Modo arcade". Cada una tiene su música (`PlayAudioForGameOverScene`, `PlayAudioForArcadeModeEndingScene`), y el telón se abre al cargarlas (`OpenCourtainsOnSceneLoad`). El arcade termina en `GameManager.nivelMax`, que ya tiene en cuenta la licencia.
- **Retirada del desvío provisional.** `SceneManager` deja de desviar al título las escenas no portadas: con este cambio están todas las que carga el juego.

Queda fuera, para cambios posteriores: la interfaz del editor de niveles (`EditorButton`, `EditorTileMap`, `LevelEditorBrush`), la versión Lite como build separado (`game-license`) y la exportación a Windows y Linux.

## Capabilities

### New Capabilities
- `arcade-mode`: partida contrarreloj del modo arcade, con temporizador, bonificación y penalización de tiempo, aviso de pánico, truenos, game over, fin del arcade, pantallas `GameOver` y `EndingArcadeMode` y vuelta al título.

### Modified Capabilities
- `level-gameplay`: se añade el GodGoku (cómo se lanza, qué hace y cuándo gasta un trueno), que hoy no tiene requisito.
- `menus-navigation`: se añaden las pantallas finales del modo historia (`Ending10`, `Ending10Free`) y su vuelta al título.

`level-gameplay` ya dice que completar el último nivel con todos resueltos abre `Ending10` o `Ending10Free`, así que ese requisito no cambia; hasta ahora el port lo cumplía solo hasta `SceneManager`, que desviaba al título. `level-format` ya dice que el modo arcade no guarda el progreso, y `game-state` ya fija los valores de `ArcadeMode` y `ArcadeMode_Back`.

## Impact

- Escenas nuevas en `scenes/`: `Ending10`, `Ending10Free`, `GameOver` y `EndingArcadeMode`, generadas con `tools/construir_menus.gd` desde sus volcados. `Main.tscn` gana el nodo `GodGoku`, generado con `tools/construir_main.gd` (y su prefab con `construir_prefabs_main.gd` si hace falta).
- Scripts nuevos: `UpdateCounters.gd`, `PlayAudioForGameOverScene.gd` y `PlayAudioForArcadeModeEndingScene.gd`. Cambian `LevelManager.gd` (sección del arcade y GodGoku), `PlayerMovementCR.gd` (llamadas directas), `SceneManager.gd` (sin desvío) y, si hace falta, `GameManager.gd`.
- La interfaz del arcade (`TimerText`, `AddedTimeText`, `ThunderImage`, `NumberOfThundersText` y sus animaciones) ya está en `Main`; las funciones de `AudioManager` que hacen falta ya existen.
- Pruebas nuevas del temporizador, los truenos, el GodGoku, el game over, el fin del arcade y los finales, más capturas de las cuatro escenas nuevas para compararlas con Unity. Hay que ajustar las pruebas que contaban con el desvío de `SceneManager`.
- `.port/notas.md`: decisiones del arcade, del GodGoku y del parpadeo de la luz global.
