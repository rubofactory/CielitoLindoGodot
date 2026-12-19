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
- `await` en un nodo que se libera mientras espera: la función no continúa (o da error). Comprueba
  `is_inside_tree()` tras los `await` largos si el nodo puede morir.
- **`SetActive(false)`** desactiva render, scripts (sin Update), colisiones y corrutinas del objeto
  e hijos; `visible = false` solo oculta. Encapsula en una función `set_active(nodo, b)` que haga
  `visible`, `process_mode` y desactive las `CollisionShape2D` (`set_deferred("disabled", ...)`).
  Las corrutinas de Unity **se paran** al desactivar: en Godot no.

## Escenas y estado global

- `change_scene_to_file` es diferido: el código que sigue a la llamada se ejecuta en la escena
  vieja. Igual que en Unity, pero no accedas a nodos de la nueva escena justo después.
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
- Las consultas al `direct_space_state` deben hacerse en `_physics_process` (o tras
  `await get_tree().physics_frame`); los cuerpos movidos en el mismo frame no se reflejan hasta el
  siguiente paso de física (en Unity, salvo `Physics2D.SyncTransforms`/`autoSyncTransforms`, igual).
- Tilemaps con `TilemapCollider2D` trigger: Godot no tiene tilemaps-trigger. Sustituye
  `OnTriggerEnter2D` contra el tilemap por consultas de celda (`local_to_map` + `get_cell_source_id`).
- Juegos de rejilla: si el C# usa Tilemap.GetTile/WorldToCell para la lógica, en Godot usa
  `TileMapLayer.local_to_map/map_to_local/get_cell_*` con la conversión de Y de celdas.

## Tiempo y animación

- `create_timer(t)` se ve afectado por `Engine.time_scale` (como `WaitForSeconds`) y se pausa con
  `get_tree().paused` solo si `process_always = false`.
- Unity ejecuta las corrutinas tras `Update`; los `await` de Godot se reanudan en el siguiente
  `process_frame` en el orden en que se emitió la señal: diferencias de 1 frame son normales; si
  importan (encadenar efectos exactos), usa un contador de frames explícito.
- Animator: una transición con `Has Exit Time` espera a que el clip llegue a `exitTime`
  (normalizado); `Transition Duration` > 0 mezcla poses (en sprites suele dar igual: cambia
  al final). Los triggers se consumen al usarse.
- `AnimationPlayer.play()` del mismo clip que ya suena no lo reinicia; usa `stop()` + `play()` o
  `seek(0)` si el Animator reiniciaba.
- `m_LoopTime` con la última clave del sprite en `length`: Godot muestra la primera clave al
  dar la vuelta, como Unity.

## Render

- Pixel-perfect: `rendering/2d/snap/snap_2d_transforms_to_pixel = true` y
  `snap_2d_vertices_to_pixel = true`; stretch `viewport` + escala entera para un aspecto idéntico al
  "Pixel Perfect Camera" de Unity (o `canvas_items` si el original escalaba suave).
- `filterMode: -1` en un `.meta` es "por defecto" del importador de Unity, es decir **Bilinear** (`copy_assets.py` lo marca `linear`). En Godot 4 el filtro no es del import sino del nodo: pon `texture_filter = TEXTURE_FILTER_LINEAR` en cada Sprite2D/TextureRect que use esas texturas (lista en `sprites.json`, campo `filter`).
- `TileData.texture_origin` (pivote de tiles) — verifica visualmente la primera vez con un
  sprite de pivote no centrado.
- El renderer Compatibility (GL) admite luces 2D pero no `WorldEnvironment`/glow.
