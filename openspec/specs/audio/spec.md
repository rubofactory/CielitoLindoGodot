# audio Specification

## Purpose

Describe los canales de sonido del juego, su mezcla y cómo suenan la música y cada efecto (bucle, tono, volumen relativo y retardo), para que el audio sea idéntico al de la versión Unity.

## Requirements

### Requirement: Canales y mezcla
El sonido SHALL repartirse en los canales Music, Rock, Terrain, Demon, Death, Saint, UI, GodGoku, Logo, Gargoyle y Door, todos dentro de un canal Master. Los volúmenes SHALL ser los del original: Master −0,40 dB, Music −16,82 dB, Logo −6,56 dB, Rock −0,40 dB y 0 dB los demás.

#### Scenario: Música bajo los efectos
- **WHEN** suenan a la vez la música de nivel y el golpe de una roca
- **THEN** la música suena 16,4 dB por debajo del golpe, con los mismos clips que en el original

### Requirement: El sonido continúa entre escenas
La música y los efectos en curso SHALL seguir sonando sin cortes al cambiar de escena, salvo que el juego los pare o los cambie expresamente.

#### Scenario: Del título al nivel
- **WHEN** el jugador pasa del título a una escena que no cambia la música
- **THEN** la música del título sigue sonando sin reiniciarse

### Requirement: Música
Solo SHALL sonar una música a la vez y en bucle. Al empezar una música nueva, la anterior SHALL pararse y el tono SHALL volver a 1. La música de nivel SHALL elegirse al azar entre las pistas de nivel y SHALL admitir que se cambie su tono mientras suena. El juego SHALL saber si la música actual es la del título.

#### Scenario: Cambio de música
- **WHEN** suena la música del título y empieza la del editor de niveles
- **THEN** la del título se para y la del editor suena en bucle desde el principio

#### Scenario: Tono de la música de nivel
- **WHEN** el juego pone el tono de la música de nivel a 1,2
- **THEN** la música sigue desde el mismo punto, más rápida y aguda

### Requirement: Efectos superpuestos
Los efectos de rocas, terreno, demonios, gárgolas, santos, guadaña, pasos e interfaz SHALL poder sonar varias veces a la vez en su canal sin cortarse entre sí.

#### Scenario: Dos rocas seguidas
- **WHEN** caen dos rocas con 0,1 segundos de diferencia
- **THEN** se oyen los dos golpes completos

### Requirement: Variación de tono
Los efectos con variación SHALL sonar con un tono aleatorio en el rango del original: grito de demonio, grito de gárgola, coro celestial y puerta abierta entre 0,8 y 1,2; impacto de guadaña y pasos entre 0,9 y 1,1; trepar entre 0,7 y 0,8. Los efectos sin variación SHALL sonar con tono 1.

#### Scenario: Gritos repetidos
- **WHEN** se oyen varios gritos de demonio seguidos
- **THEN** cada uno suena con un tono distinto dentro del rango 0,8–1,2

### Requirement: Volumen relativo de efectos
Algunos efectos SHALL sonar a una fracción de su volumen: guadaña contra roca al 25 %, pasos y trepar al 70 %, y abrir y cerrar telón al 25 %. El resto SHALL sonar a volumen completo.

#### Scenario: Telón
- **WHEN** se abre el telón
- **THEN** su sonido se reproduce a un 25 % del volumen del clip

### Requirement: Efectos que se reinician
El trueno de GodGoku, la puerta bloqueada y el aterrizaje SHALL reproducirse desde el principio al pedirse, cortando el sonido anterior de ese mismo efecto.

#### Scenario: Puerta bloqueada repetida
- **WHEN** se pide el sonido de puerta bloqueada mientras aún suena
- **THEN** vuelve a empezar desde el principio, con tono 1

### Requirement: Golpe al terreno
Al golpear el terreno SHALL sonar a la vez el impacto de guadaña y el golpe de terreno.

#### Scenario: Romper terreno
- **WHEN** la Muerte golpea un bloque de terreno
- **THEN** se oyen el impacto de guadaña (con variación de tono) y el golpe de terreno

### Requirement: Sonido del logo con retardo
El sonido del logo SHALL poder programarse para empezar tras un retardo en segundos, sin bucle.

#### Scenario: Logo
- **WHEN** la escena del logo pide su sonido con 0,5 segundos de retardo
- **THEN** el sonido empieza 0,5 segundos después y suena una sola vez

### Requirement: Clip ausente
Si se pide la música de nivel y no hay ninguna pista de nivel asignada, el juego SHALL avisar en el registro y seguir sin sonido, sin fallar.

#### Scenario: Sin pistas de nivel
- **WHEN** se pide la música de nivel sin pistas de nivel asignadas
- **THEN** aparece un aviso en el registro y el juego continúa
