## Port de la clase EditorElement y del enum EditorElementType de EditorTileMap.cs: un elemento colocado en la
## rejilla del editor de niveles (LevelEditorManager.levelElements). El resto de EditorTileMap se porta con
## el editor de niveles.
class_name EditorElement
extends RefCounted

enum EditorElementType {
	Prefab, ## instancia de prefab: roca, terreno, demonio, gárgola, santo, jugador, co-jugador o puerta
	Tile, ## tile pintado en el TileMap: plataforma o escalera
}

## Instancia del prefab en escena, o null si el elemento es un tile.
var prefabInstance: Node
## Indica si el elemento es un prefab o un tile, y por tanto cómo se borra.
var type: EditorElementType
## Brocha con la que se colocó el elemento; identifica qué es (plataforma, demonio, puerta...).
var brush: LevelEditorManager.Brush


## Crea un elemento del editor con todos sus datos.
func _init(typeArg: EditorElementType, brushArg: LevelEditorManager.Brush, prefabInstanceArg: Node) -> void:
	type = typeArg
	brush = brushArg
	prefabInstance = prefabInstanceArg
