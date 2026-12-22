# Design

## Context

Ver proposal.md (Why) y la spec `menus-navigation` de este cambio. Estado de partida:

- **Ya portado y reutilizable.**
  - Autoloads `GameManager` (todos los `GameState` y `MenuItem` y las banderas `currentMenuItem`, `loadSceneFromGame`, `debugMode` y `gameLicense`), `PersistenceManager`, `AudioManager` (`PlayLogo`, `PlayTitleMusic`, `PlayLevelEditorMusic` y `PlayMenuClip`), `UnityInput` (`GetKeyDown` y `GetAxis` con la suavidad de Unity), `FPSLimitter` y `CursorVisibility`.
  - `CurtainsManager` (singleton que sobrevive al cambio de escena), `I18n.LoadLanguage`, `PlayerPrefs` (ya conoce `Language`, `CurrentUserLevel` y `ResolutionScaleIndex`), `SceneManager.LoadScene` diferido y `LevelManager.ExitToTitle`.
- **Generador de escenas.** `tools/construir_main.gd` construye `Main.tscn` a partir del volcado JSON de `dump_asset.py`. Ya sabe traducir la cámara (zoom = 720 / (2 · orthographicSize · 16)), `TextMesh` (Node2D con la escala de Unity, Node2D "TextMesh" y `Label`), sprites, tags a grupos y objetos inactivos.
- **Volcados del original** (en este análisis):
  - `Logo` tiene cámara de tamaño ortográfico 5. Las demás escenas tienen 9.
  - Todas las escenas de menú llevan `FondoCalaveras` (escala 8, color con alfa 0,4745) y un `Branding` inactivo.
  - En `Title` los `BoxCollider2D` de las opciones están desactivados. En `Options`, `Language`, `DeleteProgress` e `InfoScrolled` están activos.
- **`MenuItemRoll.cs`** es una máquina de estados con un `switch` sobre `currentMenuItem`, filtrada por `currentGameState`, con la espera de 0,25 s. Se crea en `Title` y se conserva entre escenas (`DontDestroyOnLoad`). En `Logo` todavía no existe.
- **Curiosidades del original que se conservan:**
  - `leftMenuAction` usa `GetKey` (mantener) y no `GetKeyDown`.
  - En `Language`, castellano y volver no responden a izquierda ni derecha.
  - En `DeleteProgress`, arriba y abajo no hacen nada.

## Goals / Non-Goals

**Goals:**
- Tiempos, orden de acciones y estado final (`currentMenuItem`, `currentGameState`, `arcadeMode`) idénticos a los de Unity en cada transición.
- Escenas generadas desde el volcado, como `Main`, para que cambiarlas sea cambiar el generador.
- Retirar `Arranque` y dejar `SceneManager` sin desvíos a escenas provisionales.

**Non-Goals:**
- Finales, game over y el arcade dentro de `Main` (proposal.md).
- Controles táctiles (`TouchButton`, `IntroInputCanvas/Button(NEXT_SCENE)`), `EventSystem` y la `Global Light 2D`, como en `Main`.

## Decisions

### D1. Un generador para todas las escenas de menú, con utilidades compartidas con `Main`

`tools/construir_menus.gd` construye `Logo`, `Title`, `Options`, `Language`, `DeleteProgress`, `InfoScrolled`, `Intro10`, `Intro20` e `Intro30`, y el prefab `FondoCalaveras.tscn`, a partir de `.port/tmp/<Escena>.json`.

Las funciones de `construir_main.gd` que hacen falta también aquí (cámara, `TextMesh`, sprite, color, tags e inactivos) pasan a `tools/construccion_comun.gd`. Se vuelve a generar `Main.tscn` y se comprueba que sale idéntica, byte a byte salvo los UID.

*Alternativas:* copiar las funciones. Se descarta porque dos copias acaban divergiendo. Escribir los `.tscn` a mano se descarta porque son nueve escenas con muchas posiciones exactas.

Traducciones de componentes:
- Cada componente de script se convierte en un nodo hijo con el `.gd` del mismo nombre y sus campos serializados. Es el mismo criterio que `UITextI18n` en `Main`.
- `Text` de uGUI (el `StoryText` de las intros) pasa a `Label` en un `CanvasLayer` con `CanvasScaler.gd`, como el `KeyControlCanvas` de `Main`.
- `Animator` de los adornos de los créditos (`Player`, `Saint`, `Daemon` y `Logo`): `AnimationPlayer` con las librerías ya convertidas y su estado inicial.
- Las bandas negras de los créditos son sprites `Square` escalados.

### D2. `MenuItemRoll` es un nodo de `Title` que sobrevive a los cambios de escena

Se porta igual que `CurtainsManager`. El nodo `MenuItemRoll` de `Title` hace en su `_ready` lo mismo que el `Awake` del original:
- si ya hay una instancia, se destruye;
- si no, se registra en `instance` y se mueve a la raíz del árbol (`DontDestroyOnLoad`).

Así no existe durante el logo, igual que en Unity, y `Enter` en el logo no hace nada.

Su `_process` reproduce el `Update` línea a línea: misma espera, mismas condiciones, `PlayMenuClip` en cada rama, y `CargarEscena` y `BorraProgresoDeNivelesYCargaEscena` con temporizadores. Las corrutinas son métodos que esperan con `await` un temporizador del árbol. `initialtime` usa `GameManager.time`, igual que los bloqueos de `LevelManager`.

*Alternativa:* un autoload desactivado que `Title` activa la primera vez. Se descarta porque añade una pieza que el original no tiene; el patrón de `CurtainsManager` ya está probado en el port.

### D3. Las opciones son un `Node2D` con el `TextMesh` y un hijo por componente de script

- **`MenuItemPCBehaviour`** cambia la `scale` del `Node2D` raíz, como `transform.localScale` (la Z no existe y se ignora).
- **`MenuItemI18n` y `LevelNumber`** escriben en el `Label` en su `Start`, que se emula con una llamada diferida desde `_ready`, como en `Main`.
- **`ResolutionMenuItemText`** actualiza el `Label` en `_process` cuando cambia la resolución.
- **`DisableInLiteVersion`** oculta y desactiva la opción del editor.
- **`FreeBannerBehaviour`** oculta el rótulo "Lite" en la versión completa.

### D4. Pulsación con el ratón (`OnMouseDown`) solo donde el original tiene collider activo

`BotonCargarEscena`, `LanguageSelectionListener`, `BorrarProgresoListener`, `ResolutionMenuItemText` y `DebugMode` reciben `OnMouseDown`. El origen es un `Area2D` con el rectángulo del `BoxCollider2D`, que se crea solo si el collider está activo en el volcado. Así ninguna opción de `Title` responde al ratón, como en el original.

El cursor está capturado (`CursorVisibility`), igual que el bloqueo en el centro de Unity. En Unity, un clic con el cursor bloqueado va al centro de la pantalla. En `Options` cae sobre "Resolución" (de −1,46 a 0,46 en Y). Se reproduce consultando el punto del centro del viewport cuando el modo es capturado.

Comprobado en el original (Unity 6000.6, MCP, solo Play):

- con el cursor bloqueado, el motor pasa a `SendMouseEvents` el centro de la pantalla, (423, 238) en una vista de 846×476;
- el código de `SendMouseEvents` no consulta `Cursor.lockState`;
- el rayo desde ese punto toca `ResolutionText`;
- una pulsación inyectada en ese punto ejecuta `ResolutionMenuItemText.OnMouseDown`: el índice pasa de 3 a 0 y la opción queda en `Options_Resolution`.

Por eso se mantiene la consulta. La prueba está en `tests/test_cursor.gd` (con ventana).

*Alternativa:* no portar `OnMouseDown`, porque con el cursor oculto casi nadie lo usa. Se descarta porque el original lo tiene y es poco código.

### D5. Escala de resolución con `content_scale_size` de la ventana

`ResolutionSettings.gd` (estático) guarda el índice en `PlayerPrefs` y calcula `Ancho` y `Alto` como el original, con `DisplayServer.screen_get_size()` como resolución nativa.

- Con escala 1 la ventana queda como ahora (`canvas_items`).
- Con escala menor, `Aplicar` pone `content_scale_mode = VIEWPORT` y un `content_scale_size` de `Ancho × Alto` reducido a 1.85:1. El mundo se dibuja a esa resolución y se amplía a pantalla completa, como `Screen.SetResolution` en `FullScreenWindow`.
- El aspecto `keep` sigue dando las bandas negras.
- `content_scale_factor` queda en 1. En modo `VIEWPORT` el área 2D visible es la de dibujo (el factor solo la divide), así que no hay forma de dibujar a menos píxeles conservando el área lógica 1332×720. Lo compensa quien depende de ella, igual que en Unity: `CameraBackground` multiplica el zoom del generador por alto visible / 720 (el tamaño ortográfico no cambia) y `CanvasScaler` ya escala los lienzos desde el área visible. Comprobado en la aplicación del cambio: con un factor alto/720 se dibujaba siempre a ~1332×720.

`AplicarAlArrancar` lo llama el autoload `GameManager` en su `_ready`, antes de la primera escena, como `RuntimeInitializeOnLoadMethod(BeforeSceneLoad)`.

*Alternativa:* cambiar la resolución del monitor. Godot no puede hacerlo en Windows y Linux de forma portable, y con `FullScreenWindow` Unity tampoco la cambia: escala la imagen.

### D6. `SceneManager` sin escena provisional; `Logo` es la escena principal

- `run/main_scene = res://scenes/Logo.tscn`.
- Si se pide una escena que no existe (`Ending10`, `Ending10Free`, `GameOver` o `EndingArcadeMode` hasta su cambio), `SceneManager` avisa y carga `Title` con `currentGameState = InTitle`. Es lo más parecido a terminar y volver al menú.
- Se borran `Arranque.gd` y `Arranque.tscn`.

El atajo `--pantalla=selector|editor|partida` pasa a `Logo`: en las ejecuciones de depuración (`OS.is_debug_build()`), si llega ese argumento, `Logo` hace lo mismo que hacía `Arranque` en lugar del fundido. Así se mantiene la forma rápida de probar `Main` sin añadir nada a la versión publicada. La función `PantallaPedida` y su prueba se mueven a `Logo.gd`.

### D7. Pruebas

Seguirán el esquema de `tests/` (`ayuda_pruebas.gd`, carpeta de datos propia y `--fixed-fps 50` donde importe el tiempo):
- `test_logo`: fundido, momento del sonido, carga del título y atajo `--pantalla`.
- `test_menu_titulo`: recorrido circular completo y Lite, espera de 0,25 s, eje mantenido, cada activación con su escena, estado y espera, texto de empezar o continuar, tecla `D` y `Escape`.
- `test_menu_opciones`: opciones, idioma (toda la rejilla), borrar progreso (Sí/No con su progreso) y resolución (escalas, redondeo y preferencia).
- `test_creditos_intro`: desplazamiento y reinicio, letra a letra, cadena de las intros hasta `Main` en el nivel 1, y `Escape` desde cada escena.
- `test_capturas_menus`, con ventana: capturas de cada pantalla para compararlas con Unity.

Se adaptan las pruebas que esperaban `Arranque`. Ahora salir al título lleva a `Title`.

## Risks / Trade-offs

- [`content_scale_size` cambia el tamaño en píxeles que ven los nodos que calculan su escala a partir del viewport, como `CanvasScaler` y la cámara.] → Revisar `Main` y una pantalla de menú a cada escala, con capturas.
- [El clic con el cursor capturado puede no comportarse como en Unity.] → Comprobarlo en el original con el MCP de Unity (solo Play, sin guardar) y ajustar D4.
- [Un `Escape` que saca de `Main` al título podría leerse también en el `_process` del título y cerrar el juego.] → `UnityInput.GetKeyDown` es por fotograma y el cambio de escena es diferido. Una prueba encadena `Escape` en `Main` y comprueba que el juego no se cierra.
- [Mover funciones de `construir_main.gd` puede cambiar `Main.tscn` sin querer.] → Regenerar y comparar con la versión en git antes de seguir.
- [La fuente ELRIOTT2 en `Label` puede no medir igual que en el `TextMesh` de Unity con textos largos, como el aviso de borrar progreso o las intros.] → Capturas frente a Unity; se ajusta el tamaño de fuente solo si hay diferencia visible.

## Migration Plan

Sin datos que migrar: las preferencias `Language`, `CurrentUserLevel` y `ResolutionScaleIndex` ya existen en `PlayerPrefs`. Si una prueba o un uso del atajo falla, se recuperan `Arranque.gd` y `Arranque.tscn` de git y se vuelve a poner como escena principal.
