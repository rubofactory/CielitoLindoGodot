# Design

## Context

La motivación está en `proposal.md` y el comportamiento en las specs del cambio (`arcade-mode`, `level-gameplay` y `menus-navigation`). Lo que ya hay en el port:

- `Main.tscn` ya tiene la interfaz del arcade (`TimerText`, `AddedTimeText`, `ThunderImage` y `NumberOfThundersText`, con sus `AnimationPlayer` y librerías `TimerText_lib` y `NumberOfThundersText_lib`). `LevelManager.gd` la busca por grupo y calcula `arcadeUIDisponible`.
- `LevelManager.gd`, `PlayerMovementCR.gd` y `evaluaEstado` ya tienen las llamadas del original a `startTimer`, `stopTimer`, `extendTime`, `penaltyInReloadTime`, `numberOfThundersSetNumber`, `animateNumberOfThunders` y `GodGoku`. Están protegidas con `has_method`, porque esas funciones aún no existen.
- `GameManager.gd` tiene los contadores (`arcadeModeLevelsCounter`, `arcadeModeDaemonsCounter`, `arcadeModeThundersAvailable`, `numberOfLevelsToObtainThunder`), `gameOver` y los elementos de menú `ArcadeMode` y `ArcadeMode_Back`. `MenuItemRoll.gd` ya atiende `ArcadeMode_Back`.
- `AudioManager.gd` ya tiene `SetLevelMusicPitch`, `PlayGameOverMusic`, `PlayGameOverClip`, `PlayArcadeModeEnding`, `PlayGodGoku`, `PlayLevelUp` y `PlayPenaltyOnTimeClip`.
- `GameInputManager.gd` ya calcula `keyComboGodGoku` (`G` en arcade o en depuración y, fuera del arcade, el combo abajo + arriba + `C`). `UIManager.gd` ya muestra la tecla `G` según los truenos.
- `HistoryModeInput`, `StoryTextI18n`, `EscapeGotoScene`, `MenuItemPCBehaviour`, `MenuItemI18n`, `OpenCourtainsOnSceneLoad` y `FondoCalaveras` ya están portados y los usan las escenas de menú.
- `SceneManager.LoadScene` desvía al título las cuatro escenas que faltan (D6 de `menus`).
- El sprite de GodGoku (`assets/Sprites/GodGoku/goku_god_en_nube0001.png`) y su audio ya están importados. El prefab no: `construir_main.gd` se salta `godGoku`, `godGokuKillDistance` y `globalLight`.

Las cuatro escenas nuevas son sencillas. `Ending10` y `Ending10Free` son como `Intro10`: imagen `Intro10_lite.png`, lienzo con `StoryText` (`StoryTextI18n` con otra clave) y `HistoryModeInput` hacia `Title`; solo se diferencian en la clave del texto. `GameOver` y `EndingArcadeMode` tienen cuatro `TextMesh` (rótulo, niveles, demonios y "Volver"), un santo y un demonio con su `Animator`, `UpdateCounters`, `EscapeGotoScene`, el fondo de calaveras y un objeto con la música y `OpenCourtainsOnSceneLoad`. Solo se diferencian en el rótulo, en la altura del santo y del demonio y en el script de música.

## Goals / Non-Goals

**Goals:**
- Portar la sección "Modo arcade" de `LevelManager.cs` y `GodGoku` línea a línea, con los mismos tiempos, valores y orden de llamadas.
- Generar las cuatro escenas con el generador de menús, sin editarlas a mano.
- Quitar todos los `has_method` que protegían llamadas a funciones que este cambio crea.

**Non-Goals:**
- No se cambia el ajuste de juego del original: los rótulos `+ 30` y `- 10` no coinciden con los 31 y 9 s reales, y se mantiene así.
- No se porta la `Global Light 2D` como luz: solo su parpadeo durante el GodGoku (D3).
- No se porta el botón táctil de los finales ni el `EventSystem`.

## Decisions

### D1. `Invoke`/`CancelInvoke` del temporizador con un `Timer` propio de `LevelManager`

`updateTimer` se programa con `Invoke(nameof(updateTimer), 1f)` y se cancela con `CancelInvoke`. `Invocacion.invoca` no se puede cancelar, porque crea un `Timer` anónimo. `LevelManager` tendrá un `Timer` hijo de un solo disparo y 1 s: `startTimer` hace `stop()` y `start()`, y `stopTimer` hace `stop()`. Así se conserva que solo haya una llamada pendiente y que `startTimer` reinicie el segundo en curso, como `stopTimer` más `Invoke`.

Alternativa descartada: un acumulador en `_process`. Cambia cuándo cae cada tic respecto al original y obliga a llevar a mano el estado de "pendiente".

### D2. `StartCoroutine`/`StopCoroutine` con funciones `async` y un contador de generación

`showAddedTime`, `fadeText`, `animateNumberOfThunders`, `gameOver`, `moveGodGoku` y `godGokuSweepCR` pasan a funciones con `await`, como en los cambios anteriores. Para `StopCoroutine(coroutine)` y `StopCoroutine(subCoroutine)`, cada rótulo de tiempo lleva un número de generación: al empezar uno nuevo se incrementa, y el anterior lo comprueba tras cada `await` y termina si ya no es el vigente. Es el mismo patrón que `StoryTextI18n`. Las esperas se hacen con `process_frame` y `Time`/delta como hasta ahora, para que `--fixed-fps 50` las haga deterministas en las pruebas.

### D3. Parpadeo de la luz global con un `CanvasModulate`

En Unity, `moveGodGoku` cambia en cada fotograma la intensidad de la `Global Light 2D` a un valor al azar entre 0 y 1,5 y al final la vuelve a 1. En Godot, el equivalente de la luz ambiente 2D es `CanvasModulate`: las `PointLight2D` (`LuzInfernal`, `LuzCelestial`) se suman encima, como en URP. `Main` tendrá un `CanvasModulate` blanco, que con intensidad 1 se ve igual que ahora. `GodGoku` le pondrá el gris `Color(v, v, v)` en cada fotograma y lo devolverá a blanco al terminar.

- En el original, GodGoku, su estela y las cortinas usan el material Unlit y no les afecta la luz. GodGoku y la estela irán en un `CanvasLayer` con `follow_viewport_enabled`, que no recibe el `CanvasModulate`, y con un orden de dibujo que se comprobará en las capturas. Las cortinas están fuera de pantalla durante la partida, así que se aceptan dentro.
- La interfaz está en sus `CanvasLayer` y tampoco le afecta, igual que en Unity.
- Hay que comprobar con una captura que en GL Compatibility un `CanvasModulate` por encima de 1 aclara la imagen. Si se satura o se recorta a 1, se anota la diferencia en `.port/notas.md`.

Alternativa descartada: poner `modulate` a la raíz de los nodos con luz. Habría que mantener a mano la lista de nodos Lit, y `modulate` también afecta a la luz recibida de otra manera.

### D4. Estela de GodGoku: `TrailRenderer` a `Line2D` con un script de rastro

Lo indica la guía de la skill: un `Line2D` con `top_level` añade la posición del hijo `Trail` en cada fotograma y quita los puntos de más de `m_Time` = 1 s. El ancho sale de `widthCurve` (0,4128 constante) × `widthMultiplier`, y el degradado de `colorGradient`, leídos del volcado del prefab. `estela.enabled = false` oculta el rastro y borra sus puntos, para que al volver a la derecha no se dibuje el recorrido. El script se llama `EstelaUnity.gd` (`TrailRenderer`), en la línea de `ParticulasUnity` y `TextMeshUnity`.

### D5. Escenas nuevas con `construir_menus.gd` y `GodGoku` con `construir_main.gd`

- `Ending10` y `Ending10Free` usan la misma rama que las intros, con su imagen, el lienzo de `StoryText` y `HistoryModeInput`.
- `GameOver` y `EndingArcadeMode` reutilizan los `TextMesh`, `MenuItemPCBehaviour`, `EscapeGotoScene`, `FondoCalaveras` y los personajes animados de `InfoScrolled`. Se añaden `UpdateCounters`, `PlayAudioForGameOverScene` y `PlayAudioForArcadeModeEndingScene`, cada uno como un nodo hijo con su script (D3 de `menus`). El color de fondo de la cámara es el del volcado: rojo en `GameOver`.
- Los volcados se generan con `dump_asset.py` en `.port/tmp/`, como los demás.
- `construir_main.gd` deja de saltarse `godGoku` y `godGokuKillDistance`, y crea el nodo `GodGoku` (D3 y D4) en la posición del volcado (44,8, 12,8). `globalLight` pasa a ser el `CanvasModulate` de D3.

### D6. `SceneManager` sin desvío

Con estas cuatro escenas ya están todas las que carga el juego, así que se borra el desvío de D6 de `menus`. Una escena que no existe da error al cargarla, como cualquier otro recurso que falta. `test_escenas.gd` deja de comprobar el desvío y comprueba que `Ending10` se abre.

### D7. Pruebas

- `test_arcade.gd` (sin ventana, `--fixed-fps 50`): arranque con 30 s y 3 truenos; tic de 1 s y formato `m:ss`; +31 s y rótulo verde al completar un nivel; −9 s sin bajar de 0 y rótulo rojo al reiniciar; aviso de pánico y salida del aviso; trueno cada 10 niveles; game over a los 0 s con la carga de `GameOver` tras 2 s y el telón; `EndingArcadeMode` desde el último nivel; y que el progreso no cambia. Los sonidos se comprueban con los espías de `AyudaPruebas`.
- `test_godgoku.gd` (sin ventana): lanzamiento con `G` y con el combo, gasto de truenos, espera de 4,5 s, cruce en 3,75 s, golpe a los NPC por distancia, reintento de gárgolas, fin del barrido al cambiar de nivel y luz devuelta a 1.
- `test_finales.gd` (sin ventana): las cuatro escenas cargan con sus textos traducidos y sus contadores, y `Enter` y `Escape` llevan al título con la opción correcta y con la espera del original.
- Capturas con ventana de las cuatro escenas y del GodGoku en mitad del cruce, en `test_capturas_menus.gd` y `test_capturas_main.gd`. Se comparan con capturas del original hechas con el MCP de Unity (solo Play y capturas, sin guardar nada).

## Risks / Trade-offs

- [El tic del temporizador depende de `Timer`, que cuenta en tiempo de proceso] → Es el mismo reloj que `Time.deltaTime` en Unity; las pruebas lo fijan con `--fixed-fps 50`.
- [`CanvasModulate` > 1 puede no aclarar igual que la intensidad 1,5 de URP] → Se comprueba en captura (D3); si hay diferencia, se anota y se pregunta al usuario si se acepta.
- [El orden de dibujo de GodGoku en su `CanvasLayer` puede no coincidir con el del original] → Se compara con una captura de Unity en mitad del cruce.
- [Los `Animator` del santo y del demonio de `GameOver` usan los mismos controladores que los NPC de `Main`, con otros estados iniciales] → Se reutilizan las librerías ya convertidas y se comprueba en captura que reproducen la animación de reposo.

## Migration Plan

No hay datos que migrar: el arcade no guarda nada. Las escenas se regeneran con los generadores, y para volver atrás basta con revertir el cambio.
