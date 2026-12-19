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
| TilemapCollider2D | capa física del TileSet |
| Camera | Camera2D (`make_current()`, zoom según orthographicSize) |
| Cinemachine Virtual Camera | Camera2D con `position_smoothing`, `limit_*`, `drag_*`; seguimiento en script |
| Cinemachine Impulse | sacudida con `Tween` sobre `Camera2D.offset` |
| AudioListener | nada (implícito) |
| AudioSource | AudioStreamPlayer / AudioStreamPlayer2D |
| ParticleSystem | GPUParticles2D o CPUParticles2D (**CPU** con renderer Compatibility si hay problemas); a mano |
| TrailRenderer / LineRenderer | Line2D (rastro: actualizar puntos por código) |
| Light2D Global | CanvasModulate (color × intensidad) ⚠ |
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
  stretch `canvas_items`; las unidades de UI equivalen entonces a píxeles.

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
- Materiales `Sprite-Lit-Default`/`Sprites-Default`: sin equivalente necesario (material por defecto).
- ShaderGraph / `.shader`: reescribe a mano como `.gdshader` (`shader_type canvas_item;`).
  Lee el grafo (`.shadergraph` es JSON) para sacar nodos y propiedades.
  `_Time.y` -> `TIME`; `_MainTex` -> `TEXTURE`; UV Y invertida si se calcula a mano.
- Post-procesado (Volume): `WorldEnvironment` solo con Forward+/Mobile; en Compatibility,
  emular con un shader de pantalla (`BackBufferCopy` + `ColorRect`).
