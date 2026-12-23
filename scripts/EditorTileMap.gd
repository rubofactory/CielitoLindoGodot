## Port de EditorTileMap.cs: rejilla del editor de niveles (capa Editor del Grid). Es un nodo hijo de esa capa
## (el Tilemap del GameObject) y hermano del BoxCollider2DRaton que cubre la rejilla, que le reparte OnMouseDown.
class_name EditorTileMap
extends Node

## Grid usada para pasar de coordenadas de mundo a celdas. Se asigna en la escena.
@export var grid: Node2D


## Al pulsar con el ratón sobre el collider, calcula la celda pulsada y coloca en ella el elemento de la brocha
## seleccionada en el editor. Si falta la cámara principal o grid, avisa por consola y no hace nada.
func OnMouseDown() -> void:
	var camara := get_viewport().get_camera_2d()
	if camara == null or grid == null:
		push_warning("EditorTileMap: falta la cámara con etiqueta MainCamera o el Grid asignado en el Inspector")
		return

	# Camera.ScreenToWorldPoint(Input.mousePosition): el punto de la pulsación, pasado al mundo
	var pos := get_viewport().get_canvas_transform().affine_inverse() * BoxCollider2DRaton.puntoPulsado

	var cellPos := WorldToCell(pos)

	LevelEditorManager.PlaceLevelElementOnGrid(cellPos)


## Grid.WorldToCell: celda de Unity (y hacia arriba) del punto global. Las capas del Grid comparten tamaño de celda
## y origen, así que se calcula con la capa de este nodo.
func WorldToCell(pos: Vector2) -> Vector2i:
	var capa := get_parent() as TileMapLayer
	var c := capa.local_to_map(capa.to_local(pos))
	return Vector2i(c.x, -c.y - 1)
