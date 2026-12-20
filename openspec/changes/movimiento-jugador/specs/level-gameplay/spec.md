# Spec Delta

## ADDED Requirements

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
