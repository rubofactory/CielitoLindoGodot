## Port de AudioManager.cs: reproduce toda la música y los efectos de sonido del juego mediante métodos
## estáticos. Es el autoload "AudioManagerSingleton" (escena scenes/autoload/AudioManager.tscn, con los clips
## asignados como en la escena Logo del original).
## Crea en _ready una AudioSource por categoría de sonido, cada una con su bus, para que los sonidos de
## categorías distintas no se corten entre sí. Todos los métodos estáticos no hacen nada si no hay instancia.
class_name AudioManager
extends Node

## Instancia única que persiste entre escenas. Los métodos estáticos la usan para acceder a las fuentes y clips.
static var instance: AudioManager

## Sonido de la pantalla del logo. Se reproduce sin bucle con PlayLogo.
@export var logoClip: AudioStream
## Música en bucle de la pantalla de título y de los menús.
@export var titleMusicClip: AudioStream
## True mientras suena titleMusicClip. Lo leen las escenas de menús (PlayAudioForScene) para no reiniciar
## la música del título si ya está sonando.
@export var isPlayingTitleMusicClip: bool = false
## Músicas de fondo de los niveles; PlayLevelMusic elige una al azar.
@export var musicClip: Array[AudioStream] = []
## Música en bucle del editor de niveles.
@export var levelEditorMusicClip: AudioStream
## Música en bucle de la escena GameOver (fin de partida del modo arcade).
@export var gameOverMusicClip: AudioStream
## Música en bucle del final del modo arcade (EndingArcadeMode).
@export var arcadeModeEndingClip: AudioStream

# Efectos de sonido. Cada uno lo reproduce el método Play* con el mismo nombre;
# "death" es la Muerte, el personaje del jugador.
@export var rockClip: AudioStream
@export var scytheVSrockClip: AudioStream
@export var terrainClip: AudioStream
@export var splashDemonClip: AudioStream
@export var screamDemonClip: AudioStream
@export var screamGargoyleClip: AudioStream
@export var celestialChorusClip: AudioStream
@export var deathImpactDemonClip: AudioStream # Golpe de guadaña de la Muerte, no un sonido del demonio
@export var menuClip: AudioStream
@export var godGokuClip: AudioStream
@export var doorOpenClip: AudioStream
@export var doorBlockedClip: AudioStream
@export var penaltyOnTimeClip: AudioStream
@export var levelUpClip: AudioStream
@export var levelCompletedClip: AudioStream
@export var gameOverClip: AudioStream
@export var deathFootStepClip: AudioStream # Pasos de la Muerte; también se usa al trepar y al aterrizar
@export var openCurtainClip: AudioStream
@export var closeCurtainClip: AudioStream

# Buses a los que se envía cada fuente (equivalen a los AudioMixerGroup del Inspector)
@export var logoGroup: StringName = &"Logo"
@export var musicGroup: StringName = &"Music"
@export var rockGroup: StringName = &"Rock"
@export var terrainGroup: StringName = &"Terrain"
@export var demonGroup: StringName = &"Demon"
@export var saintGroup: StringName = &"Saint"
@export var gargoyleGroup: StringName = &"Gargoyle"
@export var deathGroup: StringName = &"Death"
@export var UIGroup: StringName = &"UI"
@export var godGokuGroup: StringName = &"GodGoku"
@export var doorGroup: StringName = &"Door"

# Fuentes de audio, una por categoría; se crean en _ready (los AddComponent del Awake)
var musicSource: AudioSource
var logoSource: AudioSource
var rockSource: AudioSource
var terrainSource: AudioSource
var demonSource: AudioSource
var gargoyleSource: AudioSource
var saintSource: AudioSource
var deathSource: AudioSource
var UISource: AudioSource
var godGokuSource: AudioSource
var doorSource: AudioSource


## Awake: singleton; si ya hay un AudioManager, este se destruye. El autoload ya persiste entre escenas.
func _ready() -> void:
	# Si ya existe otro AudioManager, destruye este: solo puede haber uno
	if instance != null and instance != self:
		queue_free()
		return

	# Este es el AudioManager actual y persiste entre cargas de escena
	instance = self
	# El audio sigue sonando aunque el árbol esté en pausa, como en Unity con Time.timeScale = 0
	process_mode = Node.PROCESS_MODE_ALWAYS

	musicSource = _crearFuente("musicSource", musicGroup)
	logoSource = _crearFuente("logoSource", logoGroup)
	rockSource = _crearFuente("rockSource", rockGroup)
	terrainSource = _crearFuente("terrainSource", terrainGroup)
	demonSource = _crearFuente("demonSource", demonGroup)
	gargoyleSource = _crearFuente("gargoyleSource", gargoyleGroup)
	deathSource = _crearFuente("deathSource", deathGroup)
	saintSource = _crearFuente("saintSource", saintGroup)
	UISource = _crearFuente("UISource", UIGroup)
	godGokuSource = _crearFuente("godGokuSource", godGokuGroup)
	doorSource = _crearFuente("doorSource", doorGroup)


## El AudioManager (autoload) solo sale del árbol al cerrar el juego. Si en ese momento algo suena, Godot avisa
## de recursos sin liberar: el servidor de audio suelta las reproducciones paradas en su hilo, un poco después.
## Se paran todas las fuentes y se le da ese momento: con 50 ms aún fallaba 1 de cada 10 salidas, con 200 ms ninguna
## de 30 (no es del original: Unity no tiene este aviso)
func _exit_tree() -> void:
	if instance != self:
		return
	for n in get_children():
		if n is AudioSource:
			n.Stop()
	OS.delay_msec(200)


func _crearFuente(nombre: String, bus: StringName) -> AudioSource:
	var fuente := AudioSource.new()
	fuente.name = nombre
	fuente.outputBus = bus
	add_child(fuente)
	return fuente


## Reproduce una vez el sonido del logo, sin bucle, tras `delay` segundos.
static func PlayLogo(delay: float) -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.logoSource.clip = instance.logoClip
	instance.logoSource.loop = false
	instance.logoSource.PlayDelayed(delay)


## Reproduce en bucle una música de nivel elegida al azar de musicClip, con el tono normal.
static func PlayLevelMusic() -> void:
	# Si no hay AudioManager, o no tiene músicas de nivel asignadas, no hace nada
	if instance == null: return
	if instance.musicClip == null or instance.musicClip.size() == 0:
		push_warning("AudioManager: musicClip está vacío; no hay música de nivel que reproducir")
		return

	# Pone el clip en la fuente de música, activa el bucle y lo reproduce
	instance.musicSource.clip = instance.musicClip[randi_range(0, instance.musicClip.size() - 1)]
	instance.musicSource.pitch = 1.0

	instance.musicSource.loop = true
	instance.musicSource.Play()
	instance.isPlayingTitleMusicClip = false


## Cambia el tono (y la velocidad) de la música. Lo usa el modo arcade de Android; sin uso en PC.
static func SetLevelMusicPitch(pitch: float) -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.musicSource.pitch = pitch


## Detiene la música que esté sonando.
static func StopMusicSource() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.musicSource.Stop()
	instance.isPlayingTitleMusicClip = false


## Reproduce en bucle la música del título y marca isPlayingTitleMusicClip.
static func PlayTitleMusic() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.musicSource.clip = instance.titleMusicClip
	instance.musicSource.pitch = 1.0

	instance.musicSource.loop = true
	instance.musicSource.Play()
	instance.isPlayingTitleMusicClip = true


## Reproduce en bucle la música de la escena GameOver.
static func PlayGameOverMusic() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.musicSource.clip = instance.gameOverMusicClip
	instance.musicSource.pitch = 1.0

	instance.musicSource.loop = true
	instance.musicSource.Play()
	instance.isPlayingTitleMusicClip = false


## Reproduce en bucle la música del final del modo arcade.
static func PlayArcadeModeEnding() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.musicSource.clip = instance.arcadeModeEndingClip
	instance.musicSource.pitch = 1.0

	instance.musicSource.loop = true
	instance.musicSource.Play()
	instance.isPlayingTitleMusicClip = false


## Reproduce en bucle la música del editor de niveles.
static func PlayLevelEditorMusic() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.musicSource.clip = instance.levelEditorMusicClip
	instance.musicSource.pitch = 1.0

	instance.musicSource.loop = true
	instance.musicSource.Play()
	instance.isPlayingTitleMusicClip = false


## Reproduce el golpe de una roca.
static func PlayRockHit() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.rockSource.PlayOneShot(instance.rockClip)


## Reproduce el golpe de la guadaña contra una roca, a un cuarto del volumen.
static func PlayScytheVSRockHit() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.rockSource.PlayOneShot(instance.scytheVSrockClip, 0.25) # 0.25: escala de volumen del clip


## Reproduce el golpe de la guadaña y, a la vez, el del terreno.
static func PlayTerrainHit() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	PlayDeathImpactDemon() # primero sonido de guadaña
	instance.terrainSource.PlayOneShot(instance.terrainClip)


## Reproduce el chapoteo de un demonio.
static func PlayDemonSplash() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.demonSource.PlayOneShot(instance.splashDemonClip)


## Reproduce el grito de un demonio con un tono aleatorio entre 0.8 y 1.2 para que no suene siempre igual.
static func PlayDemonScream() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.demonSource.pitch = randf_range(0.8, 1.2)
	instance.demonSource.PlayOneShot(instance.screamDemonClip)


## Reproduce el grito de una gárgola con un tono aleatorio entre 0.8 y 1.2.
static func PlayGargoyleScream() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.gargoyleSource.pitch = randf_range(0.8, 1.2)
	instance.gargoyleSource.PlayOneShot(instance.screamGargoyleClip)


## Reproduce el golpe de guadaña de la Muerte con un tono aleatorio entre 0.9 y 1.1.
static func PlayDeathImpactDemon() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	# Este sonido es el de la guadaña; quizás habría que renombrar el método
	instance.deathSource.pitch = randf_range(0.9, 1.1)
	instance.deathSource.PlayOneShot(instance.deathImpactDemonClip)


## Reproduce el coro celestial de un santo con un tono aleatorio entre 0.8 y 1.2.
static func PlayCelestialChorus() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.saintSource.pitch = randf_range(0.8, 1.2)
	instance.saintSource.PlayOneShot(instance.celestialChorusClip)


## Reproduce el sonido del GodGoku. Usa Play, así que si ya sonaba, empieza de nuevo.
static func PlayGodGoku() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.godGokuSource.clip = instance.godGokuClip
	instance.godGokuSource.Play()


## Reproduce la puerta al abrirse con un tono aleatorio entre 0.8 y 1.2.
static func PlayDoorOpen() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.doorSource.pitch = randf_range(0.8, 1.2)
	instance.doorSource.PlayOneShot(instance.doorOpenClip)


## Reproduce el sonido de puerta bloqueada con el tono normal. Usa Play: si se llama varias veces seguidas,
## se reinicia en lugar de solaparse.
static func PlayDoorBlocked() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.doorSource.pitch = 1.0 # Anula el tono aleatorio que dejó PlayDoorOpen
	instance.doorSource.clip = instance.doorBlockedClip
	instance.doorSource.Play()


## Reproduce el sonido de selección de los menús.
static func PlayMenuClip() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.UISource.PlayOneShot(instance.menuClip)


## Reproduce el sonido de subida de nivel del modo arcade (nivel completado y trueno ganado).
static func PlayLevelUp() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.UISource.PlayOneShot(instance.levelUpClip)


## Reproduce el sonido de nivel completado. Lo llama LevelManager.evaluaEstado.
static func PlayLevelCompleted() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.UISource.PlayOneShot(instance.levelCompletedClip)


## Reproduce el aviso de penalización de tiempo del modo arcade.
static func PlayPenaltyOnTimeClip() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.UISource.PlayOneShot(instance.penaltyOnTimeClip)


## Reproduce el efecto de fin de partida del modo arcade (distinto de la música de PlayGameOverMusic).
static func PlayGameOverClip() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.UISource.PlayOneShot(instance.gameOverClip)


## Reproduce un paso de la Muerte con un tono aleatorio entre 0.9 y 1.1, al 70 % del volumen.
## Lo llama un evento de la animación de andar (a través de PlayerMovementCR).
static func PlayDeathFootStepClip() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.deathSource.pitch = randf_range(0.9, 1.1)
	instance.deathSource.PlayOneShot(instance.deathFootStepClip, 0.7)


## Reproduce el sonido de la Muerte al trepar: el mismo clip de pasos, más grave (tono entre 0.7 y 0.8).
## Lo llama un evento de la animación de escalar (a través de PlayerMovementCR).
static func PlayDeathClimbing() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.deathSource.pitch = randf_range(0.7, 0.8)
	instance.deathSource.PlayOneShot(instance.deathFootStepClip, 0.7)


## Reproduce el clip de pasos con el tono normal cuando la Muerte toca el suelo tras caer.
## Usa Play, así que reinicia el clip si ya sonaba.
static func PlayDeathGrounding() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.deathSource.pitch = 1.0 # Anula el tono aleatorio que dejaron los pasos o la escalada
	instance.deathSource.clip = instance.deathFootStepClip
	instance.deathSource.Play()


## Reproduce la apertura del telón de transición, a un cuarto del volumen.
static func PlayOpenCurtainClip() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.UISource.PlayOneShot(instance.openCurtainClip, 0.25)


## Reproduce el cierre del telón de transición, a un cuarto del volumen.
static func PlayCloseCurtainClip() -> void:
	# Si no hay AudioManager, no hace nada
	if instance == null: return

	instance.UISource.PlayOneShot(instance.closeCurtainClip, 0.25)
