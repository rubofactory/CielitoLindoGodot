# 15. Pruebas automáticas

> **Lo que aprenderás:**
> - Por qué un juego necesita pruebas automáticas, y qué se puede probar.
> - Escribir pruebas en Godot sin ningún plugin: scripts que extienden `SceneTree`.
> - Hacer las pruebas deterministas con `--fixed-fps`.
> - Preparar el escenario: niveles a medida, carpetas de datos propias, espías de sonido y dobles.
> - Esperar con `await` a que pase algo, y medir cuánto tarda.
> - Pruebas que necesitan ventana: capturas de pantalla.
>
> **Ficheros:** [tests/](../../tests/), [tests/ayuda_pruebas.gd](../../tests/ayuda_pruebas.gd),
> [tests/dobles_elementos.gd](../../tests/dobles_elementos.gd), [tests/test_puertas.gd](../../tests/test_puertas.gd),
> [SceneManager.gd](../../scripts/SceneManager.gd)

## Por qué probar un juego

Un juego es un sistema con muchas piezas que se afectan entre sí: cambiar la duración de una caída puede romper una
puerta, y cambiar una puerta puede romper el editor. Probar a mano cada cosa tras cada cambio es imposible. Las
**pruebas automáticas** son programas que juegan por ti y comprueban que el resultado es el esperado.

En un port hay además una razón especial: cada prueba fija un comportamiento medido en el original (por ejemplo, "la
puerta de origen se cierra a los 0,18 s"). Si un cambio lo altera, la prueba lo detecta.

El proyecto tiene más de 50 pruebas, una por área: movimiento, rocas, demonios, puertas, audio, menús, persistencia,
editor, arcade, exportación...

## La forma de una prueba

Godot no trae un sistema de pruebas, y existen plugins (GUT, gdUnit4). Este proyecto no usa ninguno: cada prueba es un
script que extiende `SceneTree`, igual que los generadores del [capítulo 14](14-escenas-generadas.md). Se ejecuta así:

```
godot --headless --path . --fixed-fps 50 --script res://tests/test_puertas.gd
```

Y tiene siempre la misma forma:

<!-- fuente: tests/test_puertas.gd -->
```gdscript
extends SceneTree

const NOMBRE := "puertas"
# ...
var fallos := 0
# ...
func comprueba(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		printerr("FALLO: ", msg)
# ...
func _initialize() -> void:
	main = await AyudaPruebas.abreMain(self, NOMBRE)
	carpeta = "user://tests/" + NOMBRE
	pl = main.get_node("Player")

	await _viaje()
	await _destinoOcupado()
	await _escaleraDelanteDeLaPuerta()
	await _unaSolaPuerta()
	await _contadorDelTrigger()

	await AyudaPruebas.cierra(self, main)
	print("test_puertas: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)
```

- `_initialize` es el punto de entrada (se llama cuando el árbol está listo; a diferencia de `_init`, ya se puede
  añadir nodos al `root`).
- `comprueba` no detiene la prueba al fallar: cuenta el fallo y escribe un mensaje que explica qué se esperaba. Así
  una ejecución muestra **todos** los problemas, no solo el primero.
- Un caso por función (`_viaje`, `_destinoOcupado`...), cada uno con un comentario que dice qué comprueba.
- Al final, `OK` o `N FALLOS` y código de salida 0 o 1.

Y aquí sí se cargan los autoloads, porque el script se ejecuta dentro del proyecto. Por eso la prueba puede usar
`GameManager`, `AudioManager`, etc.

## Deterministas: `--fixed-fps 50`

Una prueba que a veces falla y a veces no es peor que no tener prueba. El enemigo es el tiempo: en una máquina lenta
pasan menos fotogramas por segundo y las cosas ocurren en momentos distintos.

`--fixed-fps 50` hace que Godot **finja** que cada fotograma dura exactamente 1/50 s, sin importar lo que tarde de
verdad. Con 50 coincide además con la física (50 Hz, [capítulo 4](04-tiempo-y-bucle.md)): un fotograma, un paso de
física. El resultado es idéntico en cualquier ordenador, y además la prueba va tan rápido como pueda la CPU: medio
minuto de juego puede ejecutarse en unos segundos.

## Preparar el escenario

[ayuda_pruebas.gd](../../tests/ayuda_pruebas.gd) reúne lo que todas las pruebas necesitan. Lo más importante:

### No tocar los datos del jugador

Las pruebas guardan progreso y preferencias. Si usaran los ficheros reales, borrarían la partida de quien las ejecute.
Cada prueba usa su propia carpeta, vacía al empezar:

<!-- fuente: tests/ayuda_pruebas.gd -->
```gdscript
static func carpetaDeDatos(nombre: String) -> String:
	var carpeta := "user://tests/" + nombre
	var abs := ProjectSettings.globalize_path(carpeta)
	if DirAccess.dir_exists_absolute(abs):
		for f in DirAccess.get_files_at(abs):
			DirAccess.remove_absolute(abs.path_join(f))
	DirAccess.make_dir_recursive_absolute(abs)
	PersistenceManager.instance.ConfigurarCarpetas(carpeta, "")
	return carpeta
```

Esto solo es posible porque `PersistenceManager` permite **configurar** sus carpetas en vez de tenerlas fijas en el
código. Diseñar el código para que se pueda probar es parte del trabajo.

### Niveles a medida

Para probar una puerta no hace falta buscar un nivel del juego que tenga una: la prueba escribe el suyo. `cargaNivel`
recibe un diccionario `celda → código`, lo convierte en un CSV, lo guarda como nivel de usuario y lo carga como si
viniera del editor:

<!-- fuente: tests/test_puertas.gd -->
```gdscript
func _viaje() -> void:
	await carga({Vector2i(5, 8): "PL", A: "DR", B: "DR"})
```

Jugador en (5, 8), dos puertas en `A` y `B`, y una fila de plataforma debajo que añade `carga`. Un nivel mínimo que
solo contiene lo que se quiere probar. El **editor de niveles se convierte en herramienta de pruebas**: el mismo
formato de datos sirve para las dos cosas.

### Espías y dobles

- **Espías de sonido**: `abreMain` sustituye las fuentes de audio por `EspiaSonido`, que no suena pero **apunta** qué
  se le pidió. Así la prueba puede preguntar "¿sonó la puerta una vez?" sin altavoces.
- **Dobles**: en [dobles_elementos.gd](../../tests/dobles_elementos.gd), versiones falsas de rocas, terreno y NPC que
  solo apuntan las llamadas que reciben. Sirven para probar al personaje **aislado**: ¿llamó a `MoveToRight(1)` al
  golpear la roca? Sin que la roca de verdad se mueva y complique la prueba.

<!-- fuente: tests/dobles_elementos.gd -->
```gdscript
class Roca extends Sprite2D:
	var llamadas: Array = []

	func MoveToRight(celdas: int) -> void:
		llamadas.append(["MoveToRight", celdas])
```

Funciona por el *duck typing* de GDScript: el personaje llama a `MoveToRight` sobre lo que haya en la celda, sin
preguntar su clase.

- **Escenas que solo se registran**: con `SceneManager.soloRegistrar = true`, `LoadScene` apunta la escena pedida en
  vez de cambiar de escena. Así se prueba "al acabar el nivel 200 se pide la escena `Ending10`" sin salir de la prueba.

<!-- fuente: scripts/SceneManager.gd -->
```gdscript
static func LoadScene(sceneName: String) -> void:
	ultimaEscenaPedida = sceneName
	escenasPedidas.append(sceneName)
	if soloRegistrar:
		return
```

## Actuar y esperar

Una prueba simula la entrada con `Input.action_press("UpArrow")` y después **espera** con `await`. Para "esperar a que
pase algo, y saber cuánto tardó", el proyecto usa este patrón:

<!-- fuente: tests/test_puertas.gd -->
```gdscript
func hasta(cond: Callable, maxFrames: int = 200) -> float:
	var t0 := GameManager.time
	var n := 0
	while not cond.call() and n < maxFrames:
		await process_frame
		n += 1
	return GameManager.time - t0
```

Recibe una condición como `Callable` (una función anónima), espera fotograma a fotograma hasta que se cumpla (con un
máximo para no colgarse si nunca pasa) y devuelve el tiempo transcurrido. Con eso se comprueban tiempos con un margen:

<!-- fuente: tests/test_puertas.gd -->
```gdscript
	var t := await hasta(func(): return puerta(0).animator.current_animation == "DoorClosed")
	entre(t, 0.16, 0.22, "viaje: la puerta de origen se cierra al acabar su animación (0,18 s)")
```

Fíjate en que el mensaje dice el valor esperado y por qué. Cuando una prueba falla meses después, ese mensaje es lo
único que tendrás.

### Comprobar que no sale ningún error

Un error de GDScript en tiempo de ejecución (por ejemplo, llamar a un método sobre `null`) no detiene el juego: se
escribe en el registro y la función se aborta. Una prueba que solo mira posiciones puede pasar sin enterarse. Para
detectarlo, Godot permite añadir un **`Logger`** propio con `OS.add_logger`: recibe cada error del motor y de los
scripts mientras está añadido. [test_rocas.gd](../../tests/test_rocas.gd#L257) define uno que solo los apunta:

<!-- fuente: tests/test_rocas.gd -->
```gdscript
class RegistroErrores extends Logger:
	var errores: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		errores.append("%s:%d %s %s %s" % [file, line, function, code, rationale])
```

La prueba lo añade justo antes de pulsar la tecla, lo quita después y comprueba que `errores` está vacío. Así un
fallo silencioso se convierte en un `FALLO` con el fichero y la línea del error.

## Pruebas con ventana

Algunas cosas no se pueden probar sin pantalla: el cursor del ratón, el tamaño de la ventana, cómo se ve el juego.
Las pruebas `test_capturas_*`, `test_pantalla` y `test_cursor` se ejecutan **sin** `--headless`. Las de capturas
guardan imágenes del juego (`root.get_texture().get_image()` + `save_png`) en la carpeta de usuario para
compararlas a ojo con el original de Unity.

No todo se automatiza: comprobar que "se ve igual" sigue necesitando ojos humanos. Pero tener las capturas generadas
de forma repetible ahorra mucho trabajo.

## Pruébalo tú

1. Ejecuta `test_puertas.gd` con el comando de arriba. Después cambia el bloqueo de 0,5 s tras cruzar una puerta
   (`blockMovement(0.5)` en [PlayerMovementCR.gd:726](../../scripts/PlayerMovementCR.gd#L726)) a `1.0` y vuelve a
   ejecutarla: verás el mensaje de fallo. Deshaz el cambio.
2. Ejecútala sin `--fixed-fps 50`. ¿Pasa? ¿Siempre?
3. Escribe una prueba nueva, `tests/test_mi_prueba.gd`, que abra `Main` con `AyudaPruebas.abreMain`, cargue un nivel
   con un jugador encima de una escalera (`L`) y compruebe que al pulsar `UpArrow` durante un segundo su posición `y`
   ha bajado (en Godot, subir es restar en Y). Copia la estructura de `test_puertas.gd`.

## Resumen

- Una prueba es un script que extiende `SceneTree`: `_initialize`, casos con `comprueba` y `quit(0 o 1)`.
- `--fixed-fps 50` hace las pruebas deterministas y rápidas.
- Datos en carpetas propias, niveles mínimos a medida, espías de sonido y dobles para aislar.
- `await` + una condición + un máximo de fotogramas: esperar y medir.
- Un `Logger` con `OS.add_logger` atrapa los errores que no detienen el juego.
- Lo visual se prueba con ventana y capturas.

Siguiente: [16. Exportar el juego](16-exportar.md).
