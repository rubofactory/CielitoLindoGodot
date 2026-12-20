## Port de DTOs/LevelElementDTO.cs: una celda de un nivel leída del CSV.
## row: fila dentro del nivel (0 arriba); col: índice de columna del CSV (1 a 14).
class_name LevelElementDTO
extends RefCounted

var row: int
var col: int


func _init(rowArg: int, colArg: int) -> void:
	row = rowArg
	col = colArg
