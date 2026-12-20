# Conversión de componentes y recursos

## Coordenadas y unidades

- **PPU del mundo**: el PPU dominante de los sprites del juego (lo da `inventory.py`). 1 unidad
  de Unity = PPU píxeles de Godot. Todos los scripts usan `--ppu` (por defecto 16).
- **Eje Y**: Unity hacia arriba, Godot hacia abajo. `pos_godot = (x * PPU, -y * PPU)`.
- **Rotación**: Unity antihorario en grados; Godot horario en radianes: `rotation = -deg_to_rad(z)`.
- **Celdas de tilemap**: `y_godot = -y_unity - 1` (lo aplica `export_tilemaps.py`).
- **Cámara ortográfica**: `orthographicSize` = media altura visible en unidades. Con una
  ventana de alto H px, `Camera2D.zoom = Vector2.ONE * H / (2 * orthographicSize * PPU)`.
  Si la resolución base del proyecto Godot se elige como `2 * orthographicSize * PPU` de alto,
  el zoom es 1 (lo más fiel en pixel art).
- **Valores en código**: busca en los `.cs` constantes en unidades (velocidades, distancias,
  offsets de raycast, `Vector3(x, y)`): todas se multiplican por PPU y la Y cambia de signo.
  Encapsula la conversión en funciones (`u2px(v)`, `px2u(v)`) en lugar de repartir `* 16`.

## Sprites

- `SpriteRenderer` -> `Sprite2D`. Usa los datos de `.port/sprites.json`:
  `centered = false`, `offset = godot.offset` (pivote de Unity), `scale = godot.scale` (si el PPU
  del sprite difiere del PPU del mundo).
  Si un sprite tiene el pivote en el centro, `centered = true` y `offset = 0` es equivalente.
- ⚠ Si una animación cambia entre sprites con **pivotes distintos**, el offset debe cambiar
  también (pista `:offset` adicional); `convert_anims.py` no lo hace.
- `flipX/flipY` -> `flip_h/flip_v`. `color` -> `modulate` (o `self_modulate` si no debe afectar
  a los hijos: en Unity el color del SpriteRenderer **no** afecta a los hijos -> usa `self_modulate`).
- `drawMode` Sliced/Tiled -> `NinePatchRect` (márgenes: `nine_patch` de sprites.json) o
  `Sprite2D` con `region_enabled` + `texture_repeat` para Tiled.
- Filtro: Point -> `nearest` (por defecto del proyecto: `rendering/textures/canvas_textures/default_texture_filter`).
- Hojas de sprites (Multiple) -> `AtlasTexture` en `<hoja>.sprites/<nombre>.tres`.
- `SpriteMask` -> `clip_children` en un `CanvasItem` padre.

## Orden de dibujado

Unity: sorting layer (orden de la lista en TagManager) y después `sortingOrder`; a igualdad,
distancia a la cámara/Z. Godot: `z_index` (−4096..4096) y orden en el árbol.
Convención de la skill: `z_index = índice_sorting_layer * 100 + sortingOrder` (ajusta el
multiplicador si hay `sortingOrder` mayores de ±50). Pon `z_as_relative = false` en nodos cuyo
padre tenga otro z_index para no sumar. Para orden por Y (`Transparency Sort Mode`), `y_sort_enabled`.

## Tabla de componentes

| Componente Unity | Godot |
|---|---|
| Transform | propiedades del Node2D |
| SpriteRenderer | Sprite2D |
| Animator | AnimationPlayer (hijo; `root_node = ".."`) + librería de `convert_anims.py` |
| BoxCollider2D / Circle / Polygon / Capsule / Edge | CollisionShape2D / CollisionPolygon2D (en un cuerpo o Area2D) |
| Rigidbody2D | RigidBody2D / CharacterBody2D / AnimatableBody2D (según tipo y uso) |
| CompositeCollider2D | se suele ignorar; en tilemaps usa la física del TileSet |
| Tilemap + TilemapRenderer + Grid | TileMapLayer (`build_tilemaps.gd`) |
| TilemapCollider2D | capa física del TileSet (un rectángulo por tile con `colliderType` distinto de None) |
| RuleTile (2D Tilemap Extras) | origen por sprite de sus reglas + `RuleTile.gd` (ver "Tiles con reglas") |
| Camera | Camera2D (`make_current()`, zoom según orthographicSize) |
| Cinemachine Virtual Camera | Camera2D con `position_smoothing`, `limit_*`, `drag_*`; seguimiento en script |
| Cinemachine Impulse | sacudida con `Tween` sobre `Camera2D.offset` |
| AudioListener | nada (implícito) |
| AudioSource | AudioStreamPlayer / AudioStreamPlayer2D |
| ParticleSystem | GPUParticles2D o CPUParticles2D (**CPU** con renderer Compatibility si hay problemas); a mano. Si el efecto es sencillo pero depende de la forma 3D (cono hacia la cámara), un `Node2D` propio que simule los módulos usados y dibuje con `_draw` (ver gotchas, Render). Los valores, del volcado `--full --json`: el `.txt` recorta las líneas largas |
| TrailRenderer / LineRenderer | Line2D (rastro: actualizar puntos por código) |
| Light2D Global | nada si es blanca de intensidad 1 (con Sprite-Lit da lo mismo que sin luz); si no, CanvasModulate (color × intensidad) ⚠ |
| Light2D Point/Spot | PointLight2D (necesita textura: gradiente radial `GradientTexture2D` fill radial) |
| Light2D Freeform/Sprite | PointLight2D con la textura del sprite |
| ShadowCaster2D | LightOccluder2D |
| Canvas / CanvasScaler | CanvasLayer + Control raíz a pantalla completa |
| RectTransform | Control (anclas, ver abajo) |
| Text / TextMeshPro / TextMesh + MeshRenderer | Label + LabelSettings |
| Image / RawImage | TextureRect / NinePatchRect |
| Button | Button o TextureButton |
| Mask / RectMask2D | `clip_contents = true` |
| EventSystem / InputModule | nada (Godot gestiona el foco) |
| VideoPlayer | VideoStreamPlayer (Theora `.ogv`: hay que recodificar) |
| MonoBehaviour propio | script `.gd` en el nodo correspondiente |

## Tiles con reglas (RuleTile)

El terreno automático de Godot (*terrains*) usa otro algoritmo (bits de lado y esquina) y no garantiza el
mismo sprite que una regla de Unity en cada vecindad. Se porta la evaluación de `RuleTile.cs`:

1. `export_tilemaps.py` lee el catálogo de tiles de cada tilemap (los de sus celdas y los de `--extra-tile`)
   con `export_ruletiles.py`: sprite por defecto, y por regla sus 8 vecinos (0 DontCare, 1 This, 2 NotThis,
   fila de arriba primero), su sprite y su `colliderType`. Revisa los avisos: transformaciones Rotated/Mirror,
   salida Random/Animation o vecindades propias no están soportadas.
2. `build_tilemaps.gd` crea un origen de atlas por par (tile, sprite), con el color del tile en `modulate`, la
   capa de datos `unity_tile` y los metadatos `unity_tiles`/`tile_by_source` en el TileSet.
3. En el juego, `RuleTile.SetTile(capa, celda, "NombreDelTile")` (o `""` para quitar) y `SetTilesBlock`
   ponen el tile y refrescan la celda y sus 8 vecinas si el tile viejo o el nuevo es un RuleTile, como
   Unity; `GetTile` devuelve el nombre (para `HasTile`/`GetTile` del C#). La identidad de la regla `This`
   es el nombre del asset del tile.
4. Comprobación exacta sin capturas: Unity guarda en la escena el sprite calculado de cada celda fija
   (`m_TileSpriteArray`), que `build_tilemaps.gd` pone en la capa. `RuleTile.SpriteSegunReglas` sobre
   cada celda fija debe dar ese mismo origen (`get_cell_source_id`) en todas.

## Prefabs y escenas

- Un prefab -> una `.tscn`. La raíz es el tipo de nodo del componente "principal" (cuerpo
  físico si lo tiene, si no Node2D/Sprite2D). Los componentes extra van como hijos.
- Prefabs anidados -> instancias de escena. Variantes de prefab -> escena heredada.
- Overrides de instancia (`~` en `dump_asset.py`) -> propiedades editadas en la instancia.
  Ignora `m_RootOrder` (es el orden de hermanos: respétalo colocando el nodo).
- Objetos inactivos (`INACTIVO`) -> `visible = false` y `process_mode = DISABLED`.
- Tags -> grupos (`add_to_group(tag, true)` para que persistan en la escena).
- Capas (`m_Layer`) -> `collision_layer` del cuerpo (capa n -> bit n) y, si se usaban para cámaras
  o luces, `visibility_layer`/`light_mask`.
- Referencias entre objetos de la misma escena (campos `->Ruta`) -> `@export var x: NodePath`
  o `@export var x: Nodo` asignado en la escena, o `%NombreUnico`.
- Referencias a assets (`asset:...`) -> `@export var x: PackedScene/Texture2D/AudioStream`
  asignados en la escena, o `preload("res://...")`.

## UI: RectTransform -> Control

Unity: origen abajo-izquierda, Y hacia arriba; Godot: arriba-izquierda, Y hacia abajo.
- `anchor_left = anchorMin.x`, `anchor_right = anchorMax.x`
- `anchor_top = 1 - anchorMax.y`, `anchor_bottom = 1 - anchorMin.y`
- Con anclas en un punto (min == max): tamaño `sizeDelta`; posición del pivote respecto al
  ancla = `anchoredPosition` (Y invertida). Entonces
  `offset_left = ax - pivot.x * w`, `offset_top = -ay - (1 - pivot.y) * h` (ax, ay = anchoredPosition),
  `offset_right = offset_left + w`, `offset_bottom = offset_top + h`;
  `pivot_offset = (pivot.x * w, (1 - pivot.y) * h)` para que rotación/escala usen el mismo pivote.
- Con anclas estiradas: `sizeDelta` es lo que se suma al rectángulo de las anclas.
- `CanvasScaler` Scale With Screen Size (referencia W×H) -> resolución base del proyecto W×H con
  stretch `canvas_items`; las unidades de UI equivalen entonces a píxeles. Si la escena tiene
  varios Canvas con escalados distintos (uno por anchura y otro de tamaño de píxel constante),
  un script en el `Control` raíz hace de `CanvasScaler`: escala `base.x / ref.x` para Scale With
  Screen Size y `scaleFactor / escala de final_transform` para Constant Pixel Size.
- Un Canvas con muchos elementos se convierte mejor con un generador (`tools/construir_<escena>.gd`
  que lee el JSON de `dump_asset.py` y crea `CanvasLayer`, `Control`, `Label` y `TextureRect` con
  las fórmulas de arriba) que a mano: se vuelve a ejecutar si cambia la conversión.
- `Text` -> `Label` con overrides de tema (fuente, tamaño, color), `horizontal/vertical_alignment`
  desde `m_Alignment` y `grow_horizontal/vertical` según el pivote, para que el texto crezca hacia
  el mismo lado que en Unity. La fuente Arial integrada de Unity no existe: usa la de Godot.
- Un componente desactivado (`Text`, `Image`, `MeshRenderer` con `m_Enabled: 0`) es solo
  `visible = false`; un GameObject inactivo, además `process_mode = DISABLED`.

## Texto y fuentes

- Fuentes `.ttf/.otf`: se importan tal cual (`FontFile`). Para pixel art: `antialiasing = none`,
  `hinting = none`, `subpixel_positioning = disabled` en el import.
- `TextMesh` (3D en el mundo): `characterSize`, `fontSize` y la escala del transform determinan
  el tamaño; calcula el alto en px y ajusta `LabelSettings.font_size` comparando capturas.
  `anchor` (UpperLeft...) -> `horizontal/vertical_alignment` + posición del Label.
- TMP outline/sombra -> `LabelSettings.outline_size/outline_color/shadow_*`.

## Audio

- `.wav/.ogg/.mp3` se copian tal cual. El bucle en Unity es del `AudioSource.loop`: en Godot
  actívalo en el import del fichero (`loop = true`) o en el stream (`AudioStreamMP3.loop`).
- AudioMixer: un bus por grupo, mismos nombres; los "exposed parameters" de volumen ->
  funciones que llaman a `AudioServer.set_bus_volume_db`.

## Luces, materiales y shaders

- URP 2D sin luces relevantes: quita las luces y deja `CanvasModulate` si la global no es blanca.
- Light2D animadas (intensidad/color en `.anim`): `convert_anims.py` las mapea a `:energy`/`:color`.
- Light2D Point -> `PointLight2D`. Las sorting layers a las que afecta (`m_ApplyToSortingLayers`: ids
  de 8 cifras hex en little-endian; compáralos con los `uniqueID` de `TagManager.asset`) pasan a
  `range_item_cull_mask`; cada sprite lleva en `light_mask` el bit de su sorting layer
  (`1 << (índice + 1)`, 0 si su material es Unlit). Comprueba la lista de capas del volcado: es
  fácil suponer una de más.
- La textura de caída y el radio se reproducen con `texture` + `texture_scale`; si el original
  desplaza la luz respecto al objeto, ajusta `offset` comparando capturas.
- Materiales `Sprite-Lit-Default`/`Sprites-Default`: sin equivalente necesario (material por defecto).
- ShaderGraph / `.shader`: reescribe a mano como `.gdshader` (`shader_type canvas_item;`).
  Lee el grafo (`.shadergraph` es JSON) para sacar nodos y propiedades.
  `_Time.y` -> `TIME`; `_MainTex` -> `TEXTURE`; UV Y invertida si se calcula a mano.
- Post-procesado (Volume): `WorldEnvironment` solo con Forward+/Mobile; en Compatibility,
  emular con un shader de pantalla (`BackBufferCopy` + `ColorRect`).
