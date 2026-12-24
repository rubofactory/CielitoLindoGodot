# Notas del port

Decisiones y hallazgos que afectan a cambios posteriores. Ver también `openspec/changes/*/design.md`.

## Texturas con filtro bilineal en Unity (tarea base-proyecto 4.2)

El proyecto usa `default_texture_filter = Nearest`. Estas texturas tienen `filterMode: -1` (por defecto = Bilinear)
en Unity, así que el nodo que las dibuje debe tener `texture_filter = TEXTURE_FILTER_LINEAR`:

| Textura | Tamaño | Uso probable |
|---|---|---|
| `assets/References/referencia_fondo.png` | 1500×1200 | imagen de referencia, inactiva en Main |
| `assets/Sprites/Dead/deadBN.png` | 32×44 | Muerte (blanco y negro) |
| `assets/Sprites/Dead/deadIcon.png` | 44×44 | icono de la Muerte |
| `assets/Sprites/Dead/deadWalking01.png` | 32×44 | Muerte caminando (fotograma suelto) |
| `assets/Sprites/FondoCalaveras.png` | 557×292 | fondo de calaveras |
| `assets/Sprites/Logo/logo.png` | 745×762 | logo |
| `assets/UI/Sprites/DPad Background.png` | 369×183 | controles táctiles (no se portan) |

## Textos (I18n)

- Los cinco ficheros (`en`, `es`, `fr`, `it`, `pt`) tienen las mismas 58 claves y ninguna repetida (`tests/test_i18n.gd`); no hay diferencias que anotar.
- Los `.txt` no son recursos importados: Godot no los mete en la exportación por defecto. Los presets los incluyen con `assets/Resources/I18n/*.txt`, y los `.csv` de niveles, que usan el importador `keep`, con `assets/Resources/*.csv` (ver «Licencia y exportación»).
- `\n` en un valor se convierte en `"\n"`, no en `Environment.NewLine` (`"\r\n"` en Windows), porque los `Label` de Godot muestran el `\r`.

## Audio

- Cada `AudioSource` emulada admite 32 one-shots a la vez (`AudioStreamPolyphonic.polyphony`); a partir de ahí el disparo nuevo no suena. En Unity el límite es global (voces reales del proyecto) y se roba la voz de menor prioridad. En el juego no se llega a 32 disparos simultáneos en una fuente.
- `AudioSource.loop` manda sobre el ajuste del clip, como en Unity: el reproductor del clip usa una copia del stream con `loop` fijado (los datos de audio se comparten).
- El `AudioManager` usa `PROCESS_MODE_ALWAYS`: el audio sigue aunque el árbol esté en pausa, como en Unity con `Time.timeScale = 0`.

## Escena de juego (Main)

- `scenes/Main.tscn` la genera `tools/construir_main.gd` a partir del volcado de `Main.unity`; los prefabs, `tools/construir_prefabs_main.gd`. Para cambiar la escena se cambia el generador y se vuelve a ejecutar, no se edita el `.tscn` a mano.
- Las celdas del grid miden 2 unidades de Unity (32 px); la cámara y las posiciones se dan en unidades de Unity (16 px).
- Grupo del jugador: Godot no deja quitar en una instancia un grupo heredado del prefab, así que `Player.tscn` no tiene grupo y cada instancia de Main pone el suyo (`Player` o `CoPlayer`).
- Luces: `LuzInfernal` solo afecta al fondo; `LuzCelestial` (inactiva al empezar) a fondo, terreno, rocas, escaleras, demonios, jugador y Default, no a las puertas. Son `PointLight2D` con `texture_scale` 2 y el desplazamiento de la textura del original.
- `KeyControlCanvas` usa tamaño de píxel constante (`CanvasScaler.gd`); en pantalla completa con bandas negras la escala puede diferir un poco de Unity.
- La fuente Arial integrada de Unity (texto de FPS) se sustituye por la fuente por defecto de Godot. El separador decimal de los FPS es siempre el punto; en Unity dependía de la cultura del sistema.
- No se portan: GodGoku (llega con el modo arcade), el lienzo de controles táctiles, la `Global Light 2D` (blanca, intensidad 1: con *Sprite-Lit* da lo mismo que sin luz), el EventSystem y la imagen `referencia_fondo` (inactiva). `FPSLimitter` y `CursorVisibility` son autoloads.
- Si las cortinas se destruyen con un cambio de escena mientras se mueven, la corrutina de `CurtainsManager` termina sin error; en Unity terminaba con una excepción por referencia destruida.
- Ayuda de controles: la spec del original describe la tecla `C` solo con segundo jugador (`PCControlsInfoTextBehaviour`), pero ninguna escena usa ese script. Se porta lo que se ve en el juego: el panel de `UIManager`, que en partida muestra siempre la tecla de pasar guadaña.
- `GameManager.time` hace de `Time.time` (tiempo de juego sumado en `process_frame`, antes de cualquier `_process`); `LevelManager.tiempo()` lo usa para los bloqueos de pulsaciones.
- `SceneManager.LoadScene` cambia de escena diferido, como Unity al final del fotograma: el código que sigue a la llamada aún ve la escena actual.
- `AudioSource.Stop` para siempre el reproductor de one-shots: al cerrar el juego los reproductores ya han salido del árbol (`playing` es false) y la reproducción polifónica quedaba en pausa en el AudioServer, con aviso de recursos sin liberar.
- Pruebas: `test_telon`, `test_selector` y `test_transiciones` necesitan `--fixed-fps 50` (delta exacto de 0,02 s); `test_capturas_main`, `test_cursor` y `test_pantalla` necesitan ventana. Las pruebas que abren Main usan su propia carpeta de datos (`user://tests/<nombre>`).
- Capturas de Main (`tests/test_capturas_main.gd`: niveles 1, 2, 100 y 200, selector y panel de teclas) revisadas por el usuario frente a la versión Unity: sin diferencias que corregir. La única diferencia encontrada antes de la revisión (UI del arcade visible fuera de ese modo) se corrigió portando `muestraUIArcade`.

## Personaje y puertas (movimiento-jugador)

- El personaje llama a los elementos por nombre (`MoveToRight`/`MoveToLeft`, `Dissolve`, `GoToHeavenOrHell`) solo si tienen esa función; desde `elementos-de-nivel` todos la tienen. Un NPC cuenta como vivo (bloquea el paso y sirve de apoyo) si su raíz tiene la propiedad `hit` a false; sin script, no cuenta. `GodGoku`, la penalización de recarga del arcade y el contador de truenos se llaman solo si `LevelManager` tiene la función.
- Física (design D2):
  - Las consultas de rayos se hacen en `_process`, como en el `Update` del original. Un cuerpo cinemático movido a mano se ve en la física tras el siguiente paso, como en Unity con `autoSyncTransforms` apagado.
  - `RaycastAll` se imita repitiendo `intersect_ray` y excluyendo los colliders encontrados (hasta 8), con el collider propio excluido desde el principio.
  - La roca a golpear solo la da el rayo central del lado. Si solo la toca el de arriba (una roca más alta, por ejemplo cayendo por su lado), el original da `NullReferenceException` en `TryGetComponent` tras lanzar el ataque y el golpe de guadaña, y corta el resto de su `Update`. El port hace lo mismo sin error: `ProcessMovement` devuelve false y no se llama a `ProcessAnimation`.
  - Un `Area2D` tarda dos pasos de física en ver un cuerpo movido a mano (Unity tarda uno): las señales del área se vacían al empezar el paso siguiente. El personaje pregunta en cada fotograma a las áreas del grupo `Door` si solapan su cuerpo (`overlaps_body`), en vez de esperar las señales.
  - `Area2D` no informa de `StaticBody2D` ni de `TileMapLayer`, igual que un trigger de Unity con colliders estáticos sin `Rigidbody2D`: el terreno delante de una puerta no la bloquea.
- Sonido de aterrizaje: `downNearWall` se activa 0,6 unidades antes de tocar suelo, así que `PlayDeathGrounding` (Play, que reinicia el clip) se llama hasta cuatro veces en los últimos fotogramas de la caída. Se oye una vez, como en Unity; la spec se redactó así.
- Corrutinas: esperan la señal propia `_fotograma`, emitida al empezar `_process` del personaje, en vez de `process_frame` o `create_timer`. Así se paran mientras el personaje está desactivado y no dan el error "Resumed function after await, but script is gone" al liberar Main. Un contador `_generacion`, que sube con `NOTIFICATION_DISABLED`, las corta al reactivarse, como Unity al desactivar el GameObject.
- Se conserva del original: `ReiniciaMovimiento` no para un `unlockMovementCR` pendiente, que puede acortar un bloqueo posterior; la espera antes de caer y la de tras la guadaña pueden durar un fotograma más porque `Time.time` suma deltas de 0,02.
- Corrección del port: X, Z, R y Q se atienden una sola vez por fotograma. CoPlayer se procesa antes que Player; con el co-jugador al control, la carga del nivel devolvía el control a Player y este atendía la misma tecla en el mismo fotograma (X saltaba dos niveles). En Unity dependía del orden de `Update`, que no está definido.
- El bloqueo de 1,5 s de Q no llega a notarse en el juego: mientras se cierra el telón ningún personaje tiene el control.
- Pruebas: `test_deteccion_jugador`, `test_movimiento_jugador`, `test_puertas`, `test_animacion_jugador`, `test_cambio_personaje` y `test_cambio_nivel` necesitan `--fixed-fps 50`. Los dobles de rocas, terreno y NPC están en `tests/dobles_elementos.gd`.
- Revisión del usuario jugando con ventana los niveles 1 a 5 y el 200 (con co-jugador) frente a la versión Unity: el movimiento está bien, sin diferencias que corregir.

## Elementos del nivel (elementos-de-nivel)

- Rocas, demonios y gárgolas se mueven por transform en `_process`, portados línea a línea (`RockMovement`, `DemonBehaviour`, `GargoyleBehaviour`). Los rayos y la rejilla comparten `DeteccionRejilla` (las mismas consultas que el personaje). Las direcciones van en coordenadas de Unity: `DeteccionRejilla.ABAJO` es (0, −1); `Vector2.DOWN` de Godot es (0, 1), es decir, arriba en Unity.
- Integrador propio de los NPC (`NPCBehaviour.pasoDeFisica`), en lugar del `Rigidbody2D`. Tras el golpe el original pasa el cuerpo a Dynamic y el collider a trigger, así que no hay contactos. Se integra a 50 Hz en el orden de Box2D:
  - `v += h·(g·gravityScale + F/m)`; `ω += h·τ/I`;
  - amortiguación `1/(1 + h·d)`;
  - restricciones;
  - `x += h·v`; `θ += h·ω`.

  Inercia de la caja de 2 × 2: `m·(w² + h²)/12`. `AddForce(Impulse)` cambia la velocidad al momento y `AddTorque` se aplica en el paso siguiente. Masa, amortiguación, gravedad, restricciones y caja salen del volcado del prefab (el santo tiene gravedad 0 y la X y el giro congelados). Los límites de Box2D (100 u y 360° por paso) no se imitan: quedan muy por encima de lo que alcanzan los NPC. `test_fisica_npc` compara cada fotograma con los valores calculados a mano.
- Esperas de los NPC: `_espera` se reanuda al empezar el `_process` del fotograma en que se cumple el tiempo. El personaje, en cambio, espera al fotograma siguiente. Así los impulsos llegan al mismo paso de física que en Unity, donde la corrutina se reanuda después de `Update` y antes de la física siguiente. `Invoke` es `invoca`, con la misma regla.
- La animación de golpe (`IsHittedByDeath`) es el export `estadoDeGolpe` (`DemonHit`, `SaintHitted`, `GargoyleHitted`), que pone el generador. La transición de los tres controladores no tiene tiempo de salida ni duración. Al pasar a la capa de orden Default, el NPC también cambia `light_mask` a la de Default, porque las luces 2D iluminan por capa de orden.
- Partículas con `ParticulasUnity` (un `Node2D` que dibuja cuadrados con `_draw`). Imita lo que usan los tres efectos:
  - emisión por tiempo sin bucle;
  - vida, velocidad, tamaño y color iniciales constantes;
  - gravedad;
  - tamaño a lo largo de la vida (curva de Hermite);
  - forma cono con su rotación, proyectada al plano de la cámara;
  - Stop Action Destroy.

  En la explosión, el cono apunta a la cámara (+Z) y la velocidad proyectada va de 0 a `v·sen(α)` en cualquier dirección. En los salpicones (−90° en X) sale hacia arriba. Los valores salen del volcado JSON completo (`dump_asset.py --full --json`); el `.txt` recorta las líneas largas. `CPUParticles2D` no sirve: no hace depender la velocidad del ángulo dentro de un cono que mira a la cámara.
- La explosión del terreno y los salpicones son hijos de Main y no se registran en el nivel, como en el original: sobreviven a un cambio de nivel hasta que muere su última partícula. La luz celestial sí se registra (`registraLuzCelestial`) y se borra al cambiar de nivel.
- `LuzAscensoCono`: `PointLight2D` con una textura de cono generada en el modo `luces` de `construir_prefabs_main.gd`. Los ángulos interior y exterior son iguales (57,38°), así que tiene el borde duro. La animación de intensidad y el evento `Destroy` a 0,75 s son la conversión de `convert_anims.py` (`assets/Prefabs/FX/`).
- Gárgola: como en el original, sigue semitransparente mientras sube la primera celda (`isWaiting` solo se borra al llegar). Se corrigió el escenario de la spec, que decía que se volvía opaca antes de subir.
- No se portan porque nada los usa:
  - `CelestialController.cs` y `LuzCelestial.prefab`;
  - `LuzAscensoCelestial.prefab`;
  - `TerrainExplosion.prefab` (el terreno usa `TerrainExplosion2`);
  - `LuzSalpiconLava.prefab` y el campo `luzSalpiconLavaPrefab`: su `Instantiate` está comentado.

  `killAllDaemons` solo lo llama un botón del inspector; se porta para las pruebas.
- Queda para el cambio de GodGoku y el modo arcade: en `evaluaEstado`, la rama arcade (`extendTime`, `stopTimer`, `animateNumberOfThunders`) se llama solo si `LevelManager` tiene la función. Faltan también el temporizador, los truenos, el barrido de GodGoku (golpea con dirección −1) y el fin del arcade.
- Mutaciones equivalentes encontradas al comprobar las pruebas (no cambian el comportamiento):
  - roca: `stepsCounter >= steps` (cada empujón reinicia el contador);
  - gárgola: `not isWaiting` en `puedeSerGolpeado` (`isWaiting` implica `isFlying`) y el `isWaiting = false` del principio de `ProcessMovement`;
  - santo: una componente X del impulso, que anula la restricción.
- `test_deteccion_jugador`: un enemigo cuenta a los lados del personaje si su instancia está viva (`_npcVivo`). Antes los demonios reales no tenían script.
- `SceneManager.escenasPedidas` guarda todas las escenas pedidas, en orden, para las pruebas; `ultimaEscenaPedida` guarda la pedida (por ejemplo `Ending10`) aunque se cargue `Title` en su lugar.
- Rendimiento: el nivel 200 tarda unos 3,6 ms por fotograma sin dibujado (2,1 ms son de los demonios) y 5,3 ms con ventana. El monitor `TIME_PROCESS` no se refresca en cada fotograma y da lecturas falsas: se mide con el reloj.
- Pruebas (todas con `--fixed-fps 50`): `test_rocas`, `test_terreno`, `test_particulas`, `test_fisica_npc`, `test_demonios`, `test_gargolas`, `test_santos` y `test_victoria`. `test_capturas_main` también hace capturas de la explosión, el salpicón, el santo con la luz y la gárgola semitransparente.
- Revisión del usuario de las capturas frente a la versión Unity: están bien, sin diferencias que corregir.

## Menús (menus)

- Las escenas de menú (`Logo`, `Title`, `Options`, `Language`, `DeleteProgress`, `InfoScrolled`, `Intro10/20/30`) y el prefab `FondoCalaveras` se generan con `tools/construir_menus.gd` desde los volcados JSON de `dump_asset.py` (`.port/tmp/<Escena>.json`); la parte común con `construir_main.gd` está en `tools/construccion_comun.gd`. Uso: `godot --headless --path . --script res://tools/construir_menus.gd [-- Escena ...]`. Cada MonoBehaviour activo es un nodo hijo con su script (`scripts/<Tipo>.gd`); los desactivados y los táctiles (`TouchButton`, el botón NEXT_SCENE de las intros) no se portan. No se editan a mano: se corrige el generador o el script y se regenera.
- `Logo` es la escena principal. El atajo de depuración `--pantalla=selector|editor|partida` (tras `--`) está en `Logo` y solo funciona en ejecuciones de depuración: salta el fundido y abre `Main` en esa pantalla.
- `MenuItemRoll` no es un autoload: es un nodo de `Title` que, como el `DontDestroyOnLoad` del original, se pasa a la raíz en diferido y sobrevive a los cambios de escena; si ya hay uno, el nuevo se borra. Por eso el Enter de opciones, idioma, borrar progreso y créditos solo funciona si se ha pasado por el título (siempre, jugando).
- Escenas aún sin portar (`Ending10`, `Ending10Free`, `GameOver`, `EndingArcadeMode`): `SceneManager.LoadScene` avisaba y cargaba `Title` en `InTitle`. Se quitó en modo-arcade-y-finales.
- `OnMouseDown` de Unity: `BoxCollider2DRaton` (Area2D) llama a `OnMouseDown` de sus nodos hermanos con un clic izquierdo dentro del collider; con el cursor capturado usa el centro del viewport.
- Créditos: el `Animator` de `DeveloperInfo` está desactivado en el original y no se porta (no late el nombre).
- Escala de resolución (Opciones): a 0,75, 0,5 y 0,375 la ventana raíz pasa a `content_scale_mode = VIEWPORT` con el tamaño reducido (1.85:1) y factor 1: se dibuja de verdad a menos píxeles y Godot lo amplía a la pantalla. Las cámaras (`CameraBackground`) ajustan el zoom a la altura visible y los lienzos (`CanvasScaler`) su escala, para ver lo mismo que a escala completa. Comprobado con ventana a 1920×1080 en Main y Options (`tests/test_capturas_escalas.gd`): mismo encuadre, textos del panel de teclas en su sitio. A escala completa el área 1.85:1 mide 1920×1037 (Godot trunca; Unity redondearía a 1038).
- Diferencias con Unity a esa escala: los lienzos `ConstantPixelSize` (el contador de FPS de depuración) se ven más grandes, como en Unity, porque sus píxeles son los de la resolución reducida.
- Idioma: el menú guarda "ES", "FR"... como el original; `I18n` busca el fichero en minúsculas (`es.txt`), porque en Godot las rutas distinguen mayúsculas fuera de Windows y `Resources.Load` no.
- Clic con el cursor bloqueado (comprobado en el original con el MCP de Unity, solo Play). Unity toma el ratón en el centro de la pantalla y `SendMouseEvents` no mira `Cursor.lockState`. En `Options`, un clic en cualquier sitio cae sobre "Resolución" y cambia la escala. `BoxCollider2DRaton` hace lo mismo con el centro del viewport cuando el modo es capturado, y lo prueba `tests/test_cursor.gd`. En el editor de Unity el bloqueo solo actúa mientras la vista Game tiene el foco.
- Comparación con Unity (tarea 6.2). Las capturas del original se toman con el MCP de Unity (solo Play): se cargan las escenas con el estado y la opción de cada pantalla y `ScreenCapture.CaptureScreenshot` a los mismos segundos que `test_capturas_menus.gd`, que espera por tiempo y no por fotogramas. Están en `user://comparacion_unity/` (Unity arriba y Godot abajo en `comparar/`).
- Interlineado: Unity avanza cada línea `tamaño * lineHeight / fontSize * lineSpacing` (1,0 en ELRIOTT2) y Godot avanza ascenso + descenso + `line_spacing` (3 por defecto). El generador pone `line_spacing` a la diferencia (−1 con esta fuente), en `TextMesh` y en `Text`.
- Ajuste de línea de `Text`: Unity parte cuando las palabras no caben y Godot cuenta también el espacio que las sigue. El generador ensancha un espacio los `Label` con ajuste, y así las tres intros parten igual que el `TextGenerator` de Unity en los cinco idiomas (`tests/test_ajuste_texto.gd`).
- En el editor de Unity la vista Game era de 846×476 y el texto de UI se rasteriza a tamaño entero de esa vista (31 px en vez de 60), así que en esas capturas el texto de las intros sale algo más estrecho. Con la escala de una pantalla de 1920×1080 parte las líneas igual que Godot.
- Diferencia que queda (ya anotada en `CanvasScaler.gd`): en Unity el Canvas cubre toda la pantalla con las bandas y en Godot el área 1.85:1. El texto de las intros, anclado abajo, queda unos 15 px más arriba en las capturas 16:9 (unos 21 px en 1920×1080). El usuario la acepta (21-12-2026): no se corrige en este cambio.
- Pruebas y preferencias: `GameManager` aplica en su `_ready` la escala de resolución guardada por el usuario, antes que el código de la prueba. Las pruebas que abren escenas usan `AyudaPruebas.preferenciasDePrueba(nombre)`, que pasa `PlayerPrefs` a `user://tests/<nombre>/` y vuelve a aplicar la escala; si no, unas preferencias reales a escala 0,5 hacían fallar `test_logo` y `test_main_escena`.

## Modo arcade y finales (modo-arcade-y-finales)

- Temporizador del arcade: el `Invoke("updateTimer", 1)` del original es un `Timer` propio de un disparo ("Invoke_updateTimer", creado al primer uso), y `CancelInvoke` es `stop()`. `updateTimer` se vuelve a programar a sí mismo, como en Unity; a los 0 s llama a `gameOver()` y no se reprograma.
- Rótulo de tiempo añadido ("+ 30" verde, "- 10" rojo): el `StopCoroutine(fadeText)` del original es un contador de generación (`_generacionRotulo`). Cada `showAddedTime` lo incrementa, y el bucle de `fadeText` termina (devuelve false) si cambió, así que un rótulo nuevo corta el anterior sin que este lo oculte después.
- Luz global: el `Light2D` global de Main es un `CanvasModulate` "Global Light 2D" blanco. El estroboscopio de GodGoku le pone un gris aleatorio entre 0 y 1,5 (por encima de 1 aclara, como la intensidad de la luz de Unity) y al terminar lo deja en blanco. GodGoku va en un `CanvasLayer` "CapaSinLuzGlobal" (capa 0, `follow_viewport`) para que no le afecte, como su material Unlit; las capas de UI tampoco las afecta.
- Estela de GodGoku: el `TrailRenderer` es un `Line2D` con `EstelaUnity.gd`, en coordenadas globales (`top_level`). Añade un vértice cuando el emisor se aleja más de `minVertexDistance` y quita los que pasan de `time` segundos; `enabled = false` la oculta y la vacía, como `TrailRenderer.Clear`.
- `SceneManager` ya no desvía nada: con los cuatro finales están todas las escenas que carga el juego. Una escena que no existe da error al cargarla.
- `construir_menus.gd` resuelve los campos de componentes que apuntan a otro GameObject (`->Nombre (Componente)`) al nodo de ese GameObject, cuando ya está toda la escena; lo usa `UpdateCounters` (`levelsCompletedText`, `daemonsText`).
- `GameOver` y `EndingArcadeMode` se abren como las deja `LevelManager.cargaEscenaFinArcade`: `loadSceneFromGame` (abre el telón), `InCredits` y `ArcadeMode_Back` (el Enter lo atiende el `MenuItemRoll` persistente del título).
- Pruebas: `test_arcade`, `test_godgoku` y `test_finales` (sin ventana, `--fixed-fps 50`); `test_capturas_menus` captura los cuatro finales y `test_capturas_main` el GodGoku con la luz a 1, 1,5 y 0,5. `AyudaPruebas.abreMain(..., arcade)` vuelve a poner `debugMode` tras el primer fotograma, porque `GameManager._ready` lo cambia.
- Mutaciones equivalentes aceptadas: quitar la comprobación de cambio de nivel del barrido de GodGoku (los NPC del nivel anterior ya se liberan) y la del corte del rótulo en un punto donde el orden de reanudación ya lo corta.
- Comparación con Unity (6.1): capturas del original con el MCP de Unity (solo Play) de los cuatro finales en castellano e inglés y del GodGoku en el nivel 1 con la luz a 1, 1,5 y 0,5, en `user://comparacion_unity/` (Unity arriba y Godot abajo en `comparar/`). El brillo del mundo coincide (Unity 0,194 / 0,289 / 0,097; Godot 0,196 / 0,292 / 0,097). Diferencia corregida: en `Ending10` y `Ending10Free` la instancia de `FondoCalaveras` sobrescribe el alfa del `SpriteRenderer` a 1, y `construir_menus.gd` ahora aplica los overrides de color del `SpriteRenderer` raíz de las instancias de prefab (y da error con cualquier otro override del `SpriteRenderer`). Cargar `Main` en el original guarda el progreso en `%USERPROFILE%/AppData/LocalLow/RuboFactory/CielitoLindo/levelsStatusPC.json`: se copia antes y se restaura después. El usuario acepta la comparación (22-12-2026).
- Recorrido con ventana (6.2): arcade, nivel completado, reinicio, GodGoku con `G`, fin del tiempo, vuelta al título desde `GameOver` y `Ending10` desde el nivel 200 con el resto resueltos. Sin errores en la salida; el usuario lo da por bueno frente a Unity (22-12-2026). Su progreso se copió antes y se restauró después.
- Al borrar un nivel, `destruyeInstancias` desactiva el proceso de cada instancia antes del `queue_free`: si no, un NPC del nivel viejo que terminaba de morir en ese mismo fotograma (R, X/Z o el barrido de GodGoku) descontaba un demonio del nivel nuevo.

## Editor de niveles (editor-de-niveles)

- Clics en el editor (comprobado en el original con el MCP de Unity, solo Play, 22-12-2026): con una roca colocada en la celda (3, 20), el rayo de la cámara en el centro de la celda da primero en la rejilla `Editor` (z = 0) y después en `RockBrush(Clone)` (z = 1); `Physics2D.GetRayIntersection`, que usa `SendMouseEvents`, devuelve la rejilla. Un clic sobre un elemento colocado lo sustituye, y el `LevelEditorBrush` del elemento no recibe el clic.
- `LevelEditorCanvas` (etiqueta `MobileInput`, con un `LevelText` "Nivel: 0") es el lienzo táctil del editor: en PC `LevelManager.Start` lo desactiva (`MobileInputCanvasEnabled(false)`) y solo se activa en móvil. No se genera. `FindWithTag("LevelText")` devuelve el de `InGameCanvas`.
- `dump_asset.py`: un campo serializado que se llama como una clave propia del volcado (`type`, `DESACTIVADO`) se escribe con `@` delante. Solo afecta a `EditorButton.type` (`"@type"`); antes pisaba el nombre del componente y en `Main.json` salía `{"type": 0}`.
- `copy_assets.py` ya no se salta las carpetas `Editor`: en Unity solo es de editor el código que contienen, y `Sprites/Dead/Editor/deadEditor.png` lo usan las brochas de jugador y co-jugador. Se salta `Gizmos` y `Editor Default Resources`. Al volver a copiar (con `--exclude "Addons/*"`) solo entró ese sprite.
- Reparto de clics (`BoxCollider2DRaton`, D1): cada pulsación va a un solo collider, el activo de menor `profundidad` (la z de mundo de Unity) que contiene el punto, con empate al primero del árbol; `OnMouseUp` llega al mismo aunque se suelte fuera. Los generadores ponen la profundidad desde el volcado (`construir_menus.gd` suma las z desde la raíz; `construir_main.gd`, la del editor) y `ObtenInstancia` pone lo colocado en la de la rejilla + 1. `puntoPulsado` guarda el punto de la pulsación (el `Input.mousePosition` del `OnMouseDown`), que usa `EditorTileMap`.
- Instancias de prefab en `Main` con overrides en sus hijos (collider, `LevelEditorBrush.selector`, `profundidad`): hace falta `set_editable_instance`, como en los jugadores; y los nodos añadidos a `Grid/Editor` (`EditorTileMap` y su collider) necesitan `Grid` editable y su `owner`. La forma del collider que cambia un override se duplica (la del prefab es compartida).
- El editor abre los niveles de usuario con `PersistenceManager.RutaNivelDeUsuario`, como el juego: si el port no tiene el `U{n}.csv`, antes importa el de la versión Unity. Así, guardar ya no lo pisa con la rejilla vacía.
- Reserva de instancias: `DevuelveInstancia` las oculta y desactiva (`LevelManager._setActive`, el `SetActive(false)`) y las apila por brocha; `ObtenInstancia` reutiliza la última. Las nuevas cuelgan de `LevelEditor`.
- Lotes de tiles: `IniciaLote` lee la zona 11 × 8 en el orden de Unity (x más rápido, y de 17 a 24) y `TerminaLote` la pinta con `RuleTile.SetTilesBlock`, que refresca los vecinos una vez al final. El `TileSet` de la capa `Editor` necesita `PlatformsRuleTileGrey` y `Ladders2`, que no están en sus celdas: se exporta con `export_tilemaps.py ... --extra-tile Background=.../Background_Green.asset --extra-tile Ladders=.../Ladders2.asset --extra-tile Editor=.../PlatformsRuleTileGrey.asset --extra-tile Editor=.../Ladders2.asset` y después `build_tilemaps.gd`. Si `Main_tilemaps.tscn` solo cambia en ids, se restaura (`Main.tscn` usa sus `unique_id`).
- Botones inactivos: en el `Main` de PC, `editorDeleteButton`, `editorExitButton` y los rótulos `- Jugar -`, `- Guardar -` y `- Borrar -` están inactivos y ningún script los activa. Se generan inactivos; se sale con `Q` o `Escape`. Los rótulos, de todas formas, no se traducen.
- `PlayerPrefs.SetInt("CurrentUserLevel")` de los botones de nivel es "solo en memoria" en Unity; el `PlayerPrefs` del port escribe en cada `Set*`, así que ya queda en disco. Los `Save` de `_exit_tree`, pausa y jugar se mantienen.

## Licencia y exportación (licencia-y-export)

- **Presets** (`export_presets.cfg`):
  - cuatro presets: `Windows Full`, `Windows Lite` (x86_32), `Linux Full` y `Linux Lite` (x86_64);
  - el `.pck` va incrustado y `export_path` queda vacío, porque la ruta la pone `tools/exportar.gd`;
  - las Lite llevan la etiqueta `cielito_lite`, que hace de define `CIELITO_LITE`.
- **Nombre y carpeta de la Lite:** son overrides por etiqueta en `project.godot`, `config/name.cielito_lite` y `config/custom_user_dir_name.cielito_lite`.
  - Se resuelven en el juego exportado: título «CielitoLindo Lite» y carpeta `RuboFactory/CielitoLindo Lite`.
  - `ProjectSettings.get_setting` devuelve el valor base aunque la etiqueta esté activa; para leer el valor resuelto hay que usar `get_setting_with_override`.
- **Comprobaciones sobre un juego exportado:** el juego exportado no atiende `--script`. Hay que cargar su pack desde el ejecutable de Godot:

  ```
  Godot_v4.8-stable_win64_console.exe --headless --main-pack CielitoLindo.exe --script <ruta absoluta de la sonda>
  ```

  Con este método, `OS.is_debug_build()` es el del ejecutable de Godot y no el de la plantilla. Si la sonda carga un nivel, guarda el último nivel cargado en la carpeta de datos de esa versión, así que antes hay que hacer una copia.
- **Marca BOM:** en la exportación, los scripts van en binario (`script_export_mode=2`) y el literal `"\uFEFF"` llega vacío.
  - Con `begins_with("\uFEFF")`, el código quitaba la primera letra de los `.txt` de idiomas: se perdía la clave de «Nivel:» y la Muerte no recibía el control.
  - El código mira `unicode_at(0) == 0xFEFF`, y `test_exportar.gd` falla si vuelve a aparecer ese literal en `scripts/`.
- **Carpeta de Unity de cada versión:** `PersistenceManager.CarpetaDeUnity()` usa la carpeta del producto de la versión, `LocalLow/RuboFactory/CielitoLindo` o `CielitoLindo Lite`. Sin esto, la Lite importaba el progreso de la completa de Unity.
- **`tools/exportar.gd`:** es el port de `BuildWindows.cs`. Uso: `godot --headless --path . --script res://tools/exportar.gd -- <orden>`.
  - Órdenes:
    - `release-todo`;
    - `release <windows|linux> [full|lite]`;
    - `release <windows|linux> <full|lite> --misma-version`;
    - `pruebas <windows|linux> <full|lite> [--ejecutar]`.
  - **Salida:** `../@Builds/BuildsPC/CielitoLindoGodotPC[Lite][Linux]{versión}/`, y los builds de pruebas en `Pruebas/…_{yyMMdd_HHmm}/`.
  - **Versión:** `1.YY.MM.DD`, con letra si ya hubo un release ese día. Se guarda en `application/config/version`, editando solo esa línea. En Windows, `file_version` va sin letra y `product_version` lleva la versión completa; los dos se escriben en los presets y se restauran al terminar.
  - **Comprobaciones:** antes de exportar se comprueba lo mismo que en `BuildWindows`, más las plantillas.
- **Plantillas necesarias** (Editor > Gestionar plantillas de exportación, en `%APPDATA%/Godot/export_templates/4.8.stable`; exportando desde Linux, en `~/.local/share/godot/export_templates/4.8.stable`): `windows_release_x86_32.exe`, `windows_debug_x86_32.exe`, `linux_release.x86_64` y `linux_debug.x86_64`.
- **Builds de Linux:** desde Windows salen sin permiso de ejecución; en Linux hay que darlo con `chmod +x`. No se han probado en este equipo, porque no hay WSL.
- **Icono:** es `ICONO_Android.png`, el mismo en las dos versiones, como en Unity. Godot lo pone en el `.exe` sin `rcedit`.
- **Pantalla de arranque:** es del color de fondo del splash de Unity, sin imagen.
