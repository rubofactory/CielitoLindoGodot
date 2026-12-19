## Audio (spec audio, design D8).
## Uso: godot --headless --path . --script res://tests/test_audio.gd
## En headless el driver de audio es Dummy, pero los AudioStreamPlayer avanzan igual.
extends SceneTree

const BUSES := {"Master": -0.3976, "Music": -16.8181, "Rock": -0.3976, "Terrain": 0.0, "Demon": 0.0, "Death": 0.0,
	"Saint": 0.0, "UI": 0.0, "GodGoku": 0.0, "Logo": -6.5566, "Gargoyle": 0.0, "Door": 0.0}
var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	# 8.1 Buses
	_igual(AudioServer.bus_count, BUSES.size(), "número de buses")
	for nombre in BUSES:
		var i := AudioServer.get_bus_index(nombre)
		_comprobar(i >= 0, "existe el bus " + nombre)
		if i < 0:
			continue
		_comprobar(absf(AudioServer.get_bus_volume_db(i) - BUSES[nombre]) < 0.0001, "volumen de %s = %s" % [nombre, AudioServer.get_bus_volume_db(i)])
		if nombre != "Master":
			_igual(AudioServer.get_bus_send(i), &"Master", "salida de " + nombre)
			_igual(AudioServer.get_bus_effect_count(i), 0, "sin efectos en " + nombre)

	var am := AudioManager.instance
	_comprobar(am != null and am.get_parent() == root and am.name == "AudioManagerSingleton", "autoload AudioManagerSingleton con instance")

	# 8.2 Emulador de AudioSource
	var fuente := AudioSource.new()
	fuente.outputBus = &"UI"
	root.add_child(fuente)
	var corto: AudioStream = load("res://assets/Audio/UI/uisound.mp3")
	fuente.PlayOneShot(corto)
	await _esperar(0.05)
	fuente.PlayOneShot(corto, 0.25)
	await _esperar(0.05)
	_igual(fuente.OneShotsSonando(), 2, "dos PlayOneShot seguidos suenan a la vez")
	_igual(fuente.isPlaying, false, "isPlaying no cuenta los one-shots")

	fuente.clip = load("res://assets/Audio/Music/Rolemusic - Ants.mp3")
	fuente.loop = true
	fuente.Play()
	await _esperar(0.3)
	var pos := _posicion_clip(fuente)
	_comprobar(pos > 0.1, "el clip avanza (%.2f)" % pos)
	fuente.Play()
	await _esperar(0.05)
	_comprobar(_posicion_clip(fuente) < pos, "Play reinicia el clip (%.2f < %.2f)" % [_posicion_clip(fuente), pos])
	_igual(_jugador(fuente, "Clip").stream.loop, true, "loop de la fuente en el clip")
	_igual(fuente.clip.loop, true, "el recurso original no cambia")
	fuente.loop = false
	fuente.Play()
	_igual(_jugador(fuente, "Clip").stream.loop, false, "loop = false aunque el clip se importó con bucle")
	_igual(fuente.clip.loop, true, "el recurso original sigue con bucle")
	fuente.pitch = 1.2
	_igual(_jugador(fuente, "Clip").pitch_scale, 1.2, "pitch en el clip")
	_igual(_jugador(fuente, "OneShots").pitch_scale, 1.2, "pitch en los one-shots")
	_igual(_jugador(fuente, "Clip").bus, &"UI", "bus del clip")
	_igual(_jugador(fuente, "OneShots").bus, &"UI", "bus de los one-shots")
	fuente.Stop()
	_igual(fuente.isPlaying, false, "Stop para el clip")
	_igual(fuente.OneShotsSonando(), 0, "Stop para los one-shots")

	fuente.pitch = 1.0
	fuente.clip = corto
	var t0 := Time.get_ticks_msec()
	fuente.PlayDelayed(0.5)
	_igual(_jugador(fuente, "Clip").playing, false, "PlayDelayed: no suena al momento")
	_igual(fuente.isPlaying, true, "PlayDelayed: isPlaying durante el retardo")
	while not _jugador(fuente, "Clip").playing and Time.get_ticks_msec() - t0 < 2000:
		await process_frame
	var retardo := (Time.get_ticks_msec() - t0) / 1000.0
	_comprobar(retardo >= 0.5 and retardo < 0.6, "PlayDelayed(0.5) empieza a los %.3f s" % retardo)
	fuente.PlayDelayed(0.3)
	fuente.Stop()
	await _esperar(0.4)
	_igual(_jugador(fuente, "Clip").playing, false, "Stop cancela un PlayDelayed pendiente")
	fuente.queue_free()

	# 8.3 AudioManager: clip, bus y tono de cada Play*
	_igual(am.musicSource.outputBus, &"Music", "bus de musicSource")
	_igual(am.logoSource.outputBus, &"Logo", "bus de logoSource")
	_igual(am.UISource.outputBus, &"UI", "bus de UISource")
	_igual(am.doorSource.outputBus, &"Door", "bus de doorSource")
	_igual(am.arcadeModeEndingClip.resource_path, "res://assets/Audio/Music/ArcadeEnding.ogg", "final arcade en OGG")
	_igual(am.closeCurtainClip.resource_path, "res://assets/Audio/UI/closeCurtain2.mp3", "clip de cerrar telón")
	var nulos := []
	for p in am.get_property_list():
		if p.name.ends_with("Clip") and p.type == TYPE_OBJECT and am.get(p.name) == null:
			nulos.append(p.name)
	_comprobar(nulos.is_empty(), "todos los clips asignados (faltan %s)" % [nulos])

	AudioManager.PlayTitleMusic()
	_igual(am.isPlayingTitleMusicClip, true, "PlayTitleMusic marca isPlayingTitleMusicClip")
	_igual(am.musicSource.clip, am.titleMusicClip, "PlayTitleMusic: clip")
	_igual(am.musicSource.loop, true, "PlayTitleMusic: bucle")
	AudioManager.PlayLevelEditorMusic()
	_igual(am.musicSource.clip, am.levelEditorMusicClip, "PlayLevelEditorMusic: clip")
	_igual(am.isPlayingTitleMusicClip, false, "otra música desmarca el título")
	AudioManager.PlayLevelMusic()
	_comprobar(am.musicClip.has(am.musicSource.clip), "PlayLevelMusic: clip de musicClip")
	AudioManager.SetLevelMusicPitch(1.2)
	_igual(am.musicSource.pitch, 1.2, "SetLevelMusicPitch")
	AudioManager.PlayGameOverMusic()
	_igual(am.musicSource.pitch, 1.0, "nueva música: tono 1")
	_igual(am.musicSource.clip, am.gameOverMusicClip, "PlayGameOverMusic: clip")
	AudioManager.PlayArcadeModeEnding()
	_igual(am.musicSource.clip, am.arcadeModeEndingClip, "PlayArcadeModeEnding: clip")
	AudioManager.StopMusicSource()
	_igual(am.musicSource.isPlaying, false, "StopMusicSource")

	var guardado := am.musicClip
	am.musicClip = []
	AudioManager.PlayLevelMusic() # solo avisa en el registro
	_igual(am.musicSource.isPlaying, false, "PlayLevelMusic sin pistas no suena")
	am.musicClip = guardado

	AudioManager.PlayLogo(0.0)
	_igual(am.logoSource.clip, am.logoClip, "PlayLogo: clip")
	_igual(am.logoSource.loop, false, "PlayLogo: sin bucle")

	for i in 20:
		AudioManager.PlayDemonScream()
		_comprobar(am.demonSource.pitch >= 0.8 and am.demonSource.pitch <= 1.2, "tono de grito de demonio")
		AudioManager.PlayGargoyleScream()
		_comprobar(am.gargoyleSource.pitch >= 0.8 and am.gargoyleSource.pitch <= 1.2, "tono de gárgola")
		AudioManager.PlayCelestialChorus()
		_comprobar(am.saintSource.pitch >= 0.8 and am.saintSource.pitch <= 1.2, "tono de coro")
		AudioManager.PlayDoorOpen()
		_comprobar(am.doorSource.pitch >= 0.8 and am.doorSource.pitch <= 1.2, "tono de puerta")
		AudioManager.PlayDeathImpactDemon()
		_comprobar(am.deathSource.pitch >= 0.9 and am.deathSource.pitch <= 1.1, "tono de guadaña")
		AudioManager.PlayDeathFootStepClip()
		_comprobar(am.deathSource.pitch >= 0.9 and am.deathSource.pitch <= 1.1, "tono de pasos")
		AudioManager.PlayDeathClimbing()
		_comprobar(am.deathSource.pitch >= 0.7 and am.deathSource.pitch <= 0.8, "tono de trepar")
	var tonos := {}
	for i in 5:
		AudioManager.PlayDemonScream()
		tonos[am.demonSource.pitch] = true
	_comprobar(tonos.size() > 1, "gritos seguidos con tonos distintos")

	AudioManager.PlayDoorBlocked()
	_igual(am.doorSource.pitch, 1.0, "PlayDoorBlocked: tono 1")
	_igual(am.doorSource.clip, am.doorBlockedClip, "PlayDoorBlocked: clip")
	_igual(am.doorSource.isPlaying, true, "PlayDoorBlocked usa Play")
	AudioManager.PlayDeathGrounding()
	_igual(am.deathSource.pitch, 1.0, "PlayDeathGrounding: tono 1")
	_igual(am.deathSource.clip, am.deathFootStepClip, "PlayDeathGrounding: clip")
	AudioManager.PlayGodGoku()
	_igual(am.godGokuSource.clip, am.godGokuClip, "PlayGodGoku: clip")
	_igual(am.godGokuSource.isPlaying, true, "PlayGodGoku usa Play")

	# One-shots: cada Play* añade un disparo en su fuente
	var casos := [
		[AudioManager.PlayRockHit, am.rockSource], [AudioManager.PlayScytheVSRockHit, am.rockSource],
		[AudioManager.PlayDemonSplash, am.demonSource], [AudioManager.PlayMenuClip, am.UISource],
		[AudioManager.PlayLevelUp, am.UISource], [AudioManager.PlayLevelCompleted, am.UISource],
		[AudioManager.PlayPenaltyOnTimeClip, am.UISource], [AudioManager.PlayGameOverClip, am.UISource],
		[AudioManager.PlayOpenCurtainClip, am.UISource], [AudioManager.PlayCloseCurtainClip, am.UISource]]
	for c in casos:
		var antes: int = c[1].OneShotsSonando()
		c[0].call()
		_igual(c[1].OneShotsSonando(), antes + 1, "%s añade un disparo en %s" % [c[0].get_method(), c[1].name])
	# el bucle de tonos ha llenado las 32 voces de deathSource; se vacía antes de contar
	am.deathSource.Stop()
	var terreno_antes := am.terrainSource.OneShotsSonando()
	var guadana_antes := am.deathSource.OneShotsSonando()
	AudioManager.PlayTerrainHit()
	_igual(am.terrainSource.OneShotsSonando(), terreno_antes + 1, "PlayTerrainHit: golpe de terreno")
	_igual(am.deathSource.OneShotsSonando(), guadana_antes + 1, "PlayTerrainHit: impacto de guadaña")

	# El audio sigue al cambiar de escena
	AudioManager.PlayTitleMusic()
	await _esperar(0.2)
	var antes_escena := _posicion_clip(am.musicSource)
	var escena := PackedScene.new()
	var nodo := Node.new()
	escena.pack(nodo)
	nodo.free()
	change_scene_to_packed(escena)
	await _esperar(0.2)
	_comprobar(am.musicSource.isPlaying and _posicion_clip(am.musicSource) > antes_escena, "la música sigue tras cambiar de escena")
	AudioManager.StopMusicSource()

	print("test_audio: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func _jugador(fuente: AudioSource, nombre: String) -> AudioStreamPlayer:
	return fuente.get_node(nombre)


func _posicion_clip(fuente: AudioSource) -> float:
	return _jugador(fuente, "Clip").get_playback_position()


func _esperar(segundos: float) -> void:
	await create_timer(segundos, true, false, true).timeout


func _igual(valor: Variant, esperado: Variant, texto: String) -> void:
	var ok: bool
	if valor is float and esperado is float:
		ok = absf(valor - esperado) < 0.0001
	else:
		ok = valor == esperado
	_comprobar(ok, "%s = %s (esperado %s)" % [texto, valor, esperado])


func _comprobar(ok: bool, texto: String) -> void:
	if not ok:
		_fallos += 1
		printerr("FALLO ", texto)
