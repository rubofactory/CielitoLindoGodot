# Cielito Lindo en Godot: un tutorial a partir de un juego real

Este tutorial explica **cómo está construido Cielito Lindo**, un juego de puzles y plataformas en 2D, en Godot 4.8
con GDScript. No es un manual del motor ni una receta abstracta: cada concepto se enseña con el código que hace
funcionar el juego de verdad. Al terminar sabrás leer, modificar y ampliar este proyecto, y tendrás las bases para
empezar el tuyo.

## A quién va dirigido

- A quien **empieza con Godot**: sabes programar un poco (variables, funciones, `if`, bucles), pero no conoces el
  motor. Cada idea de Godot se explica la primera vez que aparece.
- A quien **viene de Unity**: el juego es un port fiel de un original hecho en Unity, y el código conserva muchas
  formas de allí. Verás las dos maneras de hacer las cosas, y por qué el port eligió una.
- A quien **mantiene el proyecto**: cada explicación enlaza al fichero y a la línea donde ocurre.

## Cómo leerlo

Los capítulos van de lo general a lo concreto. Los cuatro primeros son la base; después puedes saltar al tema que
te interese.

| # | Capítulo | Aprenderás |
|---|---|---|
| 1 | [El proyecto](01-el-proyecto.md) | Qué es el juego, carpetas, `project.godot`, unidades y coordenadas, cómo ejecutarlo |
| 2 | [Conceptos de Godot](02-conceptos-de-godot.md) | Nodos, escenas, árbol, scripts, ciclo de vida, señales, grupos, `@export` |
| 3 | [Arquitectura](03-arquitectura.md) | Autoloads, estado global, estados del juego, flujo entre escenas |
| 4 | [El tiempo y el bucle de juego](04-tiempo-y-bucle.md) | `delta`, física a 50 Hz, orden de proceso, corrutinas con `await`, `Timer` |
| 5 | [Entrada](05-entrada.md) | Input Map, acciones, teclado, mando, ejes suavizados, ratón |
| 6 | [Niveles](06-niveles.md) | Niveles en CSV, `TileMapLayer`, reglas de tiles, instanciar escenas, selector |
| 7 | [El personaje](07-el-personaje.md) | Movimiento por celdas, rayos de física, puertas, cambio de personaje, animación |
| 8 | [Elementos y enemigos](08-elementos-y-enemigos.md) | Rocas, terreno, herencia de NPC, física propia, partículas, victoria |
| 9 | [Audio](09-audio.md) | Buses, reproductores, sonidos superpuestos, un gestor de audio global |
| 10 | [Interfaz y menús](10-interfaz-y-menus.md) | Cámara, `CanvasLayer`, textos, menús con teclado, telón, idiomas, resolución |
| 11 | [Persistencia](11-persistencia.md) | `user://`, JSON, guardado seguro, preferencias |
| 12 | [Modo arcade y efectos](12-arcade-y-efectos.md) | Temporizador, GodGoku, luz global, estelas, finales |
| 13 | [Editor de niveles](13-editor-de-niveles.md) | Herramientas dentro del juego, clics en una rejilla, reserva de objetos |
| 14 | [Escenas generadas por código](14-escenas-generadas.md) | Scripts de herramientas, modo headless, guardar escenas desde código |
| 15 | [Pruebas automáticas](15-pruebas.md) | Probar un juego sin abrirlo, tiempo fijo, dobles |
| 16 | [Exportar](16-exportar.md) | Presets, etiquetas de característica, versión Lite, builds automáticos |
| 17 | [Ejercicios](17-ejercicios.md) | Prácticas guiadas sobre el propio juego |
| — | [Glosario](glosario.md) | Términos de Godot y de videojuegos, y equivalencias con Unity |

## Requisitos

- **Godot 4.8** (la versión *console* en Windows, para ejecutar en modo headless las herramientas y las pruebas).
- El proyecto abierto en el editor de Godot (`project.godot` en la raíz).
- Opcional: Python 3 para el verificador de esta documentación.

## Convenciones

- Los enlaces como [LevelManager.gd:399](../../scripts/LevelManager.gd#L399) llevan a la línea exacta.
- Los bloques de código que salen del proyecto están copiados tal cual (una línea `# ...` indica que se ha
  recortado algo). Los ejemplos genéricos que no son del proyecto se dicen expresamente.
- En el texto, "Unity" se refiere al juego original y a su motor; "el port" es esta versión en Godot.
- Los comandos se escriben con `godot`; en Windows sustitúyelo por la ruta de `Godot_v4.8-stable_win64_console.exe`.

## Mantener esta documentación

La documentación la escribe y la mantiene la skill [documentar-juego](../../.claude/skills/documentar-juego/SKILL.md).
Tras cambiar código, comprueba que los fragmentos y los números de línea siguen siendo correctos:

```
python -I .claude/skills/documentar-juego/scripts/verificar_docs.py docs/tutorial
```

Todo el tutorial está también en un solo PDF, `docs/tutorial-cielito-lindo.pdf`. Para regenerarlo tras un cambio:

```
python -I .claude/skills/documentar-juego/scripts/generar_pdf.py
```
