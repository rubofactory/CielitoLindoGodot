## Port de FPSLimitter.cs. En Unity está en la cámara de Logo y de Main y aplica su Start al cargar
## esas escenas; aquí es un autoload que lo aplica una vez al arrancar (mismos valores: design D10).
extends Node

@export var targetFrameRate: int = 60
@export var tweakEnabled: bool = false
@export var timeScale: float = 1

# Hasta esta frecuencia se usa V-Sync; por encima se limita a targetFrameRate
const maxHzConVSync: float = 75


func _ready() -> void:
	Start()


func Start() -> void:
	# Unity: Screen.currentResolution.refreshRateRatio.value; Godot devuelve -1 si no la conoce
	var hz: float = DisplayServer.screen_get_refresh_rate()
	var vSync: bool = hz > 0 and hz <= maxHzConVSync
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vSync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0 if vSync else targetFrameRate # Con V-Sync, Unity ignora targetFrameRate (-1)
	Engine.time_scale = timeScale if tweakEnabled else 1.0
