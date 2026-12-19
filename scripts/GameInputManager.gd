## Port de GameInputManager.cs.
## De momento solo contiene el enum global PlayerControlID (design D4); el resto del script
## (lectura de teclas y reparto del control) se porta con la jugabilidad.
class_name GameInputManager
extends Node

## Mismos valores y orden que en C#
enum PlayerControlID {
	MainPlayer, CoPlayer, NoControlForPlayer
}
