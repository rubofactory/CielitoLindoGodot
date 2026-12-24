# 9. Audio

> **Lo que aprenderás:**
> - Los buses de audio de Godot: mezclar por categorías.
> - `AudioStreamPlayer` y cómo reproducir varios sonidos a la vez con `AudioStreamPolyphonic`.
> - Un gestor de audio global con una API de funciones estáticas.
> - Variación de tono para que los sonidos repetidos no cansen.
> - Música en bucle que sobrevive al cambio de escena.
>
> **Ficheros:** [AudioManager.gd](../../scripts/AudioManager.gd), [AudioSource.gd](../../scripts/AudioSource.gd),
> [AudioManager.tscn](../../scenes/autoload/AudioManager.tscn), [default_bus_layout.tres](../../default_bus_layout.tres)

## Los buses: la mesa de mezclas

En Godot, todo sonido sale por un **bus**: un canal de una mesa de mezclas virtual con su propio volumen y sus
efectos (reverberación, compresión...). Todos los buses acaban en el bus `Master`. Se editan en el panel *Audio* de
la parte inferior del editor y se guardan en [default_bus_layout.tres](../../default_bus_layout.tres).

Cielito Lindo tiene un bus por categoría de sonido: `Music`, `Rock`, `Terrain`, `Demon`, `Death`, `Saint`, `UI`,
`GodGoku`, `Logo`, `Gargoyle` y `Door`. Así se puede ajustar el volumen de, por ejemplo, todos los gritos de demonio
sin tocar los ficheros. Si algún día el juego tiene un menú de "volumen de música" y "volumen de efectos", bastará con
cambiar el volumen de los buses:

```gdscript
# Ejemplo genérico, no del proyecto
var bus := AudioServer.get_bus_index("Music")
AudioServer.set_bus_volume_db(bus, linear_to_db(0.5))   # música a la mitad
```

El volumen se mide en **decibelios** (dB), una escala logarítmica: 0 dB es el volumen original, −6 dB es más o menos
la mitad de amplitud, −80 dB es silencio. `linear_to_db` y `db_to_linear` convierten entre escalas.

## Reproducir un sonido

El nodo básico es `AudioStreamPlayer` (sin posición; para sonido posicional existen `AudioStreamPlayer2D` y `3D`):

```gdscript
# Ejemplo genérico, no del proyecto
var reproductor := AudioStreamPlayer.new()
reproductor.stream = load("res://assets/Audio/algo.ogg")
reproductor.bus = &"UI"
add_child(reproductor)
reproductor.play()
```

Un `AudioStreamPlayer` reproduce **un** sonido a la vez: si llamas a `play()` mientras suena, vuelve a empezar. Para
efectos que se pueden solapar (dos demonios gritando a la vez) hace falta otra cosa: `AudioStreamPolyphonic`, un
"stream" que permite lanzar varios sonidos sobre el mismo reproductor.

## `AudioSource`: un reproductor con dos modos

Unity distingue entre `audioSource.Play()` (el clip de la fuente, que se reinicia) y `audioSource.PlayOneShot(clip)`
(un disparo que se suma a lo que suena). El juego usa los dos según el sonido. [AudioSource.gd](../../scripts/AudioSource.gd)
emula esa fuente con dos reproductores en el mismo bus:

<!-- fuente: scripts/AudioSource.gd -->
```gdscript
func _init() -> void:
	_jugador_clip = AudioStreamPlayer.new()
	_jugador_clip.name = "Clip"
	_jugador_clip.finished.connect(_al_terminar_clip)
	add_child(_jugador_clip)
	_jugador_disparos = AudioStreamPlayer.new()
	_jugador_disparos.name = "OneShots"
	var poli := AudioStreamPolyphonic.new()
	poli.polyphony = 32
	_jugador_disparos.stream = poli
	add_child(_jugador_disparos)
```

Y así se lanza un disparo sobre el reproductor polifónico:

<!-- fuente: scripts/AudioSource.gd -->
```gdscript
	if _disparos == null or not _jugador_disparos.playing:
		_jugador_disparos.play()
		_disparos = _jugador_disparos.get_stream_playback()
	var volumen_db := linear_to_db(volumeScale) if volumeScale > 0.0 else -80.0
	var id := _disparos.play_stream(unClip, 0.0, volumen_db)
```

- El reproductor polifónico se pone en marcha una vez (`play()`) y luego se le piden sonidos con `play_stream`.
- `get_stream_playback()` devuelve el objeto que controla la reproducción en curso.
- Admite hasta 32 sonidos a la vez (`polyphony`).

### Música en bucle

Que una música se repita depende del fichero: los `.ogg` y `.mp3` tienen una propiedad `loop`. Pero en Unity es la
**fuente** la que decide (`audioSource.loop = true`), así que el port hace una copia del stream con el bucle que pida
la fuente:

<!-- fuente: scripts/AudioSource.gd -->
```gdscript
static func _clip_con_bucle(original: AudioStream, conBucle: bool) -> AudioStream:
	if "loop" in original:
		if original.loop == conBucle:
			return original
		var copia: AudioStream = original.duplicate()
		copia.loop = conBucle
		return copia
	return original # WAV y otros: el bucle se emula en _al_terminar_clip
```

`"loop" in original` pregunta si el objeto tiene esa propiedad. `duplicate()` copia el recurso: los datos de audio se
comparten, solo cambia la propiedad. Así no se modifica el recurso original, que otros podrían usar sin bucle
(recuerda el aviso sobre recursos compartidos del capítulo [2](02-conceptos-de-godot.md)).

## `AudioManager`: una API para todo el juego

El autoload [AudioManager.gd](../../scripts/AudioManager.gd) crea una `AudioSource` por categoría, cada una en su bus:

<!-- fuente: scripts/AudioManager.gd -->
```gdscript
	musicSource = _crearFuente("musicSource", musicGroup)
	logoSource = _crearFuente("logoSource", logoGroup)
	rockSource = _crearFuente("rockSource", rockGroup)
```

Y ofrece una función estática por cada sonido del juego. Quien quiere un sonido no sabe nada de reproductores ni de
buses, solo pide lo que quiere:

```gdscript
AudioManager.PlayMenuClip()        # en los menús
AudioManager.PlayDoorOpen()        # al cruzar una puerta
AudioManager.PlayLevelMusic()      # al empezar un nivel
```

Todas siguen la misma forma, con una protección por si no hay gestor (por ejemplo, en una prueba que no lo carga):

<!-- fuente: scripts/AudioManager.gd -->
```gdscript
static func PlayDoorOpen() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.doorSource.pitch = randf_range(0.8, 1.2)
	instance.doorSource.PlayOneShot(instance.doorOpenClip)
```

> **Diseño de software.** Centralizar el audio así tiene tres ventajas: los clips se asignan en un solo sitio (la
> escena [AudioManager.tscn](../../scenes/autoload/AudioManager.tscn)), cambiar un sonido no obliga a buscar quién lo
> usa, y la música sigue sonando al cambiar de escena porque el reproductor vive en un autoload.

### Variación de tono

¿Has notado que en muchos juegos el mismo sonido repetido (pasos, golpes) suena un poco distinto cada vez? Es un
truco barato: cambiar el **tono** (`pitch`) al azar en un margen pequeño. `randf_range(0.8, 1.2)` sube o baja hasta
un 20 %. Sin esto, los pasos de Muerte sonarían como una ametralladora:

<!-- fuente: scripts/AudioManager.gd -->
```gdscript
	instance.deathSource.pitch = randf_range(0.9, 1.1)
```

El tono también cambia la velocidad. En el modo arcade, cuando quedan menos de 10 segundos, la música se acelera a
`pitch = 1.1` para crear tensión ([LevelManager.gd:1264](../../scripts/LevelManager.gd#L1264)).

### Cuándo `Play` y cuándo `PlayOneShot`

- **`PlayOneShot`** para lo que se puede solapar: golpes, gritos, el clic del menú.
- **`Play`** (que reinicia) para lo que no debe acumularse: la música, el sonido de "puerta bloqueada" si pulsas
  repetidamente, el de aterrizar (que el personaje pide varias veces seguidas al tocar suelo y solo debe oírse una).

### Audio que no se para con la pausa

<!-- fuente: scripts/AudioManager.gd -->
```gdscript
	process_mode = Node.PROCESS_MODE_ALWAYS
```

`PROCESS_MODE_ALWAYS` hace que el nodo siga procesándose aunque el juego esté en pausa (`get_tree().paused = true`).
Para la música de un menú de pausa es justo lo que quieres.

## Pruébalo tú

1. Abre el panel *Audio* del editor y baja el bus `Demon` a −20 dB. Golpea un demonio: el grito suena más bajo, pero
   el golpe de guadaña (bus `Death`) no cambia.
2. En `PlayDemonScream`, cambia el margen a `randf_range(0.5, 2.0)`. Los gritos se vuelven cómicos. El margen
   pequeño es el que da variedad sin que se note.
3. Ejecuta `godot --headless --path . --script res://tests/test_audio.gd`.

## Resumen

- Los buses agrupan sonidos para mezclarlos; el volumen va en decibelios.
- `AudioStreamPlayer` reproduce un sonido; `AudioStreamPolyphonic` permite solaparlos.
- Un autoload con una función por sonido desacopla el juego de los detalles de audio.
- Variar el tono al azar es la forma más barata de dar vida a los sonidos repetidos.

Siguiente: [10. Interfaz y menús](10-interfaz-y-menus.md).
