## Port de BorrarProgresoListener.cs.
## Opción de menú (TextMesh con collider) que borra el progreso de los niveles del modo historia y carga otra
## escena. Al pulsarla con el ratón reproduce el sonido de menú, encoge el texto y lo pone en blanco, y medio
## segundo después borra el progreso.
class_name BorrarProgresoListener
extends Node

var textMesh: Node # GameObject con el TextMesh (el padre)
var initialColor: Color # color del texto antes de pulsarlo; se restaura al borrar el progreso
var borradoPendiente: bool # true desde la pulsación hasta que se ejecuta BorraProgresoDeNiveles; evita pulsaciones repetidas

## Nombre de la escena que se carga después de borrar el progreso
@export var nombreEscenaParaCargar: String
## Estado que se asigna a GameManager.currentGameState antes de cargar la escena destino
@export var gameState: GameManager.GameState


## Awake
func _ready() -> void:
	textMesh = get_parent()


## Al pulsar la opción: sonido de menú, encoge el texto 0,02 en cada eje, lo pone en blanco y programa
## BorraProgresoDeNiveles para 0,5 segundos después. Ignora las pulsaciones mientras haya un borrado pendiente.
func OnMouseDown() -> void:
	if borradoPendiente: return
	borradoPendiente = true
	AudioManager.PlayMenuClip()
	initialColor = TextMeshUnity.color(textMesh)
	var scaleChange := Vector2(-0.02, -0.02)
	(textMesh as Node2D).scale += scaleChange
	TextMeshUnity.ponColor(textMesh, Color.WHITE)
	var delayCarga := 0.5
	Invocacion.invoca(self, BorraProgresoDeNiveles, delayCarga)


## Borra el progreso guardado, devuelve el texto a su escala y color, fija el estado de juego destino y carga la
## escena destino. Sin PersistenceManager avisa y sigue sin borrar nada.
func BorraProgresoDeNiveles() -> void:
	if PersistenceManager.instance != null:
		PersistenceManager.instance.BorraProgresoDeNiveles()
	else:
		push_warning("BorrarProgresoListener: no hay PersistenceManager; no se borra el progreso.")
	# Deshace el encogimiento aplicado en OnMouseDown
	var scaleChange := Vector2(-0.02, -0.02) * -1
	(textMesh as Node2D).scale += scaleChange
	TextMeshUnity.ponColor(textMesh, initialColor)
	borradoPendiente = false
	GameManager.currentGameState = gameState
	SceneManager.LoadScene(nombreEscenaParaCargar)
