## ADDED Requirements

### Requirement: Lanzar el GodGoku
Durante la partida, el GodGoku SHALL lanzarse con `G` en modo arcade o en modo de depuración, y fuera del arcade también manteniendo abajo y arriba y pulsando `C`. En arcade SHALL gastar un trueno y, sin truenos, no SHALL lanzarse salvo en depuración. Al lanzarlo SHALL sonar el sonido de menú. Entre dos lanzamientos, o desde la última salida con `Q`, SHALL pasar al menos 4,5 s.

#### Scenario: G en arcade con truenos
- **WHEN** el jugador pulsa `G` en arcade con 3 truenos
- **THEN** se lanza el GodGoku y el contador pasa a `x2`

#### Scenario: G en arcade sin truenos
- **WHEN** el jugador pulsa `G` en arcade con 0 truenos fuera del modo de depuración
- **THEN** no pasa nada

#### Scenario: Combo en modo historia
- **WHEN** el jugador mantiene abajo y arriba y pulsa `C` en modo historia
- **THEN** se lanza el GodGoku

#### Scenario: Dos pulsaciones seguidas
- **WHEN** el jugador pulsa `G` dos veces en arcade con 1 s de diferencia
- **THEN** se lanza una sola vez y se gasta un solo trueno

### Requirement: Cruce del GodGoku
Al lanzarse, SHALL sonar el GodGoku y su figura SHALL cruzar la pantalla de derecha a izquierda a la altura de la cámara, de 30 a −30 unidades de mundo respecto a ella, a 16 unidades por segundo y con una estela. Mientras cruza, la luz de la escena SHALL parpadear al azar y al terminar SHALL volver a su intensidad normal. 1 s después la figura SHALL volver a su punto de partida, sin estela.

#### Scenario: Cruce completo
- **WHEN** se lanza el GodGoku
- **THEN** cruza la pantalla de derecha a izquierda en unos 3,75 s con la luz parpadeando y después la luz vuelve a la normalidad

### Requirement: Golpe del GodGoku
Cada demonio, gárgola y santo del nivel SHALL ser golpeado hacia la izquierda y caer cuando el GodGoku pasa a 4 unidades de mundo o menos a su derecha, o ya lo ha dejado atrás. Una gárgola que no puede caer en ese momento SHALL reintentarse hasta que caiga, mientras no cambie el nivel. Los demonios que caen así SHALL contar como cualquier otro: pueden completar el nivel.

#### Scenario: Nivel con demonios y santos
- **WHEN** se lanza el GodGoku en un nivel con 2 demonios y 1 santo
- **THEN** caen los tres a medida que pasa por su lado y el nivel se completa

#### Scenario: Cambio de nivel durante el cruce
- **WHEN** el nivel se reinicia mientras el GodGoku cruza
- **THEN** el GodGoku no golpea a los personajes del nivel nuevo
