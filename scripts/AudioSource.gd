## Emulador mínimo de AudioSource de Unity (design D8), lo justo para AudioManager.
## Dos AudioStreamPlayer en el mismo bus: uno para `clip` (Play/PlayDelayed/Stop) y otro con
## AudioStreamPolyphonic para PlayOneShot, que permite varios disparos a la vez con su propio volumen.
## `pitch` se aplica a los dos, también a lo que ya suena, como en Unity.
class_name AudioSource
extends Node

## Clip que reproduce Play()
var clip: AudioStream
## Si es true, Play() repite el clip sin fin (en Unity manda sobre el ajuste del clip)
var loop: bool = false
## Tono y velocidad; 1 es el normal
var pitch: float = 1.0:
	set(valor):
		pitch = valor
		if _jugador_clip != null:
			_jugador_clip.pitch_scale = maxf(valor, 0.01)
			_jugador_disparos.pitch_scale = maxf(valor, 0.01)
## Bus de salida (equivale a outputAudioMixerGroup)
var outputBus: StringName = &"Master":
	set(valor):
		outputBus = valor
		if _jugador_clip != null:
			_jugador_clip.bus = valor
			_jugador_disparos.bus = valor

## True desde Play()/PlayDelayed() hasta que el clip termina o se llama a Stop() (no cuenta los one-shots)
var isPlaying: bool:
	get:
		return _pendiente or (_jugador_clip != null and _jugador_clip.playing)

var _jugador_clip: AudioStreamPlayer
var _jugador_disparos: AudioStreamPlayer
var _disparos: AudioStreamPlaybackPolyphonic
var _pendiente: bool = false
var _ids_disparos: Array = []
var _turno: int = 0 # invalida un PlayDelayed anterior al llamar a Play/PlayDelayed/Stop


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
	pitch = pitch
	outputBus = outputBus


## Reproduce `clip` desde el principio (si ya sonaba, empieza de nuevo).
func Play() -> void:
	_turno += 1
	_pendiente = false
	_empezar_clip()


## Reproduce `clip` tras `delay` segundos (sin depender de Engine.time_scale, como el audio de Unity).
func PlayDelayed(delay: float) -> void:
	_turno += 1
	if delay <= 0.0:
		_pendiente = false
		_empezar_clip()
		return
	_jugador_clip.stop()
	_pendiente = true
	var turno := _turno
	var temporizador := get_tree().create_timer(delay, true, false, true)
	temporizador.timeout.connect(func():
		if turno == _turno and _pendiente:
			_pendiente = false
			_empezar_clip())


## Para el clip y los one-shots que estén sonando.
func Stop() -> void:
	_turno += 1
	_pendiente = false
	_jugador_clip.stop()
	#sin mirar playing: fuera del árbol (al cerrar el juego) es false pero la reproducción sigue en pausa en el
	#AudioServer y, sin stop, queda sin liberar al salir
	_jugador_disparos.stop()
	_disparos = null
	_ids_disparos.clear()


## Reproduce `unClip` una vez, sin cortar lo que ya suena en esta fuente.
## `volumeScale` escala el volumen del disparo (1 = completo).
func PlayOneShot(unClip: AudioStream, volumeScale: float = 1.0) -> void:
	if unClip == null:
		return
	if not is_inside_tree():
		push_warning("AudioSource: PlayOneShot fuera del árbol")
		return
	if _disparos == null or not _jugador_disparos.playing:
		_jugador_disparos.play()
		_disparos = _jugador_disparos.get_stream_playback()
	var volumen_db := linear_to_db(volumeScale) if volumeScale > 0.0 else -80.0
	var id := _disparos.play_stream(unClip, 0.0, volumen_db)
	if id != AudioStreamPlaybackPolyphonic.INVALID_ID:
		_ids_disparos = _ids_disparos.filter(func(i): return _disparos.is_stream_playing(i))
		_ids_disparos.append(id)


## Número de one-shots sonando ahora mismo (para las pruebas).
func OneShotsSonando() -> int:
	if _disparos == null:
		return 0
	return _ids_disparos.filter(func(i): return _disparos.is_stream_playing(i)).size()


func _empezar_clip() -> void:
	if clip == null:
		_jugador_clip.stop()
		return
	_jugador_clip.stream = _clip_con_bucle(clip, loop)
	_jugador_clip.play()


## Copia del clip con el bucle de la fuente; la copia comparte los datos de audio con el original.
static func _clip_con_bucle(original: AudioStream, conBucle: bool) -> AudioStream:
	if "loop" in original:
		if original.loop == conBucle:
			return original
		var copia: AudioStream = original.duplicate()
		copia.loop = conBucle
		return copia
	return original # WAV y otros: el bucle se emula en _al_terminar_clip


func _al_terminar_clip() -> void:
	# Para los clips sin propiedad `loop` (WAV), el bucle se hace volviendo a empezar.
	if loop and not ("loop" in _jugador_clip.stream):
		_jugador_clip.play()
