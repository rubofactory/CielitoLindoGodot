# Proposal

## Why

El modo historia ya se juega entero dentro de `Main`, pero el juego todavía no arranca como el original. Lo abre la escena provisional `Arranque`, que entra directamente en `Main`, y salir al título vuelve a abrir `Main`, porque `Title` no existe. Este cambio porta las pantallas que rodean a la partida: logo, título, opciones, idioma, borrar progreso, créditos e introducción. Con él, el juego se recorre como en Unity desde que se abre hasta que se empieza a jugar, y se puede volver al título y cerrar el juego.

## What Changes

- **Logo (`Logo.unity`, `LogoMaskFade`).** Fundido de la máscara negra con el sonido del logo y paso al título. `Logo` pasa a ser la escena principal del proyecto.
- **Título (`Title.unity`).** Menú con empezar o continuar (`LevelNumber`), seleccionar nivel, modo arcade, editor de niveles, opciones e info. Lleva el latido de la opción activa (`MenuItemPCBehaviour`) y los textos traducidos (`MenuItemI18n`). En la versión Lite se oculta el editor (`DisableInLiteVersion`) y se muestra el rótulo "Lite" (`FreeBannerBehaviour`). La música del título suena con `PlayAudioForScene`, el telón se abre al venir de la partida con `OpenCourtainsOnSceneLoad` y `Escape` cierra el juego con `ApplicationQUIT`.
- **Navegación de menús (`MenuItemRoll`).** Es el singleton que sobrevive a los cambios de escena y lleva la máquina de estados de todos los menús. Se mueve con flechas o ejes, `Enter` o el botón principal activa la opción y hay una espera de 0,25 s entre acciones. Incluye la tecla `D` en el título (modo de depuración). Los saltos de la opción del editor en la versión Lite también son parte del original y se portan.
- **Opciones (`Options.unity`).** Idioma, resolución, borrar progreso y volver. La resolución (`ResolutionSettings`, `ResolutionMenuItemText`) recorre las escalas 1, 0,75, 0,5 y 0,375 de la resolución del escritorio, se guarda como preferencia `ResolutionScaleIndex` y se aplica al arrancar.
- **Idioma (`Language.unity`, `LanguageSelectionListener`).** Castellano, portugués, italiano, francés, inglés y volver, con la misma rejilla de navegación del original. Elegir un idioma lo guarda, recarga los textos y vuelve al título.
- **Borrar progreso (`DeleteProgress.unity`, `BorrarProgresoListener`).** Confirmación Sí/No, con izquierda y derecha. Sí borra el progreso de niveles y vuelve al título; No vuelve a Opciones.
- **Créditos (`InfoScrolled.unity`, `RollingText`, `PlayAudioForInfoScene`).** Textos que suben en bucle, personajes animados de adorno y su música. `Enter` o `Escape` vuelven al título.
- **Introducción (`Intro10`, `Intro20`, `Intro30`, `HistoryModeInput`, `StoryTextI18n`).** Tres pantallas con imagen y texto que aparece letra a letra. `Enter` pasa a la siguiente y, tras la tercera, empieza el nivel 1. `Escape` vuelve al título.
- **Piezas comunes.** Se portan `EscapeGotoScene` y el fondo `FondoCalaveras.prefab`. También `BotonCargarEscena`, `DebugMode` y la pulsación con el ratón de las opciones de menú, siempre que el original tenga el collider activo.
- **Retirada de lo provisional.** Se borran `Arranque.tscn` y `Arranque.gd`. `SceneManager` deja de desviar a `Arranque`: una escena aún no portada (finales, game over) lleva al título con un aviso. Las pruebas que dependían de `Arranque` pasan a abrir `Main` directamente.

Queda fuera, para cambios posteriores:
- los finales (`Ending10`, `Ending10Free`, `EndingArcadeMode`) y `GameOver`, que llegan con el modo arcade y el final del modo historia;
- el comportamiento del modo arcade dentro de `Main`. La opción "Modo arcade" del título se porta igual que en el original: fija `arcadeMode` y entra en `Main`, que hoy lo trata como hasta ahora;
- la interfaz del editor de niveles. La opción del título entra en `Main` en el estado de editor, como ahora con `--pantalla=editor`.

No se porta `Info.unity`: ningún script ni escena la carga, porque la opción Info del título abre `InfoScrolled`.

## Capabilities

### New Capabilities
- `menus-navigation`: recorrido del jugador por las pantallas fuera de la partida (logo, título, opciones, idioma, resolución, borrar progreso, créditos e introducción), navegación con teclado y tiempos de cada transición.

### Modified Capabilities
- `display`: se añade la escala de resolución elegible en Opciones, que se guarda y se aplica al arrancar.

`level-gameplay` ya dice que `Escape` y `Q` vuelven al título con la opción de la que se vino, así que no cambia; hasta ahora el port lo cumplía solo a medias, con el desvío a `Arranque`. Lo que pasa al llegar al título (abrir el telón y seleccionar la opción) se describe en `menus-navigation`.

## Impact

- Escenas nuevas en `scenes/`: `Logo`, `Title`, `Options`, `Language`, `DeleteProgress`, `InfoScrolled`, `Intro10`, `Intro20` e `Intro30`, más el prefab `FondoCalaveras`. Las genera un script de `tools/` a partir del volcado de Unity, como `Main`.
- Scripts nuevos en `scripts/`, uno por cada `.cs` portado. `MenuItemRoll` es un nodo de `Title` que sobrevive a los cambios de escena, como `CurtainsManager`.
- `project.godot`: `run/main_scene` cambia a `res://scenes/Logo.tscn`.
- `SceneManager.gd` y `.port/notas.md`. `GameManager.gd` ya tiene todos los estados, elementos de menú y banderas que hacen falta (`currentMenuItem`, `loadSceneFromGame`, `debugMode`, `gameLicense`).
- Se borran `Arranque.tscn` y `Arranque.gd`. Hay que adaptar `test_escenas`, `test_cambio_nivel`, `test_selector`, `test_transiciones`, `test_dibujo_nivel` y `test_victoria`.
- Se pierde el atajo `--pantalla=selector|editor|partida`; el diseño decide si se conserva y cómo.
