## Port de DTOs/LevelDTO.cs: datos de un nivel leídos del CSV (LevelManager.cargaNivelDesdeCsv).
## Las listas de instancias (...InstancesList) las llena LevelManager.dibujaNivel y las vacía clearLevel.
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

#instancias creadas por dibujaNivel; clearLevel las destruye
var demonsInstancesList: Array[Node] = []
var saintsInstancesList: Array[Node] = []
var terrainInstancesList: Array[Node] = []
var rocksInstancesList: Array[Node] = []
var doorsInstancesList: Array[Node] = []
var gargoylesInstancesList: Array[Node] = []
var candlesInstancesList: Array[Node] = []
var mark1InstancesList: Array[Node] = []
var spiderWebLeftInstancesList: Array[Node] = []
var spiderWebRightInstancesList: Array[Node] = []
var pileOfBonesBigInstancesList: Array[Node] = []
var pileOfBonesSmallInstancesList: Array[Node] = []
var pileOfBonesLeftInstancesList: Array[Node] = []
var pileOfBonesRightInstancesList: Array[Node] = []
var celestialLightsInstancesList: Array[Node] = [] # luces celestiales de los santos que han subido al cielo
