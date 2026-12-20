## Port de FPS.cs: muestra en un texto los FPS y el tiempo por frame (ms), solo mientras GameManager.debugMode
## está activo; en otro caso oculta el texto. Es solo para diagnóstico.
class_name FPS
extends Node

## Texto donde se escriben los FPS
@export var fpsText: Label
## Cada cuántos segundos (tiempo real, sin escalar) se reescribe el texto
@export var refreshInterval: float = 0.5

var deltaTime: float = 0.0 # Media móvil exponencial del tiempo por frame, en segundos
var timeSinceRefresh: float = 0.0 # Segundos desde la última vez que se reescribió el texto
var _enabled: bool = true


## Awake: sin texto asignado se desactiva el componente
func _ready() -> void:
	if fpsText == null:
		push_warning("FPS: fpsText no está asignado; se desactiva el componente.")
		_enabled = false
		set_process(false)


func _process(_delta: float) -> void:
	var active := GameManager.debugMode
	# Solo se asigna cuando cambia, para no tocar el componente en cada frame
	if fpsText.visible != active:
		fpsText.visible = active
	if not active:
		return
	# Time.unscaledDeltaTime: el delta real del fotograma, sin Engine.time_scale
	var unscaled := get_process_delta_time() / Engine.time_scale if Engine.time_scale > 0 else get_process_delta_time()
	# Suaviza la medida: cada frame nuevo pesa un 10 % en la media, para que el número no baile
	deltaTime += (unscaled - deltaTime) * 0.1
	timeSinceRefresh += unscaled
	if timeSinceRefresh >= refreshInterval:
		timeSinceRefresh = 0.0
		SetFPS()


## Escribe los FPS y los milisegundos por frame a partir de la media actual: "FPS: {0:00.} ({1:00.0} ms)"
func SetFPS() -> void:
	var msec := deltaTime * 1000.0
	var fps := 1.0 / deltaTime
	fpsText.text = "FPS: %s (%s ms)" % [FormatoNet(fps, 2, 0), FormatoNet(msec, 2, 1)]


## string.Format "{0:00.}" / "{0:00.0}" de .NET: al menos `enteros` cifras enteras y `decimales` decimales,
## redondeando la mitad lejos de cero
static func FormatoNet(v: float, enteros: int, decimales: int) -> String:
	var factor := pow(10.0, decimales)
	var r := signf(v) * floorf(absf(v) * factor + 0.5) / factor
	var texto := ("%." + str(decimales) + "f") % absf(r)
	var partes := texto.split(".")
	var entero := partes[0].lpad(enteros, "0")
	return ("-" if r < 0 else "") + entero + ("." + partes[1] if decimales > 0 else "")
