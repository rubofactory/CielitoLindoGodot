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
- Los `.txt` no son recursos importados: Godot no los mete en la exportación por defecto. En el cambio `licencia-y-export` hay que añadir `assets/Resources/I18n/*.txt` (y los `.csv` de niveles, que usan el importador `keep`) a los filtros de inclusión de los presets.
- `\n` en un valor se convierte en `"\n"`, no en `Environment.NewLine` (`"\r\n"` en Windows), porque los `Label` de Godot muestran el `\r`.

## Audio

- Cada `AudioSource` emulada admite 32 one-shots a la vez (`AudioStreamPolyphonic.polyphony`); a partir de ahí el disparo nuevo no suena. En Unity el límite es global (voces reales del proyecto) y se roba la voz de menor prioridad. En el juego no se llega a 32 disparos simultáneos en una fuente.
- `AudioSource.loop` manda sobre el ajuste del clip, como en Unity: el reproductor del clip usa una copia del stream con `loop` fijado (los datos de audio se comparten).
- El `AudioManager` usa `PROCESS_MODE_ALWAYS`: el audio sigue aunque el árbol esté en pausa, como en Unity con `Time.timeScale = 0`.

## Escena principal provisional

- `scenes/Arranque.tscn` es una escena vacía que hace de escena principal hasta que se porte `Logo` (la primera de la lista de compilación de Unity). El cambio que porte Logo debe poner `run/main_scene = res://scenes/Logo.tscn` y borrar `Arranque.tscn`.
- Desde `main-escena-y-niveles`, `Arranque` ya no está vacía: lee el último nivel cargado si hace falta, fija la pantalla de destino (`--pantalla=selector|editor|partida` tras `--` en la línea de órdenes) y carga `Main`. Es provisional, igual que `SceneManager`: mientras no exista la escena pedida (`Title`, `Ending10`, …), `SceneManager.LoadScene` avisa y carga `Arranque`, que vuelve a abrir `Main`. Ambos se revisan al portar `Logo` y `Title`.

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
- `SceneManager.escenasPedidas` guarda todas las escenas pedidas, para las pruebas. Arranque pide Main en el mismo fotograma en que carga, así que `ultimaEscenaPedida` no basta para ver que se pidió `Ending10`.
- Rendimiento: el nivel 200 tarda unos 3,6 ms por fotograma sin dibujado (2,1 ms son de los demonios) y 5,3 ms con ventana. El monitor `TIME_PROCESS` no se refresca en cada fotograma y da lecturas falsas: se mide con el reloj.
- Pruebas (todas con `--fixed-fps 50`): `test_rocas`, `test_terreno`, `test_particulas`, `test_fisica_npc`, `test_demonios`, `test_gargolas`, `test_santos` y `test_victoria`. `test_capturas_main` también hace capturas de la explosión, el salpicón, el santo con la luz y la gárgola semitransparente.
- Revisión del usuario de las capturas frente a la versión Unity: están bien, sin diferencias que corregir.
