## Dobles de prueba de los scripts de rocas, terreno y NPC (movimiento-jugador, design D3). Los scripts reales
## llegan con elementos-de-nivel; hasta entonces las pruebas ponen estos en instancias reales de Rock.tscn,
## Terrain.tscn, Daemon.tscn... con AyudaPruebas.ponDoble. Solo apuntan las llamadas que reciben.
class_name DoblesElementos
extends RefCounted


## RockMovement: el personaje le pide que se desplace al golpearla
class Roca extends Sprite2D:
	var llamadas: Array = []

	func MoveToRight(celdas: int) -> void:
		llamadas.append(["MoveToRight", celdas])

	func MoveToLeft(celdas: int) -> void:
		llamadas.append(["MoveToLeft", celdas])


## TerrainBehaviour: se deshace al golpearlo
class Terreno extends Sprite2D:
	var llamadas: Array = []

	func Dissolve() -> void:
		llamadas.append(["Dissolve"])


## NPCBehaviour: el personaje solo lo cuenta como obstáculo mientras hit es false
class Npc extends Sprite2D:
	var llamadas: Array = []
	var hit: bool = false

	func GoToHeavenOrHell(direccion: int) -> void:
		llamadas.append(["GoToHeavenOrHell", direccion])


## Elemento sin comportamiento, como antes de elementos-de-nivel: no se mueve, no tiene funciones de golpe ni la
## propiedad hit (un NPC con este doble no cuenta como vivo)
class SinComportamiento extends Sprite2D:
	pass
