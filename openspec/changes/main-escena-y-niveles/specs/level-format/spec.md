# Spec Delta

## ADDED Requirements

### Requirement: Último nivel cargado
Al cargar un nivel del juego fuera del modo arcade, el juego SHALL guardar el progreso con ese nivel como último cargado, con el estado de los niveles que tenga en ese momento. Cargar un nivel de usuario o jugar en modo arcade no SHALL modificar el progreso guardado.

#### Scenario: Cargar el nivel 9
- **WHEN** se carga el nivel 9 del juego en modo historia
- **THEN** el progreso guardado tiene el nivel 9 como último cargado y conserva los niveles resueltos

#### Scenario: Modo arcade
- **WHEN** se carga el nivel 9 en modo arcade
- **THEN** el progreso guardado no cambia

#### Scenario: Nivel de usuario
- **WHEN** se carga el nivel de usuario 3
- **THEN** el progreso guardado no cambia
