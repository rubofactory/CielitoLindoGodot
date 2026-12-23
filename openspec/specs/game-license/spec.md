# game-license Specification

## Purpose

Describe las diferencias entre la versión gratuita (Lite) y la de pago del juego, que se fijan al exportar. Cubre también las exportaciones que se distribuyen para Windows y Linux y los builds de pruebas.

## Requirements

### Requirement: Versión fijada al compilar
Cada exportación SHALL ser gratuita o de pago según su preset, y el jugador no SHALL poder cambiarla durante el juego. La versión gratuita SHALL llevar la etiqueta `cielito_lite`, y la de pago no.

#### Scenario: Exportación de pago
- **WHEN** se exporta con un preset de la versión completa
- **THEN** todas las diferencias de esta especificación se aplican como versión de pago

#### Scenario: Exportación Lite
- **WHEN** se exporta con un preset de la versión Lite
- **THEN** el juego arranca como versión gratuita

### Requirement: Niveles disponibles
La versión gratuita SHALL limitar los niveles disponibles a los 50 primeros. La de pago SHALL ofrecer todos los niveles del fichero de niveles.

#### Scenario: Fin de la versión gratuita
- **WHEN** en la versión gratuita el jugador completa el nivel 50 con todos los niveles resueltos
- **THEN** se muestra el final de la versión gratuita

### Requirement: Contenido exclusivo de pago
En la versión gratuita, el editor de niveles no SHALL aparecer en el menú del título, y los elementos marcados como exclusivos de la versión de pago SHALL ocultarse. La versión gratuita SHALL mostrar un distintivo de versión gratuita, y la de pago no.

#### Scenario: Menú en la versión gratuita
- **WHEN** en la versión gratuita la opción activa es elegir nivel y el jugador pulsa la flecha abajo
- **THEN** la opción activa pasa a opciones, sin pasar por el editor

### Requirement: Nombre y datos de cada versión
La versión de pago SHALL llamarse `CielitoLindo` y la gratuita `CielitoLindo Lite`, en el título de la ventana y en el nombre de su carpeta de datos, dentro de la de `RuboFactory`. El progreso, las preferencias y los niveles de usuario de una versión no SHALL verse desde la otra.

#### Scenario: Datos separados
- **WHEN** el jugador resuelve niveles en la versión Lite y después abre la versión completa
- **THEN** la versión completa muestra su propio progreso, sin los niveles resueltos en la Lite

### Requirement: Exportaciones de Windows y Linux
Cada versión SHALL exportarse para Windows x86 de 32 bits y para Linux x86_64, con todos los textos de idiomas y todos los niveles. Un build de release SHALL llevar la versión `1.YY.MM.DD` del día de la exportación. Si ese día ya hubo un release, SHALL añadirse a la versión una letra que siga a la anterior (`b`, `c`… hasta `z`). Un build de pruebas SHALL ser de depuración, con el modo de depuración del juego activo.

#### Scenario: Segundo release del día
- **WHEN** se hace un release nuevo el día en que ya se hizo el release `1.26.12.23`
- **THEN** el nuevo release lleva la versión `1.26.12.23b`

#### Scenario: Build de pruebas
- **WHEN** se arranca un build de pruebas
- **THEN** se ve el contador de FPS del modo de depuración

#### Scenario: Juego exportado
- **WHEN** se arranca un build de release en castellano
- **THEN** el título muestra sus textos en castellano y elegir nivel ofrece los niveles de su versión
