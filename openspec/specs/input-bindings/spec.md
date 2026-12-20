# input-bindings Specification

## Purpose

Fija qué teclas y botones de mando reconoce el juego y cómo se comportan los ejes de dirección, para que los controles sean idénticos a los de la versión Unity. Qué hace cada entrada en cada pantalla lo describen las capacidades de esas pantallas.

## Requirements

### Requirement: Teclas reconocidas
El juego SHALL reconocer exactamente estas teclas del teclado: flechas, W, A, S, D, Enter, Enter del teclado numérico, Escape, Ctrl izquierdo, Espacio, C, R, Q, G, Z y X. Cada pantalla SHALL leer estas teclas por su función, y las teclas SHALL ser las mismas que en el original.

#### Scenario: Recargar nivel
- **WHEN** el jugador pulsa R durante una partida
- **THEN** el juego recibe la orden de recargar el nivel

#### Scenario: Tecla no usada
- **WHEN** el jugador pulsa F en cualquier pantalla
- **THEN** no ocurre nada

### Requirement: Botón principal
La acción principal (equivalente a `Fire1` del original) SHALL activarse con Ctrl izquierdo y con el botón 0 del mando (A en un mando Xbox).

#### Scenario: Mando en un menú
- **WHEN** el jugador pulsa el botón A del mando en un menú
- **THEN** el menú lo trata igual que la acción principal del teclado

### Requirement: Ejes de dirección
El juego SHALL ofrecer un eje horizontal y otro vertical con valor entre −1 y 1, a partir de las flechas, de A/D y W/S y del stick izquierdo del mando. Con teclado, el valor SHALL subir hacia ±1 a razón de 3 unidades por segundo mientras se pulsa y bajar a 0 a la misma razón al soltar. Al pulsar la dirección contraria SHALL saltar a 0 antes de cambiar de sentido. El stick SHALL tener una zona muerta de 0,19.

#### Scenario: Mantener la flecha derecha
- **WHEN** el jugador mantiene la flecha derecha desde reposo
- **THEN** el eje horizontal vale aproximadamente 0,5 a los 0,17 segundos y 1 a partir de 0,33 segundos

#### Scenario: Cambio de sentido
- **WHEN** el eje horizontal vale 1 y el jugador pasa a pulsar la flecha izquierda
- **THEN** el eje salta a 0 en ese fotograma y después baja hacia −1

#### Scenario: Stick casi en reposo
- **WHEN** el stick izquierdo está desviado 0,1 en horizontal
- **THEN** el eje horizontal vale 0
