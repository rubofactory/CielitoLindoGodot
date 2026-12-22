# display Specification

## Purpose

Describe cómo se presenta la imagen del juego en el monitor del jugador: ventana, proporción, área visible, nitidez de los píxeles, cadencia de imagen y cursor. Todo igual que en la versión Unity.

## Requirements

### Requirement: Pantalla completa
El juego SHALL arrancar en pantalla completa sin bordes, a la resolución del escritorio.

#### Scenario: Arranque normal
- **WHEN** el jugador abre el juego
- **THEN** el juego ocupa toda la pantalla, sin bordes ni barra de título

### Requirement: Proporción fija de 1.85:1
La imagen del juego SHALL tener siempre una proporción de 1.85:1. Si la pantalla tiene otra proporción, el espacio sobrante SHALL rellenarse con bandas negras centradas: laterales si la pantalla es más ancha, arriba y abajo si es más estrecha.

#### Scenario: Monitor 16:9
- **WHEN** el juego se muestra en un monitor de 1920×1080
- **THEN** la imagen ocupa unos 1920×1038 píxeles y quedan dos bandas negras de unos 21 píxeles arriba y abajo

#### Scenario: Monitor ultrapanorámico
- **WHEN** el juego se muestra en un monitor de 2560×1080
- **THEN** la imagen ocupa 1998×1080 centrada y quedan bandas negras a izquierda y derecha

#### Scenario: Cambio de tamaño de ventana
- **WHEN** cambia el tamaño de la ventana del juego
- **THEN** las bandas se recalculan para mantener 1.85:1

### Requirement: Área visible del mundo
En las escenas del juego, la imagen SHALL mostrar 18 unidades del mundo de alto (288 píxeles de sprite a 16 píxeles por unidad), y en la escena del logo, 10 unidades. El área visible SHALL escalar con la pantalla sin cambiar lo que se ve.

#### Scenario: Misma vista en dos resoluciones
- **WHEN** se compara la misma escena a 1280×720 y a 1920×1080
- **THEN** se ven los mismos elementos en las mismas posiciones relativas; solo cambia el tamaño

### Requirement: Píxeles nítidos
Los sprites SHALL dibujarse sin suavizado (vecino más próximo), salvo los que en el original usan filtrado bilineal.

#### Scenario: Sprite ampliado
- **WHEN** un sprite de 32×32 se muestra a 3,75 píxeles de pantalla por píxel de sprite
- **THEN** sus bordes se ven nítidos, sin difuminado

### Requirement: Cadencia de imagen
Si la frecuencia del monitor es de 75 Hz o menos, el juego SHALL sincronizarse con el monitor (V-Sync). Si es mayor o no se conoce, SHALL desactivar V-Sync y limitar la imagen a 60 fotogramas por segundo.

#### Scenario: Monitor de 60 Hz
- **WHEN** el juego arranca en un monitor de 60 Hz
- **THEN** el V-Sync está activo

#### Scenario: Monitor de 144 Hz
- **WHEN** el juego arranca en un monitor de 144 Hz
- **THEN** el V-Sync está desactivado y el juego no supera 60 fotogramas por segundo

### Requirement: Cursor del ratón
El cursor del ratón SHALL estar oculto y bloqueado en el centro de la ventana en todo el juego excepto en el editor de niveles, donde SHALL verse y moverse libremente. El cambio SHALL aplicarse como mucho un segundo después de entrar o salir del editor.

#### Scenario: Partida
- **WHEN** el jugador está en el título o jugando un nivel
- **THEN** el cursor no se ve

#### Scenario: Editor de niveles
- **WHEN** el jugador entra en el editor de niveles
- **THEN** en menos de un segundo el cursor se ve y se puede mover por toda la pantalla

### Requirement: Escala de resolución
El juego SHALL dibujarse a una fracción de la resolución del escritorio: 1, 0,75, 0,5 o 0,375. Cada lado se redondea al entero más próximo, luego al par inferior, y nunca baja de 2. La imagen SHALL ampliarse para ocupar toda la pantalla, con la proporción 1.85:1 de siempre. Cambiar de escala SHALL avanzar o retroceder de forma circular.

#### Scenario: Escalas en un escritorio de 1920×1080
- **WHEN** el jugador recorre las escalas desde la completa
- **THEN** la resolución pasa por 1440×810, 960×540 y 720×404 (405 se baja al par), y vuelve a 1920×1080

#### Scenario: Retroceder desde la completa
- **WHEN** la escala es la completa y el jugador la cambia hacia atrás
- **THEN** la escala pasa a 0,375

### Requirement: Escala de resolución guardada
La escala elegida SHALL guardarse como preferencia del jugador en cuanto cambia y aplicarse al arrancar el juego, antes de la primera escena. Un valor guardado fuera de rango SHALL ajustarse a la escala válida más próxima. Sin preferencia, SHALL usarse la escala completa.

#### Scenario: Escala recordada
- **WHEN** el jugador elige la escala 0,5 y reinicia el juego
- **THEN** el juego arranca dibujándose a la mitad de la resolución del escritorio

#### Scenario: Valor fuera de rango
- **WHEN** la preferencia guardada vale 7
- **THEN** el juego usa la escala 0,375
