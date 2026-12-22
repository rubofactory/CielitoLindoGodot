# level-gameplay Specification

## Purpose

Describe el ciclo de un nivel dentro de la escena de juego: cómo empieza, cómo se pasa a otro nivel, cómo se cambia entre partida, selector y editor con el telón, qué ayuda de controles se ve y cómo se vuelve al título, con los tiempos y textos de la versión Unity.

## Requirements

### Requirement: Inicio de un nivel
Al cargar un nivel, el juego SHALL borrar el anterior, dibujar el nuevo, dar el control al jugador principal, ocultar el rótulo de nivel completado y mostrar `Nivel: N` (`Nivel: UN` para un nivel de usuario) y `Daemons: E`, con los textos del idioma activo, donde `E` es el número de enemigos por eliminar.

#### Scenario: Cargar el nivel 1
- **WHEN** se carga el nivel 1 con el juego en castellano
- **THEN** la pantalla muestra `Nivel: 1` y `Daemons: 2`, y el control es del jugador principal

#### Scenario: Nivel de usuario
- **WHEN** se carga el nivel de usuario 3 con el juego en inglés
- **THEN** la pantalla muestra `Level: U3`

### Requirement: Escena de juego al entrar
Al abrir la escena de juego, el nivel SHALL ser el nivel actual del modo historia (el 1 en modo arcade). La cámara SHALL colocarse en la partida (15, 12), en el selector (15, altura del recuadro del nivel) o en el editor (16, 42) según la pantalla de destino. El juego SHALL cargar el progreso, dibujar el nivel y el selector y abrir el telón. En partida SHALL empezar la música de juego.

#### Scenario: Entrar a jugar
- **WHEN** se abre la escena de juego para jugar con el nivel actual 7
- **THEN** se ve el nivel 7 tras abrirse el telón y suena la música de juego

### Requirement: Siguiente nivel
En modo historia, pasar al siguiente nivel SHALL cargar el nivel N + 1. Desde el último nivel disponible SHALL cargar el nivel 1 si queda alguno sin resolver, o la escena final de la versión (`Ending10` en la de pago, `Ending10Free` en la gratuita) si están todos resueltos. El recuadro del selector SHALL seguir al nivel cargado.

#### Scenario: Del último al primero
- **WHEN** se pasa al siguiente desde el nivel 200 con el nivel 4 sin resolver
- **THEN** se carga el nivel 1 y el recuadro del selector pasa al nivel 1

#### Scenario: Juego completado
- **WHEN** se pasa al siguiente desde el último nivel con todos los niveles resueltos en la versión de pago
- **THEN** se abre la escena `Ending10`

### Requirement: Nivel anterior
Pasar al nivel anterior SHALL cargar el nivel N − 1 y, desde el nivel 1, el último nivel disponible. El recuadro del selector SHALL seguir al nivel cargado.

#### Scenario: Anterior al primero
- **WHEN** se pasa al anterior desde el nivel 1
- **THEN** se carga el último nivel disponible

### Requirement: Siguiente nivel sin completar
Pasar al siguiente nivel sin completar SHALL cargar el primer nivel no resuelto del modo historia o, si están todos resueltos, el nivel 1. El recuadro del selector SHALL seguir al nivel cargado.

#### Scenario: Con huecos
- **WHEN** están resueltos los niveles 1, 2 y 4 y se pasa al siguiente sin completar
- **THEN** se carga el nivel 3

### Requirement: Transiciones con telón
Los cambios entre selector, partida y editor SHALL esperar 0,5 s, o 2 s si se pasa al siguiente nivel tras completar uno; ocultar los textos de partida y la ayuda de controles; cerrar el telón; hacer el cambio; abrir el telón y volver a mostrar textos y ayuda. Al entrar en la escena de juego, el telón SHALL abrirse con los textos y la ayuda ocultos hasta que termine.

#### Scenario: Del selector a la partida
- **WHEN** el jugador entra en un nivel desde el selector
- **THEN** el telón se cierra, la cámara pasa a la partida con el nivel cargado y el telón se abre

### Requirement: Cortinas del telón
Al cerrar el telón SHALL elegirse al azar uno de los 5 pares de cortinas, y SHALL abrirse el mismo par, que antes de moverse SHALL quedarse cerrado 0,5 s. Las cortinas SHALL moverse a 40 unidades por segundo entre 35 unidades (abiertas) y 10 unidades (cerradas) a cada lado del centro de la cámara, a su altura, con el sonido de cierre o de apertura.

#### Scenario: Mismo par al abrir
- **WHEN** el telón se cierra con el tercer par de cortinas
- **THEN** se abre también con el tercer par, tras 0,5 s cerrado

### Requirement: Textos de partida según la pantalla
Cada 4 fotogramas, los textos de nivel y de demonios SHALL verse solo en partida y el texto `Elige nivel` solo en el selector. En el editor no SHALL verse ninguno de los tres.

#### Scenario: En el selector
- **WHEN** el jugador está en el selector
- **THEN** se ve `Elige nivel` y no se ven el nivel ni los demonios

### Requirement: Ayuda de controles
La pantalla SHALL mostrar el texto `- Pulsa Espacio para ver los controles -`. La tecla `Espacio` SHALL alternar entre ese texto y un panel con las teclas de la pantalla actual: en partida, movimiento, reiniciar nivel, pasar guadaña y salir; en el selector, movimiento, acceder y salir; en el editor, solo salir. La tecla `G` de GodGoku SHALL verse solo en partida y en modo arcade con truenos o en modo de depuración.

#### Scenario: Panel en el selector
- **WHEN** el jugador pulsa `Espacio` en el selector
- **THEN** se ven las teclas de movimiento, acceder y salir, y no las de reiniciar ni pasar guadaña

#### Scenario: Volver al texto
- **WHEN** el panel está visible y el jugador pulsa `Espacio`
- **THEN** el panel se oculta y vuelve a verse el texto

### Requirement: Salir al título con Escape
Al pulsar `Escape`, el juego SHALL cerrar el telón y volver al título, con el elemento de menú del que se vino: editor de niveles desde el editor, elegir nivel desde el selector, y continuar (o modo arcade, en arcade) desde la partida. Desde la partida SHALL sonar el sonido de menú y pararse la música. Fuera del modo arcade, el nivel actual SHALL recordarse para continuar. Tras una salida, otra pulsación de `Escape` SHALL ignorarse durante 1,5 s.

#### Scenario: Abandonar el nivel 8
- **WHEN** el jugador está en el nivel 8 y pulsa `Escape`
- **THEN** la música se para, el telón se cierra y se vuelve al título con el nivel 8 como nivel actual

### Requirement: Modo de depuración en pantalla
En modo de depuración, la pantalla de partida SHALL mostrar los fotogramas por segundo y el tiempo por fotograma, actualizados cada 0,5 s. Fuera de ese modo no SHALL verse.

#### Scenario: Sin depuración
- **WHEN** el modo de depuración está desactivado
- **THEN** no se ven los fotogramas por segundo

### Requirement: Reiniciar el nivel
Al pulsar `R` durante la partida, el juego SHALL sonar con el sonido de menú, detener a los personajes y volver a cargar el nivel actual desde su descripción: el nivel del juego, o el nivel de usuario si se jugaba desde el editor. Tras un reinicio, `R` SHALL ignorarse durante 0,5 s.

#### Scenario: Atascado
- **WHEN** una roca ha quedado en una posición sin salida y el jugador pulsa `R`
- **THEN** el nivel vuelve a su estado inicial con el mismo número de enemigos

#### Scenario: Pulsaciones seguidas
- **WHEN** el jugador pulsa `R` dos veces en menos de 0,5 s
- **THEN** el nivel se carga una sola vez

#### Scenario: Nivel de usuario
- **WHEN** el jugador prueba el nivel de usuario 3 desde el editor y pulsa `R`
- **THEN** se vuelve a cargar el nivel de usuario 3

### Requirement: Salir al título con Q
Al pulsar `Q` durante la partida, el juego SHALL sonar con el sonido de menú, parar la música, cerrar el telón y volver al título con la opción de continuar (o modo arcade, en arcade) seleccionada. Fuera del modo arcade, el nivel actual SHALL recordarse para continuar. Tras una salida con `Q`, otra pulsación de `Q` SHALL ignorarse durante 1,5 s.

#### Scenario: Abandonar la partida
- **WHEN** el jugador está en el nivel 8 y pulsa `Q`
- **THEN** vuelve al título y la opción de continuar ofrece el nivel 8

### Requirement: Saltar de nivel en modo de depuración
En modo de depuración, `X` y `Z` SHALL sonar con el sonido de menú y cargar el nivel siguiente y el anterior, con las mismas reglas que el resto del juego para pasar de nivel. Fuera del modo de depuración no SHALL hacer nada.

#### Scenario: Saltar de nivel
- **WHEN** el modo de depuración está activo y el jugador pulsa `X` en el nivel 3
- **THEN** se carga el nivel 4

#### Scenario: Del primero al último
- **WHEN** el modo de depuración está activo y el jugador pulsa `Z` en el nivel 1 de la versión de pago
- **THEN** se carga el nivel 200

#### Scenario: Depuración desactivada
- **WHEN** el modo de depuración está desactivado y el jugador pulsa `X`
- **THEN** no ocurre nada

### Requirement: Contador de enemigos
Cada demonio, santo o gárgola eliminado SHALL restarse del contador de enemigos del nivel cuando desaparece, y el texto `Daemons: E` SHALL actualizarse en ese momento.

#### Scenario: Primer enemigo eliminado
- **WHEN** en el nivel 1, con `Daemons: 2`, desaparece un demonio golpeado
- **THEN** la pantalla muestra `Daemons: 1`

### Requirement: Nivel completado
Cuando el contador de enemigos llega a cero fuera del modo arcade, el juego SHALL sonar el nivel completado, mostrar el rótulo de nivel completado y retirar el control a los dos personajes. En un nivel del juego, el rótulo SHALL ser `¡Nivel N completado!` en el idioma activo, el nivel SHALL quedar resuelto en el progreso y, tras la transición con telón de pasar de nivel, SHALL cargarse el siguiente nivel.

#### Scenario: Eliminar al último enemigo
- **WHEN** el jugador elimina al último enemigo del nivel 5 con el juego en castellano
- **THEN** aparece `¡Nivel 5 completado!`, nadie puede moverse, el nivel 5 queda resuelto y después se carga el nivel 6

#### Scenario: Último nivel con todos resueltos
- **WHEN** el jugador completa el nivel 200 de la versión de pago y el resto de niveles ya estaban resueltos
- **THEN** se abre la escena final `Ending10`

### Requirement: Nivel de usuario completado
Cuando el contador de enemigos llega a cero en un nivel de usuario, el juego SHALL sonar el nivel completado, mostrar `¡Nivel completado!` en el idioma activo, retirar el control y volver al editor de niveles con la transición del telón, sin tocar el progreso del modo historia.

#### Scenario: Probar un nivel desde el editor
- **WHEN** el jugador elimina al último enemigo del nivel de usuario 3
- **THEN** aparece `¡Nivel completado!`, se vuelve al editor y el progreso del modo historia no cambia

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
