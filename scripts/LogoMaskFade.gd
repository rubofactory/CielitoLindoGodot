## Port de LogoMaskFade.cs.
## Clase que sirve para hacer el efecto de fadeout de la escena de logo: la máscara negra que tapa el logo pierde
## opacidad, suena el logo y, al desaparecer del todo, se carga el título.
## En Godot va en un nodo hijo del Sprite2D de la máscara (el GameObject con el SpriteRenderer).
class_name LogoMaskFade
extends Node

var ssr: Sprite2D

# Valor de alpha inicial: empezamos totalmente opaco
var alpha: float = 1
# Velocidad de fade
var fadeSpeed: float = 0.5
# Retraso de carga de escena
var delayCarga: float = 0.75
# Variable que evita que se invoque la carga de la escena de título varias veces
var sceneInvoked: bool = false
var logoSoundPlayed: bool = false


## Start
func _ready() -> void:
	ssr = get_parent() as Sprite2D


## Update
func _process(delta: float) -> void:
	if not sceneInvoked:
		alpha = alpha - fadeSpeed * delta
		ssr.self_modulate = Color(0, 0, 0, alpha)
		if alpha < 0.7 and not logoSoundPlayed:
			AudioManager.PlayLogo(0.0)
			logoSoundPlayed = true
		if alpha < 0:
			_invoca(CargarEscenaTitulo, delayCarga) # Invoke("CargarEscenaTitulo", delayCarga)
			sceneInvoked = true


## Método que carga la escena de título
func CargarEscenaTitulo() -> void:
	SceneManager.LoadScene("Title")


## Invoke de Unity: llama a metodo tras segundos de juego. El temporizador es hijo del nodo, así que se pierde
## con él si se destruye antes, como el Invoke pendiente de un MonoBehaviour destruido.
func _invoca(metodo: Callable, segundos: float) -> void:
	Invocacion.invoca(self, metodo, segundos)
