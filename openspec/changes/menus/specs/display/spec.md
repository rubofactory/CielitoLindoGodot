# Spec Delta

## ADDED Requirements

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
