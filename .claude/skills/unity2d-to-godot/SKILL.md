---
name: unity2d-to-godot
description: Porta un juego 2D de Unity (C#, PC) a Godot 4 en GDScript con la máxima fidelidad. Úsala cuando haya que analizar un proyecto Unity (escenas, prefabs, scripts, sprites, animaciones, tilemaps, UI, audio) y reconstruirlo en Godot, o cuando se pregunte cómo traducir una API, componente o recurso concreto de Unity a Godot. No porta a C# ni juegos 3D.
---

# Port de Unity 2D a Godot 4 (GDScript)

Objetivo: que el juego en Godot **se comporte y se vea igual** que el original. La fidelidad manda
sobre la "idiomaticidad": se conservan nombres, estructura de scripts, orden de ejecución,
tiempos y números del original salvo que Godot obligue a otra cosa (y entonces se documenta).

## Regla absoluta: el proyecto Unity es de solo lectura

Nunca crear, editar, mover ni borrar nada dentro del proyecto Unity, ni generar salidas allí.
Todos los scripts de esta skill lo comprueban (`ensure_outside_source`) y abortan. Las salidas van
al proyecto Godot (recursos y `.port/`) o a una carpeta temporal.

## Herramientas

Scripts en `scripts/` (Python 3 solo biblioteca estándar; ejecútalos con `python -I`). `<U>` es el
proyecto Unity y `<G>` el proyecto Godot.

| Script | Qué hace |
|---|---|
| `inventory.py <U> <G>/.port/inventario` | Informe del proyecto: versión, paquetes, escenas del build, scripts (líneas, APIs usadas, dónde se usan), componentes, PPU/filtros, capas, tags, sorting layers, input. Crea `guid_index.json` y `port-checklist.md`. |
| `dump_asset.py <escena/prefab> --index guid_index.json [-o f.txt] [--json] [--full]` | Árbol de GameObjects con componentes limpios, referencias resueltas (`asset:...`, `->Ruta (Componente)`), instancias de prefab con overrides. |
| `copy_assets.py <U> <G> [--ppu 16] [--exclude glob]` | Copia texturas, audio, fuentes y datos a `<G>/assets/` con la misma estructura de carpetas; AtlasTexture por sub-sprite; `.csv` con `importer="keep"`; `.port/sprites.json` (pivote, PPU, offset Godot) y `.port/asset_map.json`. |
| `convert_anims.py <U> <G> --index ... --report .port/animaciones.md [--renderer-path Sprite2D]` | `.anim` -> `Animation` `.tres` (sprites, transform, color, visibilidad, eventos -> pista de métodos, curvas horneadas); `.controller` -> `AnimationLibrary` + máquina de estados en el informe. |
| `export_tilemaps.py <escena> <G> --index ... [--extra-tile Tilemap=Assets/x.asset]` | Tilemaps -> `.port/tilemaps/<escena>.json` (celdas ya en coordenadas Godot, tile de origen de cada celda, catálogo de tiles con sus reglas). `--extra-tile` añade tiles que solo coloca el código. |
| `export_ruletiles.py <x.asset>... --index ...` | `Tile`/`RuleTile` (2D Tilemap Extras) -> JSON: sprite, color, colisión y reglas de vecindad. Avisa de lo que `RuleTile.gd` no reproduce. Lo usa `export_tilemaps.py`. |
| `godot/build_tilemaps.gd` | (en Godot) JSON -> `TileSet` por tilemap + escena con `TileMapLayer`s. Un origen por par (tile, sprite) y metadatos para `RuleTile.gd`. |
| `godot/RuleTile.gd` | (en el juego) `SetTile`/`SetTilesBlock`/`GetTile` por nombre de tile de Unity sobre esas capas, con la evaluación de reglas y el refresco de vecinas de `RuleTile.cs`. Cópialo a `scripts/`. |
| `godot/validate_resources.gd` | (en Godot) carga todos los `.tres`/`.tscn` de una carpeta y detecta referencias rotas. |

Scripts de Godot, en modo headless (importa antes el proyecto una vez con `--import`):
```
<godot_console.exe> --headless --path <G> --import
<godot_console.exe> --headless --path <G> --script <skill>/scripts/godot/validate_resources.gd -- res://assets
<godot_console.exe> --headless --path <G> --script <skill>/scripts/godot/build_tilemaps.gd -- res://.port/tilemaps/Main.json res://scenes/tilemaps
```
Si `--script` con ruta absoluta falla, copia el `.gd` a una carpeta del proyecto (p. ej. `res://tools/`).

## Flujo de trabajo

1. **Inventario.** Ejecuta `inventory.py` y lee `inventory.md` entero. Lee también la
   documentación del proyecto Unity (README, CLAUDE.md, specs OpenSpec, docs de diseño): explican
   reglas que el código no dice. Identifica: PPU dominante (será el "PPU del mundo"), resolución
   y aspecto, render pipeline, paquetes con equivalente difícil (Cinemachine, Light2D, TMP,
   ShaderGraph, Input System, Timeline) y patrones globales (estáticos, singletons).
2. **Decisiones de arquitectura** (anótalas en el proyecto Godot, p. ej. en la `design.md` del
   cambio si usa OpenSpec). Usa `references/api-mapping.md`: autoloads para singletons
   `DontDestroyOnLoad`, `static var` o autoload para estado estático, escenas `.tscn` por prefab,
   una escena por escena de Unity, InputMap con las mismas teclas, capas físicas con el mismo
   índice (+1), z_index por sorting layer.
3. **Ajustes del proyecto Godot:** tamaño de ventana y modo stretch equivalentes, filtro de
   textura por defecto (`nearest` si es pixel art), snap 2D a píxel si es pixel-perfect, InputMap,
   buses de audio (del `.mixer`), capas con nombre (2D physics/render) y feature tags para
   `#if` de compilación.
4. **Recursos:** `copy_assets.py`, luego importar en Godot (`--import`). Excluye con `--exclude`
   las carpetas de paquetes de terceros que no son del juego (TextMesh Pro, extras de Tilemap,
   plugins de editor). Si el proyecto Godot está en git con `eol=lf`, marca los datos copiados
   (textos, CSV) como `-text` en `.gitattributes` para que no cambien sus finales de línea. Fuentes
   y audio no necesitan conversión; los módulos tracker (`.mod/.xm/.it/.s3m`) se renderizan a OGG
   con `ffmpeg` (libopenmpt). Lee `references/asset-conversion.md` para texturas, 9-slice, fuentes
   y audio.
5. **Animaciones:** `convert_anims.py` y luego `validate_resources.gd`. Lee el informe: los
   ⚠ son trabajo manual. Las máquinas de estado del Animator se portan como código (un
   `match` sobre el estado, que imita los parámetros) o como `AnimationTree` si son complejas.
6. **Prefabs -> escenas:** por cada prefab, `dump_asset.py` y reconstruye el `.tscn`
   siguiendo la tabla de componentes de `references/asset-conversion.md`. Empieza por los prefabs
   sin dependencias (hojas) y sigue hacia los que anidan otros.
7. **Scripts:** porta cada `.cs` a un `.gd` con el **mismo nombre** (y `class_name` igual si se
   referencia desde otros), mismos campos, métodos y orden. Orden recomendado: enums y DTOs ->
   estado global/autoloads -> utilidades -> lógica de juego -> UI/menús. Usa
   `references/api-mapping.md` y revisa **siempre** `references/gotchas.md` (redondeo, Random,
   orden de `_ready`, `queue_free`, JSON y floats...). No portes scripts de `Editor/` (son del
   editor de Unity) salvo que generen datos necesarios.
8. **Escenas:** `dump_asset.py` de cada escena; reconstruye la jerarquía, instancia las escenas
   de prefab y aplica los overrides que muestra el volcado. Los tilemaps con
   `export_tilemaps.py` + `build_tilemaps.gd`, y luego instancia el resultado en la escena. Si el C#
   coloca tiles (`SetTile`, `SetTilesBlock`) o hay `RuleTile`, copia `godot/RuleTile.gd` al proyecto y
   pasa por él (ver `references/asset-conversion.md`, "Tiles con reglas").
9. **Verificación** (por sistema, no al final): ejecuta el juego (MCP de Godot o
   `godot --path <G>`), revisa la salida de errores y compara con el original: capturas de las
   mismas pantallas, tiempos (duraciones de animación, temporizadores), controles, sonido y
   datos guardados. Si el proyecto tiene specs (OpenSpec u otras), recorre sus escenarios uno a uno.
   Marca el avance en `port-checklist.md`.

## Criterios de fidelidad

- Unidades: 1 unidad Unity = PPU del mundo en píxeles; Y invertida (`y_godot = -y_unity * ppu`).
- Tiempos idénticos: mismas duraciones, `WaitForSeconds` -> temporizadores con el mismo valor,
  `FixedUpdate` a la misma frecuencia (`physics/common/physics_ticks_per_second`).
- Mismo orden lógico: si el C# depende del orden Awake -> Start -> Update, reprodúcelo
  explícitamente (ver gotchas) en lugar de fiarte del orden de `_ready` de Godot.
- Mismos datos: formatos de fichero (CSV, JSON de guardado) compatibles con el original
  cuando el usuario quiera conservar partidas o niveles.
- Todo lo que no se pueda reproducir igual se anota (qué, por qué, alternativa elegida).

## Referencias

- `references/api-mapping.md` — equivalencias C#/API de Unity -> GDScript/Godot.
- `references/asset-conversion.md` — componentes, recursos, coordenadas, UI, luces, shaders.
- `references/gotchas.md` — diferencias de comportamiento que rompen la fidelidad.
