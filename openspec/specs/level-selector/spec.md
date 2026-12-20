# level-selector Specification

## Purpose

Describe la pantalla de la escena de juego en la que el jugador elige cualquier nivel disponible y ve cuáles ha resuelto ya, con la rejilla, el cursor y los tiempos de la versión Unity.

## Requirements

### Requirement: Rejilla de niveles
El selector SHALL mostrar un recuadro numerado de 2 × 2 celdas por cada nivel disponible, del 1 al nivel máximo de la versión, en filas de 4 recuadros que empiezan en las columnas 2, 5, 8 y 11 del grid, la primera fila en las celdas y −5 y −6, y cada fila 3 celdas más abajo que la anterior. Alrededor de los recuadros SHALL verse plataforma. Los recuadros de los niveles resueltos SHALL tener fondo verde.

#### Scenario: Progreso visible
- **WHEN** el jugador ha resuelto los niveles 1, 2 y 5
- **THEN** los recuadros 1, 2 y 5 tienen fondo verde y el resto no

#### Scenario: Versión gratuita
- **WHEN** la versión es la gratuita
- **THEN** el selector muestra los recuadros 1 a 50 y ninguno más

#### Scenario: Nivel 6
- **WHEN** se dibuja el selector
- **THEN** el recuadro del nivel 6 es el segundo de la segunda fila, en las columnas 5 y 6 y las filas −8 y −9 del grid

### Requirement: Cursor del selector
Al abrir el selector, el cursor SHALL estar sobre el nivel actual. Mientras se mantenga una flecha, izquierda y derecha SHALL moverlo un nivel, y arriba y abajo SHALL moverlo 4 niveles, sin salir del 1 ni del nivel máximo. Cada flecha pulsada sin desplazamiento en curso SHALL sonar con el sonido de menú, aunque el cursor no pueda moverse.

#### Scenario: Bajar una fila
- **WHEN** el cursor está en el nivel 6 y el jugador pulsa la flecha abajo
- **THEN** el cursor pasa al nivel 10 y la cámara baja con él

#### Scenario: Borde superior
- **WHEN** el cursor está en el nivel 2 y el jugador pulsa la flecha arriba
- **THEN** el cursor no se mueve y suena el sonido de menú

#### Scenario: Flecha mantenida
- **WHEN** el jugador mantiene la flecha derecha desde el nivel 1
- **THEN** el cursor avanza nivel a nivel mientras la flecha siga pulsada

### Requirement: Desplazamiento del cursor
El cursor SHALL desplazarse a 50 unidades por segundo (100 si parte de un nivel múltiplo de 4) y, como mucho 0,2 s después, SHALL quedar en el recuadro de destino. Mientras se desplaza no SHALL aceptar otro movimiento. La cámara SHALL seguir al cursor en vertical.

#### Scenario: Movimiento en curso
- **WHEN** el cursor se está desplazando del nivel 3 al 4 y el jugador pulsa la flecha abajo
- **THEN** el cursor termina en el nivel 4 y no baja al 8

#### Scenario: Llegada garantizada
- **WHEN** pasan 0,2 s desde que empezó un desplazamiento
- **THEN** el cursor está en su recuadro de destino

### Requirement: Entrar en un nivel
Al pulsar `Enter` (o `Intro` del teclado numérico), con al menos 1 s desde la última pulsación aceptada de `Enter` o `Q`, el selector SHALL sonar con el sonido de menú y hacer la transición con telón a la partida: cargar el nivel del cursor, colocar la cámara en la partida y empezar la música de juego.

#### Scenario: Elegir el nivel 30
- **WHEN** el cursor está en el nivel 30 y el jugador pulsa `Enter`
- **THEN** tras el telón empieza la partida en el nivel 30

### Requirement: Salir del selector
Al pulsar `Q` (con al menos 1 s desde la última pulsación aceptada de `Enter` o `Q`) o `Escape` (con al menos 1,5 s desde la última salida con `Escape`), el selector SHALL volver al título con la opción de elegir nivel seleccionada y recordar el nivel del cursor como nivel actual. `Q` SHALL sonar con el sonido de menú.

#### Scenario: Volver al título
- **WHEN** el cursor está en el nivel 12 y el jugador pulsa `Q`
- **THEN** se vuelve al título con la opción de elegir nivel resaltada y el nivel 12 como nivel actual
