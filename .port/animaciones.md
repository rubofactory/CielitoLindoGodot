# Conversión de animaciones

## Attack  →  `res://assets/Animations/Attack.tres`
- duración 0.1833s, bucle
- pista .:texture (5 claves, nearest)
- evento 0.166667s setTriggerAttackEnd()

## Banner  →  `res://assets/Animations/Banner.tres`
- duración 0.6667s, bucle
- pista .:scale (41 claves, linear)

## CandleGroup  →  `res://assets/Animations/CandleGroup.tres`
- duración 0.5167s, bucle
- pista CandleSprite:texture (4 claves, nearest)
- pista PointLight2D:energy (31 claves, linear)

## Climbing  →  `res://assets/Animations/Climbing.tres`
- duración 0.2833s, bucle
- pista .:texture (3 claves, nearest)
- evento 0s PlayDeathClimbing()
- evento 0.133333s PlayDeathClimbing()

## ClimbingNoScythe  →  `res://assets/Animations/ClimbingNoScythe.tres`
- duración 0.2833s, bucle
- pista .:texture (3 claves, nearest)

## DemonHit  →  `res://assets/Animations/DemonHit.tres`
- duración 0.0167s, bucle
- pista .:texture (1 claves, nearest)

## DemonStand  →  `res://assets/Animations/DemonStand.tres`
- duración 1.0167s, bucle
- pista .:texture (3 claves, nearest)

## Door  →  `res://assets/Animations/Door.tres`
- duración 0.5167s, bucle
- pista .:texture (4 claves, nearest)

## DoorClosed  →  `res://assets/Animations/DoorClosed.tres`
- duración 1.0s, bucle

## DoorOpen  →  `res://assets/Animations/DoorOpen.tres`
- duración 0.1833s, bucle
- pista .:texture (5 claves, nearest)

## Falling  →  `res://assets/Animations/Falling.tres`
- duración 0.0167s, bucle
- pista .:texture (1 claves, nearest)

## FreeText  →  `res://assets/Animations/FreeText.tres`
- duración 1.0s, bucle
- pista .:scale (61 claves, linear)

## GargoyleHitted  →  `res://assets/Animations/GargoyleHitted.tres`
- duración 0.0167s, bucle
- pista .:texture (1 claves, nearest)

## GargoyleStand  →  `res://assets/Animations/GargoyleStand.tres`
- duración 0.5167s, bucle
- pista .:texture (3 claves, nearest)

## LevelCompleted  →  `res://assets/Animations/LevelCompleted.tres`
- duración 0.6667s, bucle
- pista .:scale (41 claves, linear)
- pista .:rotation (3 claves, linear)

## Logo  →  `res://assets/Animations/Logo.tres`
- duración 1.0s, bucle
- pista .:scale (61 claves, linear)

## NumberOfThundersText  →  `res://assets/Animations/NumberOfThundersText.tres`
- duración 0.6667s, bucle
- pista .:scale (41 claves, linear)

## RBG  →  `res://assets/Animations/RBG.tres`
- duración 1.0s, bucle
- pista .:scale (61 claves, linear)

## SaintHitted  →  `res://assets/Animations/SaintHitted.tres`
- duración 0.0167s, bucle
- pista .:texture (1 claves, nearest)

## SaintStand  →  `res://assets/Animations/SaintStand.tres`
- duración 1.0167s, bucle
- pista .:texture (3 claves, nearest)

## Stand  →  `res://assets/Animations/Stand.tres`
- duración 1.0167s, bucle
- pista .:texture (3 claves, nearest)

## StandClimbing  →  `res://assets/Animations/StandClimbing.tres`
- duración 0.0167s, bucle
- pista .:texture (1 claves, nearest)

## StandClimbingNoScythe  →  `res://assets/Animations/StandClimbingNoScythe.tres`
- duración 0.0167s, bucle
- pista .:texture (1 claves, nearest)

## StandNoScythe  →  `res://assets/Animations/StandNoScythe.tres`
- duración 1.0167s, bucle
- pista .:texture (3 claves, nearest)

## StandUnderRock  →  `res://assets/Animations/StandUnderRock.tres`
- duración 0.0167s, bucle
- pista .:texture (1 claves, nearest)

## StandUnderRockNoScythe  →  `res://assets/Animations/StandUnderRockNoScythe.tres`
- duración 0.0167s, bucle
- pista .:texture (1 claves, nearest)

## Terrain  →  `res://assets/Animations/Terrain.tres`
- duración 1.0167s, bucle
- pista .:texture (3 claves, nearest)

## Walking  →  `res://assets/Animations/Walking.tres`
- duración 0.6833s, bucle
- pista .:texture (5 claves, nearest)
- evento 0s PlayDeathFootStepClip()
- evento 0.333333s PlayDeathFootStepClip()

## AnimLuzAscensoCelestial  →  `res://assets/Prefabs/FX/AnimLuzAscensoCelestial.tres`
- duración 0.6667s, bucle
- pista .:energy (41 claves, linear)
- evento 0.666667s Destroy()

## AnimLuzAscensoCono  →  `res://assets/Prefabs/FX/AnimLuzAscensoCono.tres`
- duración 0.75s, bucle
- pista .:energy (46 claves, linear)
- evento 0.75s Destroy()

## AnimLuzInfernalation  →  `res://assets/Prefabs/FX/AnimLuzInfernalation.tres`
- duración 1.5s, bucle
- pista .:energy (91 claves, linear)

## AnimSalpiconLava  →  `res://assets/Prefabs/FX/AnimSalpiconLava.tres`
- duración 0.6667s, bucle
- pista .:energy (41 claves, linear)
- evento 0.666667s Destroy()

# Máquinas de estados (AnimatorController)

### Assets/Animations/Candle.controller


Capa/máquina `Base Layer` — estado inicial: **CandleGroup**

- Estado **CandleGroup**: clip `CandleGroup`

AnimationLibrary: `res://assets/Animations/Candle_lib.tres`

### Assets/Animations/Daemon.controller

Parámetros: `IsHittedByDeath` (bool)

Capa/máquina `Base Layer` — estado inicial: **DemonStand**

- Estado **DemonStand**: clip `DemonStand`
  - DemonStand → **DemonHit** si IsHittedByDeath es true
- Estado **DemonHit**: clip `DemonHit`

AnimationLibrary: `res://assets/Animations/Daemon_lib.tres`

### Assets/Animations/Door.controller

Parámetros: `OpenTrigger` (trigger)

Capa/máquina `Base Layer` — estado inicial: **DoorClosed**

- Estado **DoorClosed**: clip `DoorClosed`
  - DoorClosed → **DoorOpen** si OpenTrigger es true
- Estado **DoorOpen**: clip `DoorOpen`
  - DoorOpen → **DoorClosed** si sin condición (exitTime=0)

AnimationLibrary: `res://assets/Animations/Door_lib.tres`

### Assets/Animations/FreeText.controller


Capa/máquina `Base Layer` — estado inicial: **FreeText**

- Estado **FreeText**: clip `FreeText`

AnimationLibrary: `res://assets/Animations/FreeText_lib.tres`

### Assets/Animations/Gargoyle.controller

Parámetros: `IsHittedByDeath` (bool)

Capa/máquina `Base Layer` — estado inicial: **GargoyleStand**

- Estado **GargoyleStand**: clip `GargoyleStand`
  - GargoyleStand → **GargoyleHitted** si IsHittedByDeath es true
- Estado **GargoyleHitted**: clip `GargoyleHitted`

AnimationLibrary: `res://assets/Animations/Gargoyle_lib.tres`

### Assets/Animations/LevelCompletedText.controller


Capa/máquina `Base Layer` — estado inicial: **LevelCompleted**

- Estado **LevelCompleted**: clip `LevelCompleted`

AnimationLibrary: `res://assets/Animations/LevelCompletedText_lib.tres`

### Assets/Animations/Logo.controller


Capa/máquina `Base Layer` — estado inicial: **Logo**

- Estado **Logo**: clip `Logo`

AnimationLibrary: `res://assets/Animations/Logo_lib.tres`

### Assets/Animations/NumberOfThundersText.controller


Capa/máquina `Base Layer` — estado inicial: **NumberOfThundersText**

- Estado **NumberOfThundersText**: clip `NumberOfThundersText`

AnimationLibrary: `res://assets/Animations/NumberOfThundersText_lib.tres`

### Assets/Animations/Player.controller

Parámetros: `IsFalling` (bool), `IsGrounded` (bool), `IsOnLadder` (bool), `IsUnderRock` (bool), `IsMovingUpOrDown` (bool), `IsMovingRightOrLeft` (bool), `Attack` (trigger), `AttackEnd` (trigger), `NoControl` (bool)

Capa/máquina `Base Layer` — estado inicial: **Stand**

- Estado **Stand**: clip `Stand`
  - Stand → **Falling** si IsFalling es true
  - Stand → **Climbing** si IsOnLadder es true y IsMovingUpOrDown es true
  - Stand → **StandUnderRock** si IsUnderRock es true
  - Stand → **StandClimbing** si IsOnLadder es true y IsMovingUpOrDown es false y IsGrounded es false
  - Stand → **Walking** si IsMovingRightOrLeft es true y IsGrounded es true
  - Stand → **StandNoScythe** si NoControl es true
- Estado **Falling**: clip `Falling`
  - Falling → **Stand** si IsGrounded es true
- Estado **Climbing**: clip `Climbing`
  - Climbing → **Stand** si IsGrounded es true
  - Climbing → **Falling** si IsFalling es true
  - Climbing → **StandClimbing** si IsMovingUpOrDown es false
- Estado **StandUnderRock**: clip `StandUnderRock`
  - StandUnderRock → **Stand** si IsUnderRock es false
  - StandUnderRock → **StandUnderRockNoScythe** si NoControl es true y IsUnderRock es true
- Estado **StandClimbing**: clip `StandClimbing`
  - StandClimbing → **Stand** si IsGrounded es true
  - StandClimbing → **Falling** si IsFalling es true
  - StandClimbing → **Climbing** si IsMovingUpOrDown es true
  - StandClimbing → **StandClimbingNoScythe** si NoControl es true
- Estado **Walking**: clip `Walking`
  - Walking → **Stand** si IsMovingRightOrLeft es false y IsGrounded es true
  - Walking → **Falling** si IsFalling es true
  - Walking → **StandClimbing** si IsOnLadder es true y IsGrounded es false
- Estado **Attack**: clip `Attack`
  - Attack → **Stand** si AttackEnd es true
- Estado **StandNoScythe**: clip `StandNoScythe`
  - StandNoScythe → **Stand** si NoControl es false
- Estado **StandClimbingNoScythe**: clip `StandClimbingNoScythe`
  - StandClimbingNoScythe → **StandClimbing** si NoControl es false
- Estado **StandUnderRockNoScythe**: clip `StandUnderRockNoScythe`
  - StandUnderRockNoScythe → **StandUnderRock** si NoControl es false y IsUnderRock es true
  - StandUnderRockNoScythe → **Stand** si IsUnderRock es false
  - AnyState → **Attack** si Attack es true

AnimationLibrary: `res://assets/Animations/Player_lib.tres`

### Assets/Animations/RubenBlancoGarcia.controller


Capa/máquina `Base Layer` — estado inicial: **RBG**

- Estado **RBG**: clip `RBG`

AnimationLibrary: `res://assets/Animations/RubenBlancoGarcia_lib.tres`

### Assets/Animations/Saint.controller

Parámetros: `IsHittedByDeath` (bool)

Capa/máquina `Base Layer` — estado inicial: **SaintStand**

- Estado **SaintStand**: clip `SaintStand`
  - SaintStand → **SaintHitted** si IsHittedByDeath es true
- Estado **SaintHitted**: clip `SaintHitted`

AnimationLibrary: `res://assets/Animations/Saint_lib.tres`

### Assets/Animations/Terrain.controller


Capa/máquina `Base Layer` — estado inicial: **Terrain**

- Estado **Terrain**: clip `Terrain`

AnimationLibrary: `res://assets/Animations/Terrain_lib.tres`

### Assets/Animations/TimerText.controller

Parámetros: `panic` (bool)

Capa/máquina `Base Layer` — estado inicial: **Banner**

- Estado **Banner**: clip `Banner`

AnimationLibrary: `res://assets/Animations/TimerText_lib.tres`

### Assets/Prefabs/FX/LuzAscensoCelestial.controller


Capa/máquina `Base Layer` — estado inicial: **AnimLuzAscensoCelestial**

- Estado **AnimLuzAscensoCelestial**: clip `AnimLuzAscensoCelestial`

AnimationLibrary: `res://assets/Prefabs/FX/LuzAscensoCelestial_lib.tres`

### Assets/Prefabs/FX/LuzAscensoCono.controller


Capa/máquina `Base Layer` — estado inicial: **AnimLuzAscensoCono**

- Estado **AnimLuzAscensoCono**: clip `AnimLuzAscensoCono`

AnimationLibrary: `res://assets/Prefabs/FX/LuzAscensoCono_lib.tres`

### Assets/Prefabs/FX/LuzInfernal.controller


Capa/máquina `Base Layer` — estado inicial: **AnimLuzInfernalation**

- Estado **AnimLuzInfernalation**: clip `AnimLuzInfernalation`

AnimationLibrary: `res://assets/Prefabs/FX/LuzInfernal_lib.tres`

### Assets/Prefabs/FX/LuzSalpiconLava.controller


Capa/máquina `Base Layer` — estado inicial: **AnimSalpiconLava**

- Estado **AnimSalpiconLava**: clip `AnimSalpiconLava`

AnimationLibrary: `res://assets/Prefabs/FX/LuzSalpiconLava_lib.tres`

