# 14. Escenas generadas por código

> **Lo que aprenderás:**
> - Que las escenas `.tscn` también se pueden **construir desde código** y guardar.
> - Scripts de herramienta que extienden `SceneTree` y se ejecutan sin ventana (`--headless --script`).
> - `PackedScene.pack`, `ResourceSaver.save` y la propiedad `owner`.
> - Instancias editables y overrides.
> - Por qué este proyecto no edita `Main.tscn` a mano.
>
> **Ficheros:** [tools/construccion_comun.gd](../../tools/construccion_comun.gd), [tools/construir_main.gd](../../tools/construir_main.gd),
> [tools/construir_menus.gd](../../tools/construir_menus.gd), [tools/construir_prefabs_main.gd](../../tools/construir_prefabs_main.gd),
> [.port/notas.md](../../.port/notas.md)

## ¿Por qué generar escenas?

Lo normal en Godot es construir las escenas a mano en el editor. Pero este proyecto tenía un problema especial: había
que reproducir con exactitud cientos de objetos del original de Unity (posiciones, escalas, colores, textos, capas,
colliders...). Hacerlo a mano sería lento y propenso a errores, y cualquier corrección obligaría a repetirlo.

La solución fue **escribir programas que construyen las escenas**:

1. Una herramienta en Python (de la skill `unity2d-to-godot`) vuelca cada escena de Unity a JSON
   (`.port/tmp/Main.json`).
2. Un script de Godot lee ese JSON y crea los nodos equivalentes.
3. El script guarda el resultado como `.tscn`.

Por eso [notas.md](../../.port/notas.md) avisa: **`Main.tscn` no se edita a mano**. Si algo está mal, se corrige el
generador y se vuelve a ejecutar. Así el arreglo queda escrito y no se pierde al regenerar.

Esta idea va más allá de los ports: generar contenido con código (niveles procedurales, escenas de prueba, variantes
de enemigos) es una herramienta poderosa.

## Scripts que extienden `SceneTree`

Normalmente un script se pega a un nodo. Pero Godot puede ejecutar un script **como programa principal**, sin escena,
si ese script extiende `SceneTree` (o `MainLoop`):

```
godot --headless --path . --script res://tools/construir_main.gd
```

- `--headless`: sin ventana ni sonido. Ideal para herramientas y servidores de integración continua.
- `--path .`: la carpeta del proyecto.
- `--script ruta`: el script que hace de bucle principal.

El trabajo se hace en `_init` (o en `_initialize`), y se termina con `quit(código)`. Este es el esqueleto real del
generador de `Main`:

<!-- fuente: tools/construir_main.gd -->
```gdscript
extends "res://tools/construccion_comun.gd"
# ...
func _init() -> void:
	_nombre = "construir_main"
	if not _leeVolcado(VOLCADO):
		quit(1)
		return
	_raiz = Node2D.new()
	_raiz.name = "Main"

	_camara()
	_globalLight()
	_grid()
	_levelManager()
	_canvas(_go("InGameCanvas"))
# ...
	_jugador("CoPlayer")
	_jugador("Player")
	_referenciasJugador("CoPlayer")
	_referenciasJugador("Player")
	_godGoku()

	_guarda(SALIDA)
	print("construir_main: %s" % ("OK" if _errores == 0 else "%d ERRORES" % _errores))
	quit(1 if _errores else 0)
```

Fíjate en dos cosas:

- `extends "res://tools/construccion_comun.gd"`: se puede heredar de un script por su **ruta**, sin `class_name`. La
  parte común a todos los generadores (cámaras, lienzos, textos...) está en ese script base.
- El **código de salida**: 0 si todo fue bien, 1 si hubo errores. Así otro programa (o una persona en la terminal)
  sabe si la generación funcionó.

Un detalle importante: en este modo **no se cargan los autoloads**. Por eso [MenuItemRoll.gd](../../scripts/MenuItemRoll.gd)
busca `UnityInput` por ruta con `get_node_or_null` en vez de usar su nombre global: si no, el script no compilaría
al cargarlo un generador.

## Guardar un árbol de nodos como escena

Crear nodos desde código es lo de siempre (`Node2D.new()`, `add_child`...). Guardarlos como escena necesita dos
pasos:

<!-- fuente: tools/construccion_comun.gd -->
```gdscript
func _guarda(salida: String) -> void:
	_ponOwner(_raiz, _raiz)
	var ps := PackedScene.new()
	var err := ps.pack(_raiz)
	if err == OK:
		err = ResourceSaver.save(ps, salida)
	if err != OK:
		_error("no se guarda %s (%d)" % [salida, err])
	_raiz.free()
	_raiz = null
```

1. `PackedScene.pack(raiz)` "empaqueta" el árbol en un recurso de escena.
2. `ResourceSaver.save(recurso, ruta)` lo escribe en disco como `.tscn`.

Pero hay una trampa: `pack` **solo guarda los nodos cuyo `owner` es la raíz**. El `owner` es el nodo "dueño" de otro
dentro de una escena. Cuando construyes en el editor, se asigna solo; desde código, no. Si lo olvidas, guardas una
escena vacía. De ahí `_ponOwner`:

<!-- fuente: tools/construccion_comun.gd -->
```gdscript
func _ponOwner(nodo: Node, owner_: Node) -> void:
	for h in nodo.get_children():
		h.owner = owner_
		if h.scene_file_path == "":
			_ponOwner(h, owner_)
```

No se baja dentro de las **instancias** de otras escenas (`scene_file_path` no vacío): sus hijos pertenecen a su propia
escena y se guardan como referencia a ella, no copiados.

### Instancias con cambios: overrides

Los dos personajes de `Main` son instancias de `Player.tscn` con algunos cambios: el co-jugador activa su
`ColorController`, cada uno apunta al otro como `target`... Cambiar propiedades de la **raíz** de una instancia se
guarda sin más. Cambiar las de sus **hijos** requiere marcar la instancia como editable:

<!-- fuente: tools/construir_main.gd -->
```gdscript
	var p: Sprite2D = load(PREFABS + "Player.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
# ...
	if ov.has("Player (MonoBehaviour) :: m_Enabled"):
		p.get_node("ColorController").set("enabled", int(ov["Player (MonoBehaviour) :: m_Enabled"]) == 1)
	_raiz.add_child(p)
	_raiz.set_editable_instance(p, true) # para guardar los overrides de los hijos (forma y ColorController)
```

- `instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)` crea la instancia "como en el editor", recordando que es una
  instancia para guardarla como tal.
- `set_editable_instance(p, true)` es la casilla *Hijos editables* del menú contextual del editor.

Es lo mismo que en Unity serían los *prefab overrides*.

## Los generadores del proyecto

| Script | Genera | Fuente |
|---|---|---|
| [construir_prefabs_main.gd](../../tools/construir_prefabs_main.gd) | Prefabs de `Main` (jugador, roca, demonio, puerta, efectos, brochas) y las texturas de las luces | Volcados de los prefabs |
| [construir_main.gd](../../tools/construir_main.gd) | [scenes/Main.tscn](../../scenes/Main.tscn) | `.port/tmp/Main.json` |
| [construir_menus.gd](../../tools/construir_menus.gd) | Logo, Title, Options, Language, intros, finales... | `.port/tmp/<Escena>.json` |
| [build_tilemaps.gd](../../.claude/skills/unity2d-to-godot/scripts/godot/build_tilemaps.gd) | [Main_tilemaps.tscn](../../assets/Tilemaps/Main_tilemaps.tscn) y su `TileSet` | `.port/tilemaps/*.json` |

Algunas conversiones que hacen, y que resumen bien las diferencias entre los dos motores:

- **Orden de dibujo**: Unity usa *sorting layers* y un orden dentro de cada una; el generador lo convierte en
  `z_index = índice de capa × 100 + orden`. Por eso el prefab del jugador tiene `z_index = 800`.
- **Un `SpriteRenderer` con color** → `self_modulate` (que no afecta a los hijos, como en Unity; `modulate` sí les
  afectaría).
- **Un collider** → un cuerpo hijo: `Area2D` si es trigger, `AnimatableBody2D` si el `Rigidbody2D` es Kinematic, `StaticBody2D` si no hay `Rigidbody2D`.
- **Un `GameObject` inactivo** → nodo con `visible = false` y `process_mode` desactivado.
- **Un tag** → un grupo.

Cuando algo no tiene traducción directa (luces 2D con una forma concreta), el generador crea el recurso: dibuja la
textura de la luz pixel a pixel en una `Image` y la guarda como PNG ([construir_prefabs_main.gd:535](../../tools/construir_prefabs_main.gd#L535)).

## Pruébalo tú

1. Abre [scenes/Main.tscn](../../scenes/Main.tscn) con un editor de texto y busca `[node name="Player"`. Compara
   las propiedades con lo que hace `_jugador` en el generador.
2. Escribe tu propio script de herramienta: crea `tools/hola.gd` con

   ```gdscript
   # Ejemplo genérico, no del proyecto
   extends SceneTree

   func _init() -> void:
   	var raiz := Node2D.new()
   	raiz.name = "Hola"
   	var texto := Label.new()
   	texto.text = "Hola, Godot"
   	raiz.add_child(texto)
   	texto.owner = raiz
   	var ps := PackedScene.new()
   	ps.pack(raiz)
   	ResourceSaver.save(ps, "res://hola.tscn")
   	raiz.free()
   	quit()
   ```

   Ejecútalo con `godot --headless --path . --script res://tools/hola.gd` y abre `hola.tscn` en el editor. Prueba a
   quitar la línea del `owner` y mira qué se guarda. Después borra los dos ficheros.

## Resumen

- Las escenas se pueden construir y guardar desde código: `PackedScene.pack` + `ResourceSaver.save`.
- Un script que extiende `SceneTree` es un programa; `--headless --script` lo ejecuta sin ventana.
- Sin `owner`, un nodo no se guarda.
- `GEN_EDIT_STATE_INSTANCE` y `set_editable_instance` guardan instancias con cambios en sus hijos.
- En este proyecto, las escenas generadas se corrigen en su generador, nunca a mano.

Siguiente: [15. Pruebas automáticas](15-pruebas.md).
