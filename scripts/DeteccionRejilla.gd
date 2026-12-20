## Detección del entorno en la rejilla para rocas y NPC (elementos-de-nivel, design D1). Es el mismo código que
## PlayerMovementCR.gd (Raycast, RaycastTodos, ImpactoMasCercano, HasTile y Mathf.Round), sacado a una clase que
## cada elemento instancia con su nodo. Las posiciones se dan en unidades de Unity (16 px, Y hacia arriba).
class_name DeteccionRejilla
extends RefCounted

const PX: float = 16.0 # píxeles por unidad de Unity

## Direcciones de Unity (Y hacia arriba) para los rayos: Vector2.DOWN de Godot es (0, 1), que en Unity es arriba
const ABAJO := Vector2(0, -1) # Vector2.down
const ARRIBA := Vector2(0, 1) # Vector2.up

## Máximo de impactos de raycastTodos. Un rayo de 0.2 unidades no toca más de dos o tres colliders: 8 es de sobra
const MAX_IMPACTOS := 8

var _nodo: Node2D # elemento que lanza los rayos (para el espacio de física)
var _propio: CollisionObject2D # collider propio, que no cuenta en raycastTodos; null si los rayos ya salen por fuera de él
var _consultaRayo := PhysicsRayQueryParameters2D.new()


func _init(nodo: Node2D, propio: CollisionObject2D = null) -> void:
	_nodo = nodo
	_propio = propio
	_consultaRayo.collide_with_areas = true # Physics2D.queriesHitTriggers del proyecto
	_consultaRayo.collide_with_bodies = true
	_consultaRayo.hit_from_inside = true # Physics2D.queriesStartInColliders del proyecto


## Physics2D.Raycast(desde, dirección, longitud, máscara): devuelve el primer impacto ({collider, distance}) o un
## diccionario vacío (el RaycastHit2D que vale false). desde en unidades de Unity.
func raycast(desde: Vector2, rayDirection: Vector2, length: float, mask: int) -> Dictionary:
	_consultaRayo.from = aGodot(desde)
	_consultaRayo.to = aGodot(desde + rayDirection * length)
	_consultaRayo.collision_mask = mask
	_consultaRayo.exclude = [] # como Physics2D.Raycast: el collider propio no se descarta (los rayos salen por fuera)
	var hit := _espacio().intersect_ray(_consultaRayo)
	if hit.is_empty():
		return hit
	return {"collider": hit["collider"], "distance": desde.distance_to(aUnity(hit["position"]))}


## Physics2D.Raycast con ContactFilter2D: todos los colliders de mask que toca el rayo, con su distancia.
## intersect_ray solo da el primero: se repite excluyendo los ya encontrados.
func raycastTodos(desde: Vector2, rayDirection: Vector2, length: float, mask: int) -> Array:
	_consultaRayo.from = aGodot(desde)
	_consultaRayo.to = aGodot(desde + rayDirection * length)
	_consultaRayo.collision_mask = mask
	var excluidos: Array[RID] = []
	if _propio != null:
		excluidos.append(_propio.get_rid()) # ImpactoMasCercano lo descartaría igual
	var impactos: Array = []
	var espacio := _espacio()
	while impactos.size() < MAX_IMPACTOS:
		_consultaRayo.exclude = excluidos
		var hit := espacio.intersect_ray(_consultaRayo)
		if hit.is_empty():
			break
		impactos.append({"collider": hit["collider"], "distance": desde.distance_to(aUnity(hit["position"]))})
		excluidos.append(hit["rid"])
	return impactos


## Impacto más cercano de impactos cuyo collider está en una de las capas de mask, o un diccionario vacío si no
## hay ninguno. Equivale a haber lanzado un rayo solo con esas capas.
func impactoMasCercano(impactos: Array, mask: int) -> Dictionary:
	var masCercano := {}
	for impacto in impactos:
		var collider: Object = impacto["collider"]
		if collider == _propio:
			continue
		var estaEnLaCapa := (mask & (collider as CollisionObject2D).collision_layer) != 0
		if estaEnLaCapa and (masCercano.is_empty() or impacto["distance"] < masCercano["distance"]):
			masCercano = impacto
	return masCercano


func _espacio() -> PhysicsDirectSpaceState2D:
	return _nodo.get_world_2d().direct_space_state


## tilemap.HasTile(tilemap.WorldToCell(posición)): WorldToCell redondea hacia abajo en el sistema de Unity
## (y hacia arriba); la celda de Unity (x, y) es la (x, -y - 1) de Godot. Calcularlo así, y no con
## local_to_map, da la misma celda que Unity también cuando la posición cae justo en el borde entre dos celdas.
static func hasTile(tilemap: TileMapLayer, posicionUnity: Vector2) -> bool:
	return tilemap.get_cell_source_id(celdaGodot(tilemap, posicionUnity)) != -1


## tilemap.WorldToCell(posición), en coordenadas de celda de Godot (para comparar celdas entre fotogramas)
static func celdaGodot(tilemap: TileMapLayer, posicionUnity: Vector2) -> Vector2i:
	var local := tilemap.to_local(aGodot(posicionUnity))
	var tam := Vector2(tilemap.tile_set.tile_size)
	var celdaUnity := Vector2i(floori(local.x / tam.x), floori(-local.y / tam.y))
	return Vector2i(celdaUnity.x, -celdaUnity.y - 1)


static func aUnity(p: Vector2) -> Vector2:
	return Vector2(p.x / PX, -p.y / PX)


static func aGodot(p: Vector2) -> Vector2:
	return Vector2(p.x * PX, -p.y * PX)


## Mathf.Round: redondea al par en los empates (.5); round() de Godot redondea lejos del cero
static func redondeaPar(v: float) -> float:
	var r := roundf(v)
	if absf(fmod(v, 1.0)) == 0.5:
		r = 2.0 * roundf(v / 2.0)
	return r
