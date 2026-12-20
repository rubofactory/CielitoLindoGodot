## Port de DTOs/LevelDTO.cs: datos de un nivel leídos del CSV (LevelManager.cargaNivelDesdeCsv).
## Las listas de instancias (...InstancesList) del original se añaden con la jugabilidad de Main,
## que es quien crea esas instancias (design formato-niveles D1).
class_name LevelDTO
extends RefCounted

var number: int
#celdas leídas del csv; todas usan LevelElementDTO (fila y columna)
var backgroundList: Array[LevelElementDTO] = []
var platformsList: Array[LevelElementDTO] = []
var laddersList: Array[LevelElementDTO] = []
var terrainsList: Array[LevelElementDTO] = []
var rocksList: Array[LevelElementDTO] = []
var doorsList: Array[LevelElementDTO] = []
var demonsList: Array[LevelElementDTO] = []
var saintsList: Array[LevelElementDTO] = []
var gargoylesList: Array[LevelElementDTO] = []
var candlesList: Array[LevelElementDTO] = []
var mark1List: Array[LevelElementDTO] = []
var spiderWebLeftList: Array[LevelElementDTO] = []
var spiderWebRightList: Array[LevelElementDTO] = []
var pileOfBonesBigList: Array[LevelElementDTO] = []
var pileOfBonesSmallList: Array[LevelElementDTO] = []
var pileOfBonesLeftList: Array[LevelElementDTO] = []
var pileOfBonesRightList: Array[LevelElementDTO] = []

var player: LevelElementDTO
var coPlayer: LevelElementDTO
