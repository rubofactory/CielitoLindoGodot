# player-movement Specification

## Purpose

Describe cómo se mueve por la rejilla del nivel el personaje que controla el jugador, cómo interactúa con lo que tiene al lado (guadaña y puertas), cómo se reparte el control entre los dos personajes y qué animación y sonidos acompañan a cada estado, con los tiempos de la versión Unity.

## Requirements

### Requirement: Movimiento por celdas
El personaje controlado SHALL moverse de celda en celda con las flechas: cada pulsación, o mientras se mantenga la flecha, SHALL desplazarlo una celda a 10 unidades por segundo y dejarlo alineado con la rejilla. Mientras está a mitad de un paso no SHALL aceptar otra orden de movimiento. Solo SHALL atender las flechas si está apoyado sobre algo firme o en una escalera.

#### Scenario: Caminar a la derecha
- **WHEN** el personaje está sobre suelo firme con la celda de la derecha libre y el jugador pulsa la flecha derecha
- **THEN** el personaje avanza una celda a la derecha en 0,2 s y se detiene alineado con la rejilla

#### Scenario: Flecha mantenida
- **WHEN** el jugador mantiene la flecha derecha con tres celdas libres delante
- **THEN** el personaje avanza celda a celda sin detenerse entre ellas

### Requirement: Obstáculos a los lados
Una plataforma, una roca, un demonio, santo o gárgola sin golpear o el otro personaje en la celda contigua SHALL impedir el paso hacia ese lado. El terreno no SHALL impedirlo.

#### Scenario: Muro delante
- **WHEN** la celda de la derecha contiene una plataforma o el otro personaje y el jugador pulsa la flecha derecha
- **THEN** el personaje no avanza

#### Scenario: Terreno delante
- **WHEN** la celda de la derecha contiene terreno y el jugador pulsa la flecha derecha
- **THEN** el personaje avanza a esa celda
### Requirement: Giro con pausa
Al pulsar la flecha del sentido contrario al que mira, el personaje SHALL girarse. Si se había movido en horizontal en el último medio segundo, SHALL quedarse quieto 0,2 s antes de poder avanzar en el nuevo sentido; si no, SHALL avanzar en el mismo momento.

#### Scenario: Cambio de sentido inmediato
- **WHEN** el personaje acaba de caminar a la derecha y el jugador pulsa la flecha izquierda
- **THEN** el personaje mira a la izquierda y empieza a avanzar 0,2 s después

#### Scenario: Giro desde parado
- **WHEN** el personaje lleva más de medio segundo quieto mirando a la derecha y el jugador pulsa la flecha izquierda
- **THEN** el personaje mira a la izquierda y empieza a avanzar en ese momento

### Requirement: Escaleras
El personaje SHALL poder subir solo cuando está en una escalera y la celda superior no tiene plataforma, roca, terreno, un demonio, santo o gárgola sin golpear, ni al otro personaje. SHALL poder bajar siempre que la celda inferior no sea sólida, también si debajo hay una escalera. Estar en una escalera o justo encima de ella SHALL impedir que caiga.

#### Scenario: Subir por una escalera
- **WHEN** el personaje está en una escalera con la celda superior libre y el jugador pulsa la flecha arriba
- **THEN** el personaje sube una celda

#### Scenario: Flecha arriba fuera de escalera
- **WHEN** el personaje no está en una escalera ni delante de una puerta y el jugador pulsa la flecha arriba
- **THEN** el personaje no se mueve

#### Scenario: De pie sobre una escalera
- **WHEN** el personaje está justo encima del extremo superior de una escalera
- **THEN** el personaje no cae y puede bajar por ella con la flecha abajo

### Requirement: Gravedad
Cuando no hay nada firme bajo el personaje (plataforma, terreno, roca, demonio, santo, gárgola, el otro personaje o una escalera), el personaje SHALL caer celda a celda hasta apoyarse. Antes de la primera celda de una caída SHALL esperar 0,1 s, y las siguientes celdas SHALL seguir sin espera. Si durante esa espera aparece apoyo, no SHALL caer. Mientras puede caer no SHALL poder moverse en horizontal.

#### Scenario: Salir de un borde
- **WHEN** el personaje camina hasta una celda con tres celdas vacías debajo
- **THEN** el personaje espera 0,1 s, cae las tres celdas sin pararse y se oye el sonido de aterrizaje al apoyarse

#### Scenario: Apoyo sobre el otro personaje
- **WHEN** un personaje está justo encima del otro
- **THEN** el de arriba se apoya en el de abajo y no cae

### Requirement: Golpe de guadaña
Cuando el personaje puede moverse, no está cayendo y el jugador pulsa hacia un lado en el que hay una roca, terreno o un demonio, santo o gárgola sin golpear en la celda contigua, SHALL golpearlo con la guadaña y su animación de ataque. Cómo responde cada elemento al golpe no forma parte de esta capacidad.

#### Scenario: Cayendo
- **WHEN** el personaje está cayendo junto a una roca y el jugador pulsa hacia ella
- **THEN** no hay golpe

### Requirement: Golpear una roca
Al golpear una roca, el personaje SHALL pedirle que se desplace una celda en el sentido del golpe, sonar el golpe de guadaña contra roca y quedarse en su sitio 0,25 s.

#### Scenario: Golpear una roca
- **WHEN** hay una roca a la izquierda del personaje y el jugador pulsa la flecha izquierda
- **THEN** el personaje ataca, la roca recibe la orden de desplazarse una celda a la izquierda, suena el golpe y el personaje no se mueve durante 0,25 s

### Requirement: Golpear terreno
Al golpear un bloque de terreno, el personaje SHALL pedirle que se deshaga y avanzar a su celda.

#### Scenario: Golpear terreno
- **WHEN** hay un bloque de terreno a la derecha del personaje y el jugador pulsa la flecha derecha
- **THEN** el personaje ataca, el terreno recibe la orden de deshacerse y el personaje avanza a su celda

### Requirement: Golpear a un demonio, santo o gárgola
Al golpear a un demonio, santo o gárgola sin golpear, el personaje SHALL golpearlo en el sentido en que mira y avanzar a su celda.

#### Scenario: Golpear a un demonio
- **WHEN** hay un demonio sin golpear a la derecha del personaje y el jugador pulsa la flecha derecha
- **THEN** el personaje ataca, el demonio recibe el golpe hacia la derecha y el personaje avanza a su celda
### Requirement: Puertas
Una puerta SHALL estar bloqueada mientras algo ocupe la celda que hay delante de ella. Cuando el personaje está delante de una puerta y pulsa la flecha arriba sin poder subir, SHALL ir a la otra puerta del nivel si no está bloqueada: suena la puerta al abrirse, la puerta de origen se anima y el personaje aparece delante de la de destino. Si está bloqueada, SHALL sonar el aviso de puerta bloqueada y el personaje no SHALL moverse. En los dos casos el movimiento SHALL bloquearse 0,5 s.

#### Scenario: Puerta libre
- **WHEN** el personaje está delante de una puerta, la otra puerta está libre y el jugador pulsa la flecha arriba
- **THEN** la puerta de origen se abre y el personaje aparece delante de la otra puerta

#### Scenario: Puerta ocupada
- **WHEN** una roca está delante de la puerta de destino y el jugador pulsa la flecha arriba delante de la de origen
- **THEN** suena el aviso de puerta bloqueada y el personaje se queda donde estaba

### Requirement: Un solo personaje con el control
Solo el personaje que tiene el control SHALL responder a las flechas y a las teclas de partida. El nivel SHALL empezar con el control en el jugador principal, y al cargar un nivel los dos personajes SHALL quedar quietos en su celda inicial, sin terminar un paso anterior.

#### Scenario: Recargar a mitad de un paso
- **WHEN** el personaje está a mitad de un paso y se vuelve a cargar el nivel
- **THEN** el personaje aparece en su celda inicial, quieto, sin terminar el paso anterior

### Requirement: Cambio de personaje con la guadaña
En los niveles con segundo jugador, al pulsar `C` el personaje controlado SHALL lanzar su guadaña hacia el otro, girando a 1000 grados por segundo y volando a 20 unidades por segundo. Nadie SHALL tener el control mientras vuela, como mucho 2 s, y 0,1 s después de llegar el control SHALL pasar al otro personaje. En los niveles sin segundo jugador, `C` no SHALL hacer nada.

#### Scenario: Cambiar de personaje
- **WHEN** el jugador principal tiene el control en un nivel con segundo jugador y el jugador pulsa `C`
- **THEN** la guadaña vuela hasta el segundo jugador y, al llegar, las flechas mueven al segundo jugador

#### Scenario: Nivel sin segundo jugador
- **WHEN** el nivel no tiene segundo jugador y el jugador pulsa `C`
- **THEN** no se lanza la guadaña y el jugador principal conserva el control

### Requirement: Número de jugadores
El juego SHALL contar 2 jugadores en los niveles con segundo jugador y 1 en el resto. La ayuda de controles de la partida SHALL usar ese número.

#### Scenario: Nivel con segundo jugador
- **WHEN** se juega el nivel 200, que tiene segundo jugador
- **THEN** el juego cuenta 2 jugadores
### Requirement: Animación del personaje
El personaje SHALL mostrar la animación de su estado: de pie, andando, cayendo, subiendo o bajando por una escalera, quieto en una escalera, aguantando lo que tiene encima (una roca o un demonio, santo o gárgola sin golpear) y atacando. El que no tiene el control SHALL mostrarse sin guadaña en la variante de pie, en escalera o aguantando. El personaje SHALL mirar hacia el último lado al que se movió.

#### Scenario: Personaje sin control
- **WHEN** el jugador principal lanza la guadaña al segundo jugador
- **THEN** el jugador principal se ve de pie sin guadaña

#### Scenario: Roca encima
- **WHEN** el personaje tiene una roca en la celda de encima
- **THEN** el personaje se ve aguantando la roca

### Requirement: Sonidos del personaje
Al andar SHALL sonar los pasos y, al subir o bajar por una escalera, el sonido de escalera. Al apoyarse tras una caída SHALL sonar el aterrizaje. Como en el original, el suelo se detecta un poco antes de llegar y el clip vuelve a empezar en esos últimos fotogramas de la caída, así que se oye un solo aterrizaje; mientras sigue apoyado no SHALL volver a sonar.

#### Scenario: Aterrizaje
- **WHEN** el personaje cae dos celdas y se apoya
- **THEN** se oye un aterrizaje al llegar al suelo y no vuelve a sonar mientras sigue apoyado
