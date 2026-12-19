## Port de LevelManager.cs.
## De momento solo contiene los enums globales que usa el progreso guardado (design D4); el resto
## del script se porta en el cambio del formato y la jugabilidad de niveles.
class_name LevelManager
extends Node

## Se guardan como enteros en levelsStatusPC.json: no reordenar
enum LevelRanking {
	Gold, Silver, Copper, NotRanked
}

## Se guardan como enteros en levelsStatusPC.json: no reordenar
enum LevelResolution {
	Resolved, Pending, NotPlayed
}
