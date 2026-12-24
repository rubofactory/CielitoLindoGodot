# 12. Modo arcade y efectos

> **Lo que aprenderás:**
> - Un modo de juego nuevo reutilizando todo lo anterior: contrarreloj, bonificaciones y penalizaciones.
> - Un temporizador con `Timer` que se reprograma cada segundo.
> - Recursos escasos (los truenos) como mecánica.
> - Efectos de luz con `CanvasModulate`, `PointLight2D` y capas que no les afectan.
> - Una estela con `Line2D` y propiedades con *setter*.
> - Pantallas de final y contadores.
>
> **Ficheros:** [LevelManager.gd](../../scripts/LevelManager.gd) (sección "Modo arcade"), [EstelaUnity.gd](../../scripts/EstelaUnity.gd),
> [UpdateCounters.gd](../../scripts/UpdateCounters.gd), [Main.tscn](../../scenes/Main.tscn)

## El modo arcade en una frase

Juegas los niveles en orden desde el 1, **contra el reloj**: empiezas con 30 segundos, cada nivel completado suma 31,
reiniciar resta 9, y si llegas a 0 es *game over*. Cada 10 niveles ganas un **trueno**, que lanza GodGoku y limpia la
pantalla. El progreso del modo historia no se toca.

Lo interesante es lo **poco** que hizo falta añadir: el mismo `Main`, los mismos niveles, el mismo personaje. Basta una
bandera, `GameManager.arcadeMode`, y unos cuantos `if` en el `LevelManager`. Diseñar sistemas reutilizables paga
dividendos cuando llega un modo nuevo.

> **Diseño.** Fíjate en los números: +31 por nivel y −9 por reinicio, aunque los rótulos dicen "+ 30" y "- 10". El
> comentario del código lo deja claro: es un ajuste de juego a propósito, un segundo de cortesía en cada lado
> ([LevelManager.gd:1169](../../scripts/LevelManager.gd#L1169)). Los rótulos redondos se leen mejor; los números
> reales afinan la dificultad.

## El temporizador

Un **`Timer`** es un nodo que cuenta un tiempo y emite `timeout`. El arcade usa uno de un solo disparo (`one_shot`),
creado al primer uso como hijo del `LevelManager`:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
func _timerDelArcade() -> Timer:
	if _timerArcade == null:
		_timerArcade = Timer.new()
		_timerArcade.name = "Invoke_updateTimer"
		_timerArcade.one_shot = true
		_timerArcade.timeout.connect(updateTimer)
		add_child(_timerArcade)
	return _timerArcade
```

Cada vez que salta, `updateTimer` resta un segundo, actualiza el marcador y **se vuelve a programar**:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
func updateTimer() -> void:
	if currentTimeInSeconds > 0:
		currentTimeInSeconds -= 1
	writeTimer(currentTimeInSeconds)
	if currentTimeInSeconds == 0:
		gameOver() #StartCoroutine: no se espera
		return
	if currentTimeInSeconds <= panicThreshold:
		AudioManager.SetLevelMusicPitch(1.1)
		timerTextAnimator.active = true
	else:
		AudioManager.SetLevelMusicPitch(1.0)
		paraAnimacionTimer()
	_timerDelArcade().start(1.0) #se vuelve a programar: así se ejecuta cada segundo
```

¿Por qué no un `Timer` en bucle (`one_shot = false`)? Funcionaría igual; reprogramarse es la traducción directa del
`Invoke` del original y deja claro el momento exacto en que se para (a los 0 segundos simplemente no se reprograma).
Pararlo es `stop()`: al completar un nivel el reloj se congela durante la transición y se reanuda con el nivel
siguiente.

### Tensión: el umbral de pánico

Por debajo de 10 segundos, dos cosas cambian a la vez: la música se acelera un 10 % y el marcador empieza a latir (su
`AnimationPlayer` se activa con `active = true`). El jugador no necesita mirar el número para saber que va mal. Es
**feedback redundante**: el mismo mensaje por dos canales, oído y vista.

### Textos que no se regeneran

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
func writeTimer(segundos: int) -> void:
	if textosTemporizador.is_empty():
		textosTemporizador.resize(100 * 60)
	segundos = clampi(segundos, 0, textosTemporizador.size() - 1)
	var texto := textosTemporizador[segundos]
	if texto == "":
		texto = str(segundos / 60) + ":" + "%02d" % (segundos % 60)
		textosTemporizador[segundos] = texto
	timerText.text = texto
```

`"%02d" % n` es **formato de cadenas**: un entero con dos cifras, rellenando con cero (`5` → `05`). El resultado se
guarda en una tabla para no crear el mismo texto dos veces. Es una micro-optimización heredada del original (allí
evitaba basura para el recolector de C#); en GDScript apenas importa, pero no molesta.

### El rótulo "+ 30"

Al ganar o perder tiempo aparece un rótulo verde o rojo que se desvanece. El fundido es una corrutina que baja el
alfa del color del texto cada fotograma ([LevelManager.gd:1248](../../scripts/LevelManager.gd#L1248)). Si llega otro
rótulo antes de que acabe, el anterior se corta con el contador de generación del capítulo
[4](04-tiempo-y-bucle.md). Para cambiar el color de un `Label` por código se usa `add_theme_color_override("font_color", color)`.

## GodGoku: el huevo de pascua

Con el combo (o la G en arcade, gastando un trueno) aparece **GodGoku**, cruza la pantalla de derecha a izquierda a
toda velocidad y los enemigos caen a su paso, mientras la luz de la escena parpadea como un estroboscopio.

Se lanzan **dos corrutinas a la vez**, sin esperarse entre ellas:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
static func GodGoku() -> void:
	AudioManager.PlayGodGoku()
	# moveGodGoku debe arrancar primero: coloca a GodGoku en su posición inicial antes de que el barrido lea su X
	instance.moveGodGoku(16.0, true) #StartCoroutine: no se esperan
	instance.godGokuSweepCR()
```

`moveGodGoku` mueve el sprite y parpadea la luz; `godGokuSweepCR` mira cada fotograma qué enemigos ha dejado atrás y
los golpea. Separar "lo que se ve" de "lo que hace" permite cambiar uno sin el otro.

El barrido golpea a los enemigos **junto a los que ya ha pasado** GodGoku, usando la X más a la izquierda alcanzada,
y reintenta en el siguiente fotograma a los que rechazan el golpe (una gárgola volando):

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
			if minGodGokuX <= _aUnity(npc.global_position).x + godGokuKillDistance:
				npc.GoToHeavenOrHell(-1) #GodGoku va de derecha a izquierda
				if npc.hit:
					pendientes.remove_at(i) #si lo rechaza (gárgola volando) se reintenta el próximo frame
```

El bucle recorre la lista **al revés** (`range(pendientes.size() - 1, -1, -1)`) porque va quitando elementos: si la
recorrieras hacia delante, al quitar uno te saltarías el siguiente. Es un error clásico que conviene recordar.

### Luz global y capas sin luz

Godot 2D tiene un sistema de luces: un **`CanvasModulate`** tiñe todo lo que se dibuja en su capa (es la "luz
ambiente"), y las **`PointLight2D`** iluminan zonas con una textura. Cada sprite elige con `light_mask` qué luces le
afectan. `Main` tiene un `CanvasModulate` blanco (neutro) y, en el nodo `Lightning`, una luz infernal que solo
ilumina el fondo y una luz celestial que empieza inactiva (lo detalla [notas.md](../../.port/notas.md)). La luz que
aparece cuando un santo sube al cielo es otra: una `PointLight2D` con forma de cono que el santo instancia
(`LuzAscensoCono`).

El estroboscopio de GodGoku cambia el `CanvasModulate` cada fotograma:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
		if strobe:
			var intensidad := randf_range(0.0, 1.5)
			luzGlobal.color = Color(intensidad, intensidad, intensidad)
		await get_tree().process_frame
```

Con valores por encima de 1 el color **aclara** la imagen (multiplica por más de uno). Pero GodGoku no debe
parpadear: tiene que verse siempre. La solución está en la escena: GodGoku vive en un **`CanvasLayer` propio**
("CapaSinLuzGlobal"), y un `CanvasModulate` solo afecta a la capa donde está:

<!-- fuente: scenes/Main.tscn -->
```ini
[node name="CapaSinLuzGlobal" type="CanvasLayer" parent="." unique_id=305281144]
layer = 0
follow_viewport_enabled = true
```

`follow_viewport_enabled = true` hace que esa capa siga a la cámara como si fuera mundo, aunque sea un `CanvasLayer`.
La interfaz, en sus propias capas, tampoco parpadea.

### La estela: `Line2D` con historia

GodGoku deja una estela. Godot tiene `Line2D`, una línea con grosor y degradado definida por una lista de puntos;
[EstelaUnity.gd](../../scripts/EstelaUnity.gd) la convierte en un rastro: añade un punto cuando el emisor se aleja lo
suficiente y quita los que tienen más de `time` segundos:

<!-- fuente: scripts/EstelaUnity.gd -->
```gdscript
	var emisor := (get_parent() as Node2D).global_position
	# Los vértices caducados salen por la cola
	while not _tiempos.is_empty() and _reloj - _tiempos[_tiempos.size() - 1] >= time:
		_tiempos.remove_at(_tiempos.size() - 1)
		_vertices.remove_at(_vertices.size() - 1)
	if _vertices.is_empty() or emisor.distance_to(_vertices[0]) > minVertexDistance:
		_vertices.insert(0, emisor)
		_tiempos.insert(0, _reloj)
```

Dos ideas útiles más:

- `top_level = true` en `_ready`: la línea ignora la transformación de su padre y sus puntos son **globales**. Si no,
  la estela entera se movería con GodGoku y no se quedaría atrás.
- `enabled` es una propiedad con **setter**: cada vez que se le asigna un valor se ejecuta código (ocultar y vaciar la
  estela).

<!-- fuente: scripts/EstelaUnity.gd -->
```gdscript
var enabled: bool = true:
	set(valor):
		enabled = valor
		visible = valor
		_vertices.clear()
		_tiempos.clear()
		clear_points()
```

Al terminar el cruce, GodGoku vuelve a la derecha con la estela desactivada, para que no se dibuje una raya de vuelta.

## Game over y finales

Si el tiempo llega a 0, [`gameOver`](../../scripts/LevelManager.gd#L1294) quita el control, devuelve la música a su
tono, suena el clip, espera 2 segundos, cierra el telón y carga `GameOver`. Si se completa el último nivel del
arcade, se carga `EndingArcadeMode`. Ambas escenas muestran los contadores de la partida con
[UpdateCounters.gd](../../scripts/UpdateCounters.gd), que los lee de las variables estáticas de `GameManager`: es otro
uso del estado global para pasar datos entre escenas.

En el modo historia, completar el nivel 200 con todos resueltos carga `Ending10` (o `Ending10Free` en la Lite, que
invita a comprar la versión completa). Los textos de las intros y los finales aparecen letra a letra, como una máquina
de escribir ([StoryTextI18n.gd](../../scripts/StoryTextI18n.gd)): un `await` de 0,07 s entre letra y letra.

## Pruébalo tú

1. Cambia `currentTimeInSeconds` inicial de 30 a 10 ([LevelManager.gd:1168](../../scripts/LevelManager.gd#L1168)) y
   juega el arcade: entras en pánico desde el primer segundo. ¿Es más divertido o solo más estresante?
2. Cambia el rango del estroboscopio a `randf_range(0.8, 1.2)`: el efecto casi desaparece. Los efectos fuertes deben
   usarse con cuidado (piensa en jugadores sensibles a los destellos).
3. Ejecuta `godot --headless --path . --fixed-fps 50 --script res://tests/test_arcade.gd` y `test_godgoku.gd`.

## Resumen

- Un modo nuevo puede ser una bandera y unos `if` si el resto del juego está bien separado.
- `Timer` de un disparo que se reprograma = un reloj por segundos fácil de parar.
- Feedback redundante (música + animación) para comunicar urgencia.
- `CanvasModulate` tiñe una capa; un `CanvasLayer` propio se libra de él.
- `Line2D` + `top_level` para estelas; propiedades con `set(valor)` para reaccionar a cambios.
- Para quitar elementos de una lista mientras la recorres, recórrela al revés.

Siguiente: [13. Editor de niveles](13-editor-de-niveles.md).
