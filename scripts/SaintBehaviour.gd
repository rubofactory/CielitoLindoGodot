## Port de SaintBehaviour.cs (elementos-de-nivel, design D2 a D4 y D6): santo (celda S del CSV del nivel). Se queda
## quieto hasta que el jugador lo golpea; entonces sube al cielo sin gravedad, suena el coro celestial y aparece una
## luz celestial en lo alto. Cuenta para demonsAlive, igual que demonios y gárgolas.
## El Rigidbody2D del prefab tiene gravedad 0 y la X y el giro congelados (constraints 5): sube recto.
class_name SaintBehaviour
extends NPCBehaviour

## Luz celestial que se instancia, una sola vez, cuando el santo golpeado sube por encima de alturaLuzCelestial.
## Si falta, no se muestra la luz
@export var luzCelestialPrefab: PackedScene
## Impulso vertical (ForceMode2D.Impulse) con el que sube el santo al ser golpeado
@export var impulsoSubida: float = 16.0
## Altura en unidades de mundo que tiene que superar el santo para que aparezca la luz celestial
@export var alturaLuzCelestial: float = 15.0
## Altura en unidades de mundo a la que se instancia la luz celestial
@export var alturaInstanciaLuz: float = 25.0 # antes 21
## Segundos desde el impulso hasta que el santo se desactiva y se descuenta de demonsAlive. Si en ese tiempo no
## supera alturaLuzCelestial, no aparece la luz
@export var segundosHastaDesactivar: float = 1.5


## Inicia la subida al cielo y el coro celestial. GoToHeavenOrHell ya ha comprobado y marcado hit, así que esto
## ocurre una sola vez. El santo no usa direction.
## Start (Rigidbody2D en Kinematic) no hace falta: dinamico empieza a false
func iniciaMuerte(_direction: int) -> void:
	AudioManager.PlayDeathImpactDemon()
	AudioManager.PlayCelestialChorus()
	GoToHeavenOrHellCR()


## Instancia la luz celestial sobre el santo, a la altura alturaInstanciaLuz y girada 180° (apunta hacia abajo).
## No hace nada si luzCelestialPrefab no está asignado
func instanciaLuzCelestial() -> void:
	if luzCelestialPrefab == null:
		push_warning("SaintBehaviour: luzCelestialPrefab no está asignado")
		return
	var luz := luzCelestialPrefab.instantiate() as Node2D
	luz.position = DeteccionRejilla.aGodot(Vector2(DeteccionRejilla.aUnity(global_position).x, alturaInstanciaLuz))
	luz.rotation_degrees = 180.0 # Quaternion.Euler(0, 0, 180): media vuelta, el sentido da igual
	# Instantiate sin padre: a la raíz de la escena, como las demás instancias del nivel (al final de Main)
	get_parent().add_child(luz)
	LevelManager.registraLuzCelestial(luz) # clearLevel la destruye al cambiar de nivel


## Corrutina que mueve al santo hacia el cielo: espera segundosPausaGolpe, prepara la salida, quita la gravedad, lo
## impulsa hacia arriba y programa desactivaYRestaDemon a los segundosHastaDesactivar. Después espera a que supere
## alturaLuzCelestial para instanciar la luz celestial
func GoToHeavenOrHellCR() -> void:
	var gen := _generacion
	if not await _espera(segundosPausaGolpe, gen): # pausa no bloqueante al estar en corrutina
		return

	preparaSalidaDelNivel()
	escalaGravedad = 0.0 # le quitamos la gravedad
	AddImpulse(DeteccionRejilla.ARRIBA * impulsoSubida)
	invoca(desactivaYRestaDemon, segundosHastaDesactivar) # esperamos a que salga de la pantalla para desactivarlo

	# esperamos a que suba lo suficiente; si se desactiva antes, la corrutina se detiene y no hay luz
	while DeteccionRejilla.aUnity(global_position).y <= alturaLuzCelestial:
		await _fotograma # yield return null
		if gen != _generacion:
			return
	instanciaLuzCelestial() # instanciamos la luz celestial solo una vez
