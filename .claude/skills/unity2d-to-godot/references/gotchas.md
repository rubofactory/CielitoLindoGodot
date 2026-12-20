# Diferencias que rompen la fidelidad

Lista de comprobación al portar cada script. Cada punto: qué pasa y qué hacer.

## Números

- **`Mathf.RoundToInt` / `Mathf.Round` redondean "a par"** (2.5 -> 2, 3.5 -> 4). `round()`/`roundi()`
  de Godot redondean alejándose del 0 (2.5 -> 3). Para fidelidad:
  ```gdscript
  static func round_to_int(x: float) -> int:  # igual que Mathf.RoundToInt
      var f := floorf(x)
      var d := x - f
      if d > 0.5 or (d == 0.5 and int(f) % 2 != 0):
          return int(f) + 1
      return int(f)
  ```
- **`Random.Range(int a, int b)` excluye b**; `randi_range(a, b)` lo incluye -> `randi_range(a, b - 1)`.
  `Random.Range(float, float)` incluye ambos: `randf_range`. `Random.value` -> `randf()`.
  Las secuencias aleatorias no coincidirán aunque uses la misma semilla.
- **Precisión**: `float` de C# es de 32 bits; el `float` de GDScript es de 64. Comparaciones
  exactas (`==`) o acumulaciones largas pueden dar otro resultado. Si el C# compara floats tras
  operaciones, usa `is_equal_approx` o redondea igual que el original.
- Unity guarda en YAML floats como `0.33333334`: es el float32 de 1/3, no un valor distinto.
- `int.Parse("x")` lanza excepción; `"x".to_int()` devuelve 0 en silencio: valida si el C#
  dependía del error.

## Orden de ejecución

- Unity: todos los `Awake` (en orden no garantizado) -> todos los `OnEnable` -> todos los `Start`
  antes del primer `Update`. Godot: `_enter_tree` de padre a hijos, `_ready` de **hijos a padres**,
  y cada nodo se procesa en orden de árbol. Si un script lee en Start algo que otro prepara en
  Awake, en Godot pon la preparación en `_init`/`_enter_tree` o inicializa explícitamente desde
  un nodo coordinador (p. ej. el script de la escena llama a `inicializar()` en orden).
- `Script Execution Order` de Unity (ProjectSettings) -> `process_priority` o un coordinador.
- Los autoloads están listos antes que la escena principal: buen sitio para lo que en Unity era
  `GameManager` con `DontDestroyOnLoad` y estáticos.

## Vida de los objetos

- `Destroy(go)` destruye al final del frame, como `queue_free()`; `DestroyImmediate` equivale a
  `free()`. Una vez destruido (al final del frame), en Unity `obj == null` es true; en Godot la variable sigue
  apuntando a un objeto liberado: usa `is_instance_valid(obj)` y, para "marcado para destruir"
  en el mismo frame, `is_queued_for_deletion()`.
- Un objeto destruido sigue en los grupos y en `get_children()` hasta que se libera: si el C#
  contaba objetos justo después de `Destroy` (p. ej. enemigos restantes), cuenta igual que él.
- Referencias a nodos liberados: usa `is_instance_valid(n)` donde el C# hacía `if (obj != null)`.
- `await` en un nodo que se libera mientras espera: si la señal es de otro objeto (`process_frame`,
  `create_timer`), al llegar da "Resumed function after await, but script is gone". Patrón: el nodo
  declara `signal _fotograma`, la emite al empezar su `_process` y sus corrutinas hacen
  `await _fotograma`; las esperas de tiempo son un bucle sobre esa señal contra el `Time.time` del
  juego. Si el nodo se libera, la señal muere con él y la corrutina no se reanuda; si se desactiva
  (`PROCESS_MODE_DISABLED`), se queda parada, como en Unity.
- Para cortar esas corrutinas al desactivar (Unity las para del todo, no las pausa): un contador
  `_generacion` que sube en `NOTIFICATION_DISABLED`; cada corrutina lo guarda al empezar y termina
  si ha cambiado tras un `await`.
- **`SetActive(false)`** desactiva render, scripts (sin Update), colisiones y corrutinas del objeto
  e hijos; `visible = false` solo oculta. Encapsula en una función `set_active(nodo, b)` que haga
  `visible`, `process_mode` y desactive las `CollisionShape2D` (`set_deferred("disabled", ...)`).
  Las corrutinas de Unity **se paran** al desactivar: en Godot no.

- Un objeto liberado compara igual a `null` en Godot 4 (`obj == null` es true después de
  `queue_free`/`free`). Para saber si "ya había aparecido y se ha borrado", guarda un indicador
  aparte o usa `is_instance_valid`.

## Escenas y estado global

- Una instancia no puede quitar un grupo que viene de su escena. Si dos instancias del mismo prefab
  llevan tags distintos en Unity (Player / CoPlayer), deja el prefab sin grupo y pon el grupo en
  cada instancia.
- Para guardar overrides de una instancia creada por código: `instantiate(GEN_EDIT_STATE_INSTANCE)`
  y, para los de sus hijos, `set_editable_instance(instancia, true)` en la raíz de la escena.
- `change_scene_to_file` saca la escena actual del árbol en el acto (se libera al final del
  fotograma) y añade la nueva en el siguiente: el código que sigue a la llamada ya no está en el
  árbol (`_exit_tree` ha corrido, los singletons pueden ser null). Para el comportamiento de
  `SceneManager.LoadScene` de Unity, llámalo con `call_deferred` (ver "Tiempo y animación").
- Los campos `static` de C# sobreviven a los cambios de escena: `static var` de GDScript y
  autoloads también. Los valores iniciales de estáticos se fijan una vez por ejecución.
- `user://` depende de `application/config/name` (y de `use_custom_user_dir`): fíjalo pronto o
  las partidas cambian de sitio.

## Datos y ficheros

- **`.csv` en `res://` se importa como traducción** y desaparece del export. Escribe
  `importer="keep"` en su `.import` (lo hace `copy_assets.py`) o renómbralo.
- Los ficheros de texto de Unity pueden traer **CRLF** y **BOM**: `strip_edges()` en cada línea y
  quita `\ufeff` al principio (`text.trim_prefix("\ufeff")`).
- `String.split(",")` conserva vacíos por defecto (como `Split` de C#); `split(",", false)` no.
- **`JSON.parse_string` devuelve todos los números como float**: convierte con `int()` al leer
  enums o contadores. `JSON.stringify` escribe `1.0` para floats enteros: si otro programa lee el
  fichero, convierte a `int` antes de guardar.
- `JsonUtility` serializa solo campos públicos/`[SerializeField]`, con sus nombres exactos: para
  compatibilidad de partidas usa las mismas claves y el mismo tipo (enum como int).
- `PlayerPrefs` en Windows vive en el registro: no es legible desde Godot. Si hay que migrar,
  pide al usuario los valores o empieza de cero.

## Física

- Raycasts de Unity con `queriesStartInColliders = true` detectan el collider desde el que salen;
  en Godot `intersect_ray` también, salvo que excluyas el RID (`exclude`). `hit_from_inside = true`
  para imitarlo con formas que contienen el origen.
- `queriesHitTriggers` -> `collide_with_areas = true` en la consulta.
- Las consultas al `direct_space_state` funcionan también en `_process` con la física en el hilo
  principal (por defecto): si el original hacía los rayos en `Update`, déjalos en `_process`. Los
  cuerpos movidos a mano (cinemáticos sin `sync_to_physics`) no se reflejan hasta el siguiente paso de
  física, igual que en Unity con `autoSyncTransforms` apagado.
- `Area2D` tarda **dos** pasos de física en informar de un cuerpo movido a mano (Unity, uno): las
  señales de solape se vacían al empezar el paso siguiente. Si la lógica es "¿está dentro ahora?"
  (`OnTriggerStay2D`), pregunta con `area.overlaps_body(cuerpo)` cada fotograma; en las pruebas,
  espera 4 fotogramas tras mover algo antes de comprobar un solape.
- `Area2D` no informa de `StaticBody2D` ni de `TileMapLayer`; en Unity un trigger tampoco reacciona
  con colliders estáticos sin `Rigidbody2D`. Cuenta solo `AnimatableBody2D`, `CharacterBody2D`,
  `RigidBody2D` y otras áreas.
- Tilemaps con `TilemapCollider2D` trigger: Godot no tiene tilemaps-trigger. Sustituye
  `OnTriggerEnter2D` contra el tilemap por consultas de celda (`local_to_map` + `get_cell_source_id`).
- Juegos de rejilla: si el C# usa Tilemap.GetTile/WorldToCell para la lógica, en Godot usa
  `TileMapLayer.local_to_map/map_to_local/get_cell_*` con la conversión de Y de celdas.
- **Direcciones**: si la lógica portada trabaja en unidades de Unity (Y hacia arriba), no uses
  `Vector2.DOWN`/`Vector2.UP` de Godot para `Vector2.down`/`up`: están invertidos ((0, 1) es abajo
  en Godot y arriba en Unity). Define constantes propias (`ABAJO := Vector2(0, -1)`) y convierte a
  píxeles solo al consultar la física. Un rayo "hacia abajo" que sale hacia arriba suele chocar con
  el propio objeto y el fallo parece de apoyos, no de signo.
- **`Rigidbody2D` Dynamic sin contactos** (objeto que tras un golpe sale volando como trigger,
  con impulsos, par y gravedad): mejor un integrador propio en `_physics_process` que un
  `RigidBody2D`. El integrador de Godot Physics no es el de Box2D, y cambiar el tipo de cuerpo obliga
  a reparentar el sprite. Orden de Box2D en cada paso `h`:
  `v += h·(g·gravityScale + F/m)`; `ω += h·τ/I`; `v *= 1/(1 + h·linearDamping)`;
  `ω *= 1/(1 + h·angularDamping)`; restricciones; `x += h·v`; `θ += h·ω`. Inercia de una caja:
  `m·(w² + h²)/12` (con el centro de masas en el pivote). `AddForce(Impulse)` suma `impulso/m` a la
  velocidad al momento; `AddForce`/`AddTorque` en modo fuerza se aplican en el paso siguiente y se
  borran. El ángulo de Godot es el de Unity cambiado de signo. Los límites de Box2D (Max Translation
  / Rotation Speed de Physics2DSettings, por paso) solo importan a velocidades muy altas. En el
  volcado, los prefabs antiguos usan `m_LinearDrag`/`m_AngularDrag` en vez de `m_*Damping`.
- **Corrutinas que aplican impulsos**: Unity reanuda `WaitForSeconds` después de `Update` del
  fotograma en que se cumple el tiempo y antes del siguiente paso de física. Una espera que se
  reanuda "al empezar el fotograma siguiente" aplica el impulso un paso de física tarde. Reanuda al
  empezar el `_process` del mismo fotograma en que `time >= fin` (con un margen de 1e-6 por el
  redondeo de la suma de los delta).

## Tiempo y animación

- `create_timer(t)` se ve afectado por `Engine.time_scale` (como `WaitForSeconds`) y se pausa con
  `get_tree().paused` solo si `process_always = false`.
- Unity ejecuta las corrutinas tras `Update`; los `await` de Godot se reanudan en el siguiente
  `process_frame` en el orden en que se emitió la señal: diferencias de 1 frame son normales; si
  importan (encadenar efectos exactos), usa un contador de frames explícito.
- Un nodo procesado antes que otro en el árbol puede cambiar en su `_process` un estado global (p. ej.
  quién tiene el control) que el segundo lee en el mismo fotograma con la misma entrada: la acción se
  hace dos veces. En Unity dependía del orden de `Update`, no definido; en Godot es fijo. Si pasa,
  guarda el `Engine.get_process_frames()` de la acción en una variable estática y no la repitas en
  ese fotograma.
- Animator: una transición con `Has Exit Time` espera a que el clip llegue a `exitTime`
  (normalizado); `Transition Duration` > 0 mezcla poses (en sprites suele dar igual: cambia
  al final). Los triggers se consumen al usarse.
- `AnimationPlayer.play()` del mismo clip que ya suena no lo reinicia; usa `stop()` + `play()` o
  `seek(0)` si el Animator reiniciaba.
- `m_LoopTime` con la última clave del sprite en `length`: Godot muestra la primera clave al
  dar la vuelta, como Unity.

- `Time.time` no es `Time.get_ticks_msec()`: este es tiempo real y no se escala ni respeta pausas.
  Para bloqueos de pulsaciones y esperas de juego suma el delta en un autoload conectado a
  `process_frame` (llega antes de cualquier `_process`) y úsalo como `Time.time`.
- `SceneManager.LoadScene` cambia de escena al final del fotograma: porta la llamada con
  `change_scene_to_file.call_deferred(ruta)` (ver "Escenas y estado global").
- Pruebas con tiempo simulado: `--fixed-fps N` con N igual a los ticks de física (o divisor) para
  que el delta sea exacto; con otros valores el ajuste de jitter de la física lo altera.

## Audio al salir

- Un `AudioStreamPlayer` que sale del árbol deja sus reproducciones en pausa en el AudioServer y
  `playing` pasa a false. Si al cerrar el juego se para solo `if playing`, la reproducción
  (sobre todo la de un `AudioStreamPolyphonic`) queda sin liberar y Godot avisa de "ObjectDB
  instances leaked" y "resources still in use". Llama a `stop()` sin mirar `playing`.

## Render

- **`ParticleSystem` sencillo con un script propio**: cuando el efecto solo usa emisión por tiempo,
  vida/velocidad/tamaño/color constantes, gravedad, tamaño a lo largo de la vida y Stop Action
  Destroy, un `Node2D` que simule esos módulos y dibuje cuadrados con `_draw` es más fiel que
  `CPUParticles2D`, sobre todo con formas 3D. Para el cono, haz la dirección en 3D y proyéctala al
  plano de la cámara:
  - radio `r = sqrt(rand)` (área uniforme);
  - dirección `(r·tan(α)·cos φ, r·tan(α)·sin φ, 1)` normalizada, girada con `shape.rotation`
    (Euler: X y después Y), descartando Z.

  Un cono hacia +Z (la cámara) da un estallido con velocidades de 0 a `v·sen(α)` en todas las
  direcciones, que `CPUParticles2D` no puede reproducir (lo vería como un anillo). Con rotación X de
  −90° el cono apunta hacia arriba. Una malla de cubo en cámara ortográfica se ve como un cuadrado
  del color inicial. La curva de tamaño es una `AnimationCurve`: Hermite con las pendientes de las
  claves. Prueba con semilla fija (aplicada en el setter del export, porque `_ready` puede no haber
  corrido si la prueba llama a `_process` a mano).
- Los efectos y luces que el original instancia sin padre (`Instantiate(prefab, pos, rot)`)
  sobreviven a un cambio de nivel si el nivel no los registra: no los borres al limpiarlo.
- Monitores de `Performance` (`TIME_PROCESS`) no se refrescan en cada fotograma: para medir el
  coste por fotograma usa `Time.get_ticks_usec()` alrededor de N fotogramas.
- Light2D puntual con ángulo interior igual al exterior: el cono tiene el borde duro. Al generar
  la textura, pon a 0 lo que quede fuera del ángulo.

- Pixel-perfect: `rendering/2d/snap/snap_2d_transforms_to_pixel = true` y
  `snap_2d_vertices_to_pixel = true`; stretch `viewport` + escala entera para un aspecto idéntico al
  "Pixel Perfect Camera" de Unity (o `canvas_items` si el original escalaba suave).
- `filterMode: -1` en un `.meta` es "por defecto" del importador de Unity, es decir **Bilinear** (`copy_assets.py` lo marca `linear`). En Godot 4 el filtro no es del import sino del nodo: pon `texture_filter = TEXTURE_FILTER_LINEAR` en cada Sprite2D/TextureRect que use esas texturas (lista en `sprites.json`, campo `filter`).
- `TileData.texture_origin` (pivote de tiles) — verifica visualmente la primera vez con un
  sprite de pivote no centrado.
- El renderer Compatibility (GL) admite luces 2D pero no `WorldEnvironment`/glow.
