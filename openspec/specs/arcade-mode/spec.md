# arcade-mode Specification

## Purpose

Describe el modo arcade: una partida contrarreloj desde el nivel 1 en la que completar niveles da tiempo y truenos, reiniciar quita tiempo y quedarse sin tiempo termina la partida. También las pantallas de fin del arcade y la vuelta al título.

## Requirements

### Requirement: Empezar el arcade
Al entrar en la partida en modo arcade, el juego SHALL empezar en el nivel 1, sin introducción, con 30 s en el temporizador, 3 truenos y los contadores de niveles completados y demonios eliminados a cero. El temporizador, el icono del trueno y el número de truenos (`x3`) SHALL verse en pantalla. En modo historia SHALL ocultarse los tres.

#### Scenario: Arcade desde el título
- **WHEN** el jugador activa modo arcade en el título
- **THEN** empieza el nivel 1 con `0:30` en el temporizador y `x3` junto al trueno

#### Scenario: Modo historia
- **WHEN** el jugador empieza el modo historia
- **THEN** no se ven el temporizador ni los truenos

### Requirement: Temporizador
En modo arcade, el temporizador SHALL restar un segundo cada segundo mientras se juega un nivel y mostrar el tiempo que queda como minutos y segundos con dos cifras (`m:ss`). SHALL pararse al completar un nivel y seguir, sin reiniciarse, al empezar el siguiente.

#### Scenario: Cuenta atrás
- **WHEN** pasan 5 s desde que empieza el arcade
- **THEN** el temporizador muestra `0:25`

#### Scenario: Más de un minuto
- **WHEN** quedan 75 s
- **THEN** el temporizador muestra `1:15`

### Requirement: Tiempo por nivel completado
Completar un nivel en modo arcade SHALL sumar 31 s al temporizador, mostrar el rótulo verde `+ 30`, que se desvanece en unos 2,5 s, y sonar el sonido de subida de nivel en lugar del de nivel completado. El nivel completado SHALL contar en los niveles completados del arcade.

#### Scenario: Nivel completado con 12 s
- **WHEN** el jugador completa un nivel con 12 s en el temporizador
- **THEN** el temporizador pasa a `0:43`, aparece `+ 30` en verde y suena la subida de nivel

### Requirement: Penalización al reiniciar
Reiniciar el nivel en modo arcade SHALL restar 9 s al temporizador, sin bajar de 0, mostrar el rótulo rojo `- 10`, que se desvanece en unos 2 s, y sonar el aviso de penalización.

#### Scenario: Reiniciar con 20 s
- **WHEN** el jugador reinicia el nivel con 20 s en el temporizador
- **THEN** el temporizador pasa a `0:11`, aparece `- 10` en rojo y suena el aviso

#### Scenario: Reiniciar con 5 s
- **WHEN** el jugador reinicia el nivel con 5 s en el temporizador
- **THEN** el temporizador pasa a `0:00`

### Requirement: Aviso de poco tiempo
Con 10 s o menos en el temporizador, la música del nivel SHALL sonar más rápida y aguda (tono 1,1) y el temporizador SHALL latir. Por encima de 10 s, o al completar el nivel, la música SHALL volver a su tono normal y el temporizador a su tamaño.

#### Scenario: Entrar en el aviso
- **WHEN** el temporizador baja a `0:10`
- **THEN** la música se acelera y el temporizador late

#### Scenario: Salir del aviso
- **WHEN** el jugador completa un nivel con 8 s
- **THEN** la música vuelve a su tono normal y el temporizador deja de latir

### Requirement: Truenos
En modo arcade, cada 10 niveles completados SHALL sumar un trueno. 0,75 s después de completar el nivel, el número de truenos SHALL actualizarse, ponerse verde y latir durante 2 s, con el sonido de subida de nivel, y después volver a su color y tamaño.

#### Scenario: Décimo nivel
- **WHEN** el jugador completa su décimo nivel en el arcade con 3 truenos
- **THEN** el contador pasa a `x4` en verde y late 2 s

### Requirement: Game over
Cuando el temporizador llega a `0:00`, el jugador SHALL perder el control, la música SHALL volver a su tono normal y SHALL sonar el efecto de fin de partida. 2 s después SHALL cerrarse el telón y abrirse la pantalla de game over. Si el último demonio cae después, el nivel no SHALL contar como completado.

#### Scenario: Se acaba el tiempo
- **WHEN** el temporizador llega a `0:00`
- **THEN** el jugador deja de moverse, suena el fin de partida y 2 s después se cierra el telón y aparece la pantalla de game over

#### Scenario: Demonio tras el game over
- **WHEN** el último demonio del nivel cae después de llegar a `0:00`
- **THEN** no suma tiempo ni cuenta como nivel completado

### Requirement: Fin del arcade
Completar en modo arcade el último nivel disponible de la versión SHALL abrir la pantalla de fin del arcade en lugar del siguiente nivel. Cualquier otro nivel completado SHALL llevar al siguiente.

#### Scenario: Último nivel de la versión de pago
- **WHEN** el jugador completa en arcade el último nivel de la versión de pago
- **THEN** aparece la pantalla de fin del arcade

### Requirement: Progreso del modo historia intacto
El modo arcade no SHALL cambiar el progreso guardado del modo historia ni su nivel actual: ni los niveles completados ni el último nivel jugado.

#### Scenario: Volver al modo historia
- **WHEN** el jugador completa 5 niveles en arcade, vuelve al título y elige continuar
- **THEN** continúa en el mismo nivel que antes del arcade y con los mismos niveles resueltos

### Requirement: Pantallas de fin del arcade
Las pantallas de game over y de fin del arcade SHALL mostrar su rótulo traducido ("Game Over" o "¡Has terminado el juego en el modo arcade!"), los niveles completados y los demonios eliminados en el arcade, un santo y un demonio animados y la opción `- Volver -` latiendo. Al abrirse SHALL abrirse el telón y sonar su propia música en bucle.

#### Scenario: Game over tras 12 niveles
- **WHEN** aparece la pantalla de game over tras completar 12 niveles y eliminar 30 demonios
- **THEN** se lee "Niveles completados: 12" y "Daemons: 30", y suena la música de game over

#### Scenario: Idioma activo
- **WHEN** el idioma activo es inglés y aparece la pantalla de fin del arcade
- **THEN** los textos se ven en inglés

### Requirement: Volver al título desde el fin del arcade
En las pantallas de game over y de fin del arcade, `Enter` o el botón principal SHALL sonar el sonido de menú y cargar el título 0,25 s después. `Escape` SHALL llevar al título al momento. En los dos casos el título SHALL tener seleccionada la opción modo arcade.

#### Scenario: Enter en game over
- **WHEN** el jugador pulsa `Enter` en la pantalla de game over
- **THEN** suena el sonido de menú y 0,25 s después aparece el título con modo arcade resaltada

#### Scenario: Escape en el fin del arcade
- **WHEN** el jugador pulsa `Escape` en la pantalla de fin del arcade
- **THEN** aparece el título con modo arcade resaltada
