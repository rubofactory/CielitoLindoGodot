# game-state Specification

## Purpose

Describe el estado de juego que comparten todas las escenas durante una sesión: en qué pantalla está el jugador, qué nivel juega, cuántos niveles hay, quién tiene el control, el modo depuración y el modo arcade. Los valores y reglas son los de la versión Unity.

## Requirements

### Requirement: Estado compartido entre escenas
El estado de juego SHALL existir desde que arranca el juego, SHALL conservarse al cambiar de escena durante toda la sesión y SHALL volver a sus valores iniciales al abrir el juego de nuevo.

#### Scenario: Nivel actual al cambiar de escena
- **WHEN** el nivel actual es el 7 y el juego pasa del título a la escena de juego
- **THEN** la escena de juego ve el nivel actual 7

### Requirement: Valores iniciales
Al arrancar, el estado SHALL valer: pantalla `InTitle`, opción de menú `StartAtLevel`, nivel actual 1, nivel de usuario actual 1, nivel mínimo 1, jugadores 1, ayuda de controles `None`, control `MainPlayer`, índice de telón 0, modo arcade apagado y sin game over. Los contadores de arcade SHALL valer 0, con un trueno nuevo cada 10 niveles. El límite de la versión gratuita SHALL ser 50 niveles y el de niveles de usuario, 200.

#### Scenario: Arranque
- **WHEN** el juego arranca
- **THEN** el estado de juego tiene exactamente esos valores

### Requirement: Valores de las enumeraciones
Las enumeraciones del estado (pantalla, plataforma, licencia, ayuda de controles, opción de menú y jugador con el control) SHALL tener los mismos valores, en el mismo orden y con los mismos números que en el original. Los valores nuevos SHALL añadirse al final.

#### Scenario: Opción de menú guardada como número
- **WHEN** una escena portada guarda la opción de menú 18 (`ArcadeMode`)
- **THEN** el juego la interpreta como `ArcadeMode`, igual que en el original

### Requirement: Nivel máximo del juego
El nivel máximo SHALL ser el mayor número de la primera columna del fichero de niveles del juego. Las líneas cuya primera columna no sea un número entero SHALL ignorarse. En la versión gratuita SHALL ser 50. Si el fichero no existe, SHALL ser 1 y SHALL registrarse un error. Se calcula una vez al arrancar.

#### Scenario: Versión completa
- **WHEN** el fichero de niveles tiene niveles numerados del 1 al N, con líneas de notas intercaladas
- **THEN** el nivel máximo es N

#### Scenario: Versión gratuita
- **WHEN** el juego es la versión gratuita
- **THEN** el nivel máximo es 50 sin leer el fichero

### Requirement: Jugador con el control
El control SHALL corresponder a uno de tres valores: jugador principal, compañero o nadie. El juego SHALL poder darlo al jugador principal, quitárselo a todos o intercambiarlo entre principal y compañero; el intercambio no SHALL hacer nada si nadie tiene el control. Mientras la pantalla actual no sea la de juego (`InGame`), el control SHALL pasar a nadie en cada fotograma.

#### Scenario: Cambiar de jugador
- **WHEN** el jugador principal tiene el control y se pide el intercambio
- **THEN** el compañero pasa a tener el control

#### Scenario: Fuera de la partida
- **WHEN** la pantalla actual es el título
- **THEN** nadie tiene el control, aunque se haya dado al jugador principal

### Requirement: Modo depuración
El modo depuración SHALL empezar encendido en las ejecuciones desde el editor y en las exportaciones de depuración, y apagado en las de publicación. Se fija una sola vez al arrancar el juego, y otras partes del juego pueden cambiarlo después.

#### Scenario: Exportación de publicación
- **WHEN** se arranca una exportación de publicación
- **THEN** el modo depuración está apagado

#### Scenario: Ejecución desde el editor
- **WHEN** se ejecuta el juego desde el editor de Godot
- **THEN** el modo depuración está encendido
