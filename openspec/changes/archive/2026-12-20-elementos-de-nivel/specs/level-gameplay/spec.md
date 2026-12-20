# Spec Delta

## ADDED Requirements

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
