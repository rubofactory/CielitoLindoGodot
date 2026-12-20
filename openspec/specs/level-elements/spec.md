# level-elements Specification

## Purpose

Describe el comportamiento de los elementos que el jugador encuentra en un nivel (rocas, terreno, demonios, santos y gárgolas): cómo se mueven por la rejilla, cómo responden al golpe del personaje y cuándo dejan de contar como enemigos, con los tiempos de la versión Unity.

## Requirements

### Requirement: Empujar una roca
Al recibir un golpe, una roca SHALL desplazarse una sola celda en el sentido del golpe, a 50 unidades por segundo, y sonar el golpe de roca al empezar. Solo SHALL moverse si está quieta y apoyada, y si la celda de destino no tiene plataforma, escalera, roca, terreno, demonio, santo, gárgola ni personaje. Si no se cumple, el golpe se pierde.

#### Scenario: Empujar a una celda libre
- **WHEN** una roca apoyada en una plataforma tiene la celda de la derecha libre y el personaje la golpea hacia la derecha
- **THEN** la roca pasa a la celda de la derecha y suena el golpe de roca

#### Scenario: Empujar contra una escalera
- **WHEN** la celda de destino de una roca contiene una escalera
- **THEN** la roca no se mueve

#### Scenario: Empujar contra otra roca
- **WHEN** la celda de destino de una roca contiene otra roca
- **THEN** ninguna de las dos se mueve

### Requirement: Caída de una roca
Una roca sin nada firme debajo (plataforma, escalera en su celda o en la de debajo, roca, terreno, demonio, santo, gárgola o personaje) SHALL caer celda a celda a 30 unidades por segundo hasta apoyarse. Antes de la primera celda de una caída SHALL esperar 0,15 s y, si en ese tiempo aparece apoyo, no SHALL caer. Las celdas siguientes SHALL seguir sin espera. Al apoyarse SHALL sonar el golpe de roca.

#### Scenario: Empujar hacia un hueco
- **WHEN** se empuja una roca hacia una celda libre que no tiene suelo debajo
- **THEN** la roca se desplaza una celda, espera 0,15 s y cae hasta apoyarse, y suena el golpe al llegar

#### Scenario: Roca sobre un personaje
- **WHEN** una roca cae sobre un personaje
- **THEN** la roca se detiene apoyada en el personaje

### Requirement: Romper terreno
Un bloque de terreno SHALL ser sólido hasta que el personaje lo golpea. Entonces SHALL sonar el golpe de terreno, mostrar una explosión de partículas en su sitio y desaparecer, dejando su celda libre para todo lo que se mueve por la rejilla.

#### Scenario: Abrir paso
- **WHEN** el personaje golpea un bloque de terreno que sostiene una roca
- **THEN** el terreno desaparece con una explosión y la roca cae

### Requirement: Caída de un demonio
Un demonio sin golpear SHALL quedarse quieto salvo para caer. Sin nada firme debajo (plataforma, escalera en su celda o en la de debajo, roca, terreno, otro demonio, santo o gárgola, o un personaje), SHALL caer celda a celda a 30 unidades por segundo, con una espera de 0,1 s antes de la primera celda de cada caída.

#### Scenario: Demonio sin suelo
- **WHEN** se rompe el terreno que había bajo un demonio
- **THEN** el demonio espera 0,1 s y cae hasta el siguiente apoyo

### Requirement: Santo fijo
Un santo sin golpear SHALL quedarse fijo en su celda aunque no tenga nada debajo.

#### Scenario: Santo sin suelo
- **WHEN** se rompe el terreno que había bajo un santo
- **THEN** el santo sigue en su celda

### Requirement: Subida de una gárgola
Una gárgola sin golpear SHALL subir celda a celda a 30 unidades por segundo mientras la celda de encima no tenga plataforma, escalera, roca, terreno, demonio, santo, gárgola ni personaje. Antes de la primera celda de cada subida SHALL esperar 0,5 s, semitransparente (alfa 0,5), y si en ese tiempo aparece algo encima, no SHALL subir y SHALL volver a verse opaca. Como en el original, SHALL seguir semitransparente mientras sube esa primera celda y SHALL volver a verse opaca al llegar a ella.

#### Scenario: Gárgola que sube
- **WHEN** el personaje empuja la roca que había encima de una gárgola
- **THEN** la gárgola se vuelve semitransparente, espera medio segundo, sube la primera celda aún semitransparente, se vuelve opaca y sigue subiendo hasta el siguiente obstáculo

### Requirement: Gárgola intocable
Mientras una gárgola espera para subir o está subiendo, un golpe no SHALL eliminarla. Quieta y opaca, un golpe SHALL eliminarla como a un demonio.

#### Scenario: Golpe durante la espera
- **WHEN** el personaje golpea a una gárgola semitransparente
- **THEN** la gárgola sigue en el nivel y el contador de enemigos no cambia

#### Scenario: Golpe a una gárgola quieta
- **WHEN** el personaje golpea a una gárgola quieta y opaca
- **THEN** la gárgola cae a la lava y el contador de enemigos baja en uno

### Requirement: Golpe a un demonio o una gárgola
Un demonio o gárgola golpeado SHALL dejar de ser obstáculo y apoyo en ese momento, y solo SHALL atender el primer golpe. SHALL sonar el impacto y su grito, que es distinto para demonio y gárgola. Tras 0,1 s SHALL dar un pequeño salto, dibujarse delante del resto y, 0,2 s después, caer hacia abajo girando en el sentido del golpe.

#### Scenario: Demonio golpeado
- **WHEN** el personaje golpea a un demonio hacia la derecha
- **THEN** suenan el impacto y el grito del demonio, el demonio deja de bloquear, salta y cae girando en sentido horario

### Requirement: Caída a la lava
Al bajar por debajo de la altura de la lava (2,5 unidades de mundo), un demonio o gárgola golpeado SHALL sonar el chapoteo y mostrar, una sola vez, los dos salpicones de lava a una altura algo variable. 1,5 s después de empezar a caer, el NPC SHALL desaparecer y descontarse del contador de enemigos.

#### Scenario: Salpicón
- **WHEN** un demonio golpeado cae por debajo de la altura de la lava
- **THEN** suena el chapoteo, salpica la lava una vez y, al terminar el tiempo de caída, el contador de enemigos baja en uno

### Requirement: Golpe a un santo
Un santo golpeado SHALL dejar de ser obstáculo y apoyo en ese momento, y solo SHALL atender el primer golpe. SHALL sonar el impacto y el coro celestial. Tras 0,1 s SHALL subir sin gravedad hacia el cielo y, 1,5 s después, desaparecer y descontarse del contador de enemigos.

#### Scenario: Santo golpeado
- **WHEN** el personaje golpea a un santo
- **THEN** suenan el impacto y el coro, el santo sube y, 1,6 s después del golpe, el contador de enemigos baja en uno

### Requirement: Luz celestial
Cuando un santo golpeado supera la altura de 15 unidades de mundo, SHALL aparecer una sola vez, sobre su columna y a 25 unidades de altura, una luz en cono hacia abajo que se apaga en 0,75 s y desaparece. Cambiar de nivel SHALL retirar las luces que queden.

#### Scenario: Luz del santo
- **WHEN** un santo golpeado sube por encima de 15 unidades
- **THEN** aparece la luz celestial sobre su columna y desaparece al cabo de 0,75 s
