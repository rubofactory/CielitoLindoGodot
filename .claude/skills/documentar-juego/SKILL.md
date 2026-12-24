---
name: documentar-juego
description: Escribe y mantiene en docs/tutorial/ la documentación de cómo está construido Cielito Lindo en Godot 4, redactada como un tutorial para aprender Godot y desarrollo de videojuegos a partir del código real del proyecto. Úsala cuando se pida documentar el juego, explicar cómo funciona una parte (escenas, autoloads, niveles, personaje, NPC, física, audio, menús, persistencia, editor, pruebas, exportación), actualizar la documentación tras un cambio de OpenSpec, o añadir un capítulo o ejercicio al tutorial. También genera el PDF con todo el tutorial (docs/tutorial-cielito-lindo.pdf) cuando se pida un PDF o tras actualizar la documentación.
---

# Documentar el juego como un tutorial de Godot

La documentación vive en `docs/tutorial/` y tiene dos lectores a la vez:

1. **Quien aprende Godot y desarrollo de videojuegos.** Sabe programar un poco, pero no conoce Godot. Cada
   concepto del motor (nodo, escena, señal, autoload, `TileMapLayer`, `Area2D`, `await`...) se explica *antes* de
   usarlo, con sus propias palabras y con el ejemplo del juego.
2. **Quien mantiene el proyecto.** Necesita saber dónde está cada cosa y por qué se hizo así. Cada explicación
   apunta al fichero y a la línea reales.

El hilo conductor es siempre el mismo: **concepto general → cómo lo usa Cielito Lindo → código real → por qué →
qué probar tú**.

## Regla de oro: solo lo que dice el código

- Nada se inventa. Antes de explicar una pieza se lee su script entero (y su escena o generador si los tiene).
- Los fragmentos de código se **copian** del fichero, no se reescriben de memoria. Se pueden recortar líneas con
  una línea `# ...`, pero las que se muestran son idénticas a las del fichero (salvo la sangría).
- Cada fragmento lleva justo antes un comentario `<!-- fuente: ruta/del/fichero.gd -->`. El verificador comprueba
  que todas sus líneas existen en ese fichero.
- Los enlaces a código van en formato markdown relativo desde el capítulo:
  `[LevelManager.gd:496](../../scripts/LevelManager.gd#L496)`. El verificador comprueba que el fichero existe y
  que la línea no pasa del final.
- Los números (velocidades, tiempos, tamaños, capas) se toman del código o de `project.godot`, nunca de la spec
  sola: la spec describe el comportamiento, el código es la verdad.
- Los ejemplos genéricos que no salen del proyecto (por ejemplo, un `_ready` mínimo para explicar el ciclo de vida)
  se marcan como tales en el texto y **no** llevan comentario `fuente`.

## Fuentes de información, en este orden

1. `scripts/`, `tools/`, `tests/` y las escenas `.tscn` (código y estructura reales).
2. `project.godot`, `export_presets.cfg`, `default_bus_layout.tres` (configuración del motor).
3. `.port/notas.md` (decisiones y hallazgos del port, con su porqué).
4. `openspec/specs/*/spec.md` (comportamiento esperado) y `openspec/changes/archive/*/design.md` (decisiones D1, D2...).
5. La skill `unity2d-to-godot` para las equivalencias Unity → Godot.

El proyecto Unity original es de **solo lectura**: no se escribe nada allí (ver la memoria del proyecto).

## Estructura de `docs/tutorial/`

| Fichero | Contenido |
|---|---|
| `README.md` | Índice, a quién va dirigido, cómo leerlo, requisitos y convenciones |
| `01-el-proyecto.md` | Qué es el juego, carpetas, `project.godot`, unidades y coordenadas, cómo ejecutarlo |
| `02-conceptos-de-godot.md` | Nodos, escenas, árbol, scripts, ciclo de vida, señales, grupos, `@export`, recursos; tabla Unity → Godot |
| `03-arquitectura.md` | Autoloads, estado global, máquina de estados del juego, flujo de escenas, singletons de escena |
| `04-tiempo-y-bucle.md` | Orden de proceso, `delta`, física a 50 Hz, `GameManager.time`, corrutinas con `await`, `Timer` |
| `05-entrada.md` | Input Map, `GameInputManager`, ejes de `UnityInput`, ratón con `BoxCollider2DRaton` |
| `06-niveles.md` | Formato CSV, `LevelDTO`, `TileMapLayer`, `RuleTile`, dibujo, borrado, selector de niveles |
| `07-el-personaje.md` | Movimiento por celdas, rayos, rejilla, puertas, guadaña, máquina de estados de animación |
| `08-elementos-y-enemigos.md` | Rocas, terreno, herencia de NPC, física propia, partículas, victoria |
| `09-audio.md` | Buses, `AudioSource` emulado, polifonía, `AudioManager` |
| `10-interfaz-y-menus.md` | Cámara, `CanvasLayer`, textos, menús por teclado, telón, idiomas, resolución |
| `11-persistencia.md` | `user://`, JSON, escritura atómica, `ConfigFile`, importación desde Unity |
| `12-arcade-y-efectos.md` | Temporizador, GodGoku, `CanvasModulate`, estela con `Line2D`, finales |
| `13-editor-de-niveles.md` | Brochas, rejilla, reserva de instancias, guardado de `U{n}.csv` |
| `14-escenas-generadas.md` | Generadores de `tools/`, scripts `SceneTree` en modo headless, `PackedScene.pack` |
| `15-pruebas.md` | Pruebas automáticas, `--fixed-fps 50`, dobles, ayudas |
| `16-exportar.md` | Presets, etiquetas de característica, versión Lite, `tools/exportar.gd` |
| `17-ejercicios.md` | Prácticas guiadas sobre el propio juego, de menor a mayor dificultad |
| `glosario.md` | Términos de Godot y de videojuegos, y equivalencias con Unity |

Si se añade un capítulo, se añade también aquí y en el índice de `README.md`.

## Plantilla de capítulo

```markdown
# N. Título

> **Lo que aprenderás:** 3-5 viñetas con los conceptos del motor y de diseño de juegos.
> **Ficheros:** enlaces a los scripts y escenas protagonistas.

## El concepto
Explicación general (sin el juego todavía), con un ejemplo mínimo si ayuda.

## Cómo lo hace Cielito Lindo
Recorrido por el código real, de lo general a lo concreto, con fragmentos `fuente` y enlaces a líneas.

## Por qué así
Decisiones y alternativas descartadas (de notas.md y de los design.md), y trampas que se evitaron.

## Pruébalo tú
1-3 experimentos pequeños: cambiar un número, poner un print, ejecutar una prueba concreta.

## Resumen
Viñetas para repasar. Enlace al capítulo siguiente.
```

## Estilo

- Castellano, tono de profesor cercano, segunda persona ("verás", "prueba a").
- Frases cortas. Un concepto por párrafo. Negritas solo para el término que se define.
- Los nombres de código van entre comillas invertidas; los de fichero, como enlace.
- Diagramas en bloques ` ```mermaid ` (flujo de escenas, herencia, máquinas de estados).
- Cuando el código conserva un nombre o una forma rara por fidelidad al original de Unity (`Start`, `Update`,
  `rigthRockToHit`, unidades de 16 px), se dice explícitamente y se explica qué haría un proyecto Godot "desde cero".
  Es una de las lecciones más valiosas del tutorial: ver las dos formas.
- Nada de relleno: si una sección no aporta, se quita.

## Flujo de trabajo

### Crear o reescribir un capítulo

1. Leer los scripts del capítulo completos (no solo cabeceras) y las notas y specs relacionadas.
2. Escribir siguiendo la plantilla. Copiar los fragmentos con su comentario `fuente`.
3. Ejecutar el verificador (abajo) y corregir todo lo que señale.
4. Repasar que cada concepto de Godot nuevo está explicado la primera vez que aparece (o enlazado al glosario).
5. Regenerar el PDF (abajo).

### Actualizar tras un cambio de OpenSpec o de código

1. Ver qué ficheros cambiaron: `git diff --stat <commit anterior>..HEAD -- scripts tools tests scenes`.
2. Buscar en `docs/tutorial/` las referencias a esos ficheros (`grep -rn "NombreFichero.gd" docs/tutorial`).
3. Releer el código nuevo, ajustar texto, fragmentos y números de línea.
4. Ejecutar el verificador: los fragmentos que ya no coinciden y las líneas fuera de rango salen como errores.
5. Regenerar el PDF (abajo).

## Verificador

```
python -I .claude/skills/documentar-juego/scripts/verificar_docs.py docs/tutorial
```

Comprueba, en todos los `.md` de la carpeta:

- que cada enlace a un fichero del proyecto apunta a algo que existe y que el `#Lnn` no pasa del final;
- que cada bloque de código precedido por `<!-- fuente: ... -->` tiene todas sus líneas (sin sangría, ignorando
  las vacías y las `# ...`) en ese fichero;
- que el índice de `README.md` enlaza todos los capítulos de la carpeta.

Sale con código 1 y la lista de errores si algo falla. Un capítulo no está terminado hasta que pasa.

## PDF

```
python -I .claude/skills/documentar-juego/scripts/generar_pdf.py
```

Une `README.md`, los capítulos en el orden en que los enlaza el índice y el glosario en un solo HTML y lo imprime
con Chrome o Edge en modo headless a `docs/tutorial-cielito-lindo.pdf` (A4, portada, un capítulo por página nueva,
números de página, marcadores del PDF por título, código coloreado). Opciones: carpeta de origen como primer
argumento, `--salida ruta.pdf` y `--html ruta.html` para guardar también el HTML intermedio y revisarlo.

- Solo usa la biblioteca estándar de Python; necesita Chrome o Edge instalados.
- Los enlaces entre capítulos se convierten en enlaces internos del PDF; los enlaces a ficheros del proyecto se ven
  como texto (el nombre y la línea), porque fuera del repositorio no llevarían a ningún sitio.
- Los diagramas `mermaid` se dibujan con mermaid.js desde jsdelivr: sin red salen como texto. Comprobar que salen
  dibujados: con `--html`, abrir el HTML en el navegador.
- El conversor de Markdown es propio y entiende lo que usa el tutorial (títulos, párrafos, listas anidadas con
  código dentro, tablas, citas, bloques de código, comentarios `fuente`, negrita, cursiva con `*`, código y
  enlaces). Si se usa algo más, añadirlo al conversor y revisar el resultado.
- Ejecutar siempre el verificador antes: el PDF reproduce lo que haya en los `.md`.
