# 1. El proyecto

> **Lo que aprenderás:**
> - De qué va Cielito Lindo y qué piezas de juego tiene.
> - Cómo está organizado un proyecto de Godot en carpetas.
> - Qué guarda `project.godot` y qué ajustes importan en un juego 2D de píxeles.
> - El sistema de unidades y coordenadas que usa todo el código.
> - Cómo ejecutar el juego, saltar a una pantalla concreta y lanzar las herramientas.
>
> **Ficheros:** [project.godot](../../project.godot), [scenes/](../../scenes/), [scripts/](../../scripts/),
> [assets/](../../assets/), [.port/notas.md](../../.port/notas.md)

## El juego

Muerte se va de juerga a Ciudad de México el Día de los Muertos y se deja abiertas las puertas del purgatorio.
Demonios, santos y gárgolas se cuelan dentro, y el jugador tiene que ayudarla a limpiarlo. Así lo cuenta la
introducción (los textos están en [es.txt](../../assets/Resources/I18n/es.txt)).

Cada **nivel** es una pantalla fija de 13 × 10 celdas. Muerte se mueve **celda a celda**: anda a izquierda y
derecha, sube y baja escaleras y cae si no tiene nada debajo. Con la guadaña:

- empuja **rocas** (que caen si se quedan sin apoyo),
- rompe bloques de **terreno**,
- golpea a los **demonios** y **gárgolas**, que caen al infierno, y a los **santos**, que suben al cielo.

El nivel se completa cuando no queda ningún enemigo. Hay además **puertas** que teletransportan a la otra puerta
del nivel, un **co-jugador** (la Parca, una segunda Muerte tintada de amarillo) al que se pasa el control lanzándole
la guadaña, y un huevo de pascua, **GodGoku**, que cruza la pantalla y se lleva por delante a todos los enemigos.

Fuera de la partida hay:

- un **modo historia** de 200 niveles (50 en la versión Lite), con progreso guardado;
- un **selector de niveles**, que marca en verde los resueltos;
- un **modo arcade** contrarreloj;
- un **editor de niveles** de usuario (solo en la versión completa);
- menús de opciones, idioma (cinco idiomas), créditos, introducción y finales.

> **Diseño de juegos.** Fíjate en que todo el juego se apoya en una sola regla espacial: la rejilla. Personaje,
> rocas y enemigos ocupan siempre una celda y se mueven de celda en celda. Esto hace que los puzles sean legibles
> (el jugador ve exactamente qué cabe dónde) y simplifica muchísimo el código: no hay colisiones "a medias".

## Un port de Unity

Cielito Lindo se hizo primero en Unity (C#). Este proyecto es un **port** a Godot con la máxima fidelidad: el mismo
comportamiento, los mismos números, los mismos ficheros de niveles y de progreso. Por eso verás:

- funciones con nombres de Unity (`Start`, `Update`, `Instantiate`, `LoadScene`) implementadas en GDScript;
- cálculos en las **unidades de Unity** (convertidas a píxeles de Godot en un solo sitio);
- comentarios que citan el código C# original.

Esto no es "la forma Godot" de hacer las cosas, y el tutorial te lo señalará cada vez. Ver las dos formas es una
buena manera de entender por qué Godot funciona como funciona.

## Las carpetas

Un proyecto de Godot es una carpeta con un `project.godot` en la raíz. Todo lo que hay dentro se referencia con
rutas que empiezan por `res://` (de *resource*): `res://scripts/GameManager.gd` es el fichero
[scripts/GameManager.gd](../../scripts/GameManager.gd).

| Carpeta | Contenido |
|---|---|
| [assets/](../../assets/) | Recursos: sprites, audio, fuentes, animaciones, tilemaps, niveles (`Resources/NivelesPC.csv`) y textos (`Resources/I18n/`) |
| [scenes/](../../scenes/) | Escenas (`.tscn`): las pantallas del juego (`Logo`, `Title`, `Main`...) |
| [scenes/prefabs/](../../scenes/prefabs/) | Escenas pequeñas que se instancian muchas veces: jugador, roca, demonio, puerta, efectos |
| [scripts/](../../scripts/) | El código GDScript del juego |
| [tools/](../../tools/) | Scripts de herramientas que **generan** escenas y exportan el juego (capítulos [14](14-escenas-generadas.md) y [16](16-exportar.md)) |
| [tests/](../../tests/) | Pruebas automáticas (capítulo [15](15-pruebas.md)) |
| [openspec/](../../openspec/) | Especificaciones del comportamiento y registro de cambios |
| [.port/](../../.port/) | Material del port: inventario del original, mapas de assets, notas de decisiones |
| `.godot/` | Caché del editor (importaciones, índices). No se versiona y se regenera sola |

Junto a cada asset verás un fichero `.import` (por ejemplo `selector.png.import`): Godot no usa el PNG
directamente, sino una versión importada y optimizada que guarda en `.godot/`. El `.import` dice cómo importarlo.
Los scripts tienen además un `.uid`, un identificador estable que permite mover ficheros sin romper referencias.

## `project.godot`: la configuración del motor

Es un fichero de texto con secciones. Normalmente se edita desde *Proyecto → Configuración del proyecto*, pero leerlo
enseña mucho. Lo importante para este juego:

<!-- fuente: project.godot -->
```ini
[application]

config/name="CielitoLindo"
config/name.cielito_lite="CielitoLindo Lite"
config/version="1.26.12.23"
run/main_scene="res://scenes/Logo.tscn"
config/use_custom_user_dir=true
config/custom_user_dir_name="RuboFactory/CielitoLindo"
```

- `run/main_scene`: la primera escena que se carga, el logo.
- `config/name.cielito_lite`: un **override**. El sufijo `.cielito_lite` significa "este valor solo cuando la
  exportación tiene la etiqueta `cielito_lite`". Así una misma carpeta produce la versión completa y la Lite
  (capítulo [16](16-exportar.md)).
- `custom_user_dir_name`: dónde se guardan los datos del jugador (capítulo [11](11-persistencia.md)).

<!-- fuente: project.godot -->
```ini
[autoload]

GameManagerSingleton="*res://scripts/GameManager.gd"
PersistenceManagerSingleton="*res://scripts/PersistenceManager.gd"
AudioManagerSingleton="*res://scenes/autoload/AudioManager.tscn"
UnityInput="*res://scripts/UnityInput.gd"
FPSLimitter="*res://scripts/FPSLimitter.gd"
CursorVisibility="*res://scripts/CursorVisibility.gd"
VentanaDesarrollo="*res://scripts/VentanaDesarrollo.gd"
```

Los **autoloads** son nodos que Godot crea al arrancar y que viven durante toda la partida, por encima de cualquier
escena. Son la columna vertebral del juego: el capítulo [3](03-arquitectura.md) los recorre uno a uno.

<!-- fuente: project.godot -->
```ini
[display]

window/size/viewport_width=1332
window/size/viewport_height=720
window/size/mode=3
window/stretch/mode="canvas_items"
```

- El área de juego "de diseño" mide **1332 × 720** píxeles: una proporción de 1,85:1, la del original.
- `mode=3` es pantalla completa.
- `stretch/mode="canvas_items"`: si la pantalla es más grande, Godot escala todo el dibujo 2D para que el juego se
  vea igual a cualquier resolución.

<!-- fuente: project.godot -->
```ini
[physics]

common/physics_ticks_per_second=50
common/max_physics_steps_per_frame=5
3d/physics_engine="Jolt Physics"
2d/default_gravity=156.96
```

- La física corre a **50 pasos por segundo**, igual que el `FixedUpdate` de Unity por defecto (0,02 s). Varias partes
  del juego dependen de ese número (capítulo [4](04-tiempo-y-bucle.md)).
- `156.96` es 9,81 × 16: la gravedad de Unity (9,81 unidades/s²) pasada a píxeles. En realidad el juego no usa la
  gravedad de Godot: los NPC tienen su propia física (capítulo [8](08-elementos-y-enemigos.md)).

<!-- fuente: project.godot -->
```ini
[rendering]

textures/canvas_textures/default_texture_filter=0
```

`default_texture_filter=0` es *Nearest*: al ampliar un sprite, cada píxel se convierte en un cuadrado nítido en
lugar de difuminarse. Es el ajuste básico de cualquier juego de *pixel art*. Las pocas texturas que en Unity eran
suaves (el logo, el fondo de calaveras) ponen `texture_filter` lineal en su propio nodo (lo apunta
[notas.md](../../.port/notas.md)).

También están la sección `[input]` (las teclas, capítulo [5](05-entrada.md)) y `[layer_names]`, que da nombre a las
capas de física:

<!-- fuente: project.godot -->
```ini
2d_physics/layer_9="Platforms"
2d_physics/layer_10="Ladders"
2d_physics/layer_11="Demons"
2d_physics/layer_12="Rocks"
2d_physics/layer_13="Terrain"
2d_physics/layer_14="Player"
```

Una **capa de colisión** es como una etiqueta que lleva cada cuerpo físico; una **máscara** dice qué capas quiere
ver una consulta. Cuando el personaje lanza un rayo para "buscar rocas", usa una máscara que solo incluye la capa
`Rocks`. Ojo: en el editor las capas se numeran desde 1, pero en código son bits desde 0. Por eso en
[PlayerMovementCR.gd:28](../../scripts/PlayerMovementCR.gd#L28) la capa 12 (`Rocks`) es `1 << 11`.

## Unidades y coordenadas: la clave de todo el código

Este es el detalle que más te va a ayudar a leer el código, así que vamos despacio.

**En Godot**, una posición 2D está en **píxeles** y el eje **Y crece hacia abajo**: `(0, 100)` está 100 píxeles por
debajo de `(0, 0)`.

**En Unity**, las posiciones están en **unidades** (este juego usa 16 píxeles por unidad) y el eje **Y crece hacia
arriba**.

El port decidió seguir haciendo los cálculos en unidades de Unity, para poder copiar tal cual las constantes del
original (pasos de 2 unidades, rayos de 0,2 unidades, velocidades...). La conversión se hace en un solo sitio:

<!-- fuente: scripts/DeteccionRejilla.gd -->
```gdscript
static func aUnity(p: Vector2) -> Vector2:
	return Vector2(p.x / PX, -p.y / PX)
```

La función inversa, `aGodot`, multiplica por 16 y cambia el signo de Y. Verás copias de estas dos funciones como
`_aUnity`/`_aGodot` en [LevelManager.gd:1373](../../scripts/LevelManager.gd#L1373) y en
[PlayerMovementCR.gd:1119](../../scripts/PlayerMovementCR.gd#L1119).

Con esto, las medidas del juego quedan así:

| Medida | Unidades | Píxeles |
|---|---|---|
| Una unidad | 1 | 16 |
| Una celda del nivel | 2 × 2 | 32 × 32 |
| El nivel (13 × 10 celdas) | 26 × 20 | 416 × 320 |
| Altura del personaje (pivote en los pies) | 2 | 32 |

Las **celdas** de los `TileMapLayer` también tienen su propia conversión, porque la celda `(x, y)` de Unity es la
`(x, -y - 1)` de Godot. Lo verás en el capítulo [6](06-niveles.md).

> **En un proyecto nuevo** trabajarías directamente en píxeles y con Y hacia abajo, y definirías una constante
> `TAMANO_CELDA := 32`. El port paga el precio de convertir a cambio de poder comparar línea a línea con el
> original. Es una decisión razonable cuando la fidelidad es el objetivo.

## Ejecutar el juego

- **Desde el editor**: abre el proyecto y pulsa F5. Arranca en el logo, pasa al título y ya puedes jugar. El autoload
  [VentanaDesarrollo.gd](../../scripts/VentanaDesarrollo.gd) pone la ventana a 1332 × 720 en lugar de pantalla
  completa cuando juegas desde el editor.
- **Una escena concreta**: abre `scenes/Main.tscn` y pulsa F6. El `LevelManager` detecta que no has pasado por el
  título y carga el último nivel guardado ([LevelManager.gd:270](../../scripts/LevelManager.gd#L270)).
- **Saltar a una pantalla** desde la línea de comandos (solo en ejecuciones de depuración). Lo implementa
  [Logo.gd](../../scripts/Logo.gd): los argumentos después de `--` son del juego, no del motor.

```
godot --path . -- --pantalla=selector     # también: partida, editor
```

En el título, la tecla **D** activa y desactiva el **modo depuración**: muestra los FPS y permite saltar de nivel con
**Z** y **X**. En el editor y en las exportaciones de depuración arranca activado.

### Controles

| Tecla | En partida | En menús y selector |
|---|---|---|
| Flechas | Mover, subir y bajar escaleras, cruzar puertas (arriba) | Mover la selección |
| WASD / stick del mando | — | Mover la selección en los menús |
| Enter / Ctrl izquierdo / botón A | — | Aceptar (Ctrl y el botón, solo en menús) |
| R | Reiniciar el nivel | — |
| C | Lanzar la guadaña al co-jugador | — |
| Q / Escape | Volver al título | Volver |
| Espacio | Mostrar u ocultar la ayuda de teclas | — |
| G | GodGoku (arcade con truenos, o depuración) | — |
| Z / X | Nivel anterior / siguiente (depuración) | — |

## Pruébalo tú

1. Abre [project.godot](../../project.godot) desde *Proyecto → Configuración del proyecto* y localiza en la interfaz
   cada ajuste que hemos visto. Activa *Configuración avanzada* para ver todos.
2. Cambia temporalmente `default_texture_filter` a *Linear*, ejecuta y compara el aspecto de los sprites. Vuelve a
   dejarlo en *Nearest*.
3. Ejecuta `godot --path . -- --pantalla=selector` y comprueba que entras directo al selector de niveles.

## Resumen

- Un proyecto Godot es una carpeta con `project.godot`; los ficheros se referencian con `res://`.
- `project.godot` fija la escena inicial, los autoloads, la ventana, la física (50 Hz), el filtro de texturas y las
  teclas.
- El código calcula en unidades de Unity (16 px, Y hacia arriba) y convierte con `aUnity`/`aGodot`.
- Una celda mide 2 unidades (32 px); un nivel, 13 × 10 celdas.

Siguiente: [2. Conceptos de Godot](02-conceptos-de-godot.md).
