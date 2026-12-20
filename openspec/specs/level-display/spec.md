# level-display Specification

## Purpose

Describe cómo se dibuja un nivel en la escena de juego a partir de sus datos (celdas de fondo, plataformas, escaleras, elementos y personajes) y cómo se borra al cambiar de nivel, con las mismas posiciones y el mismo aspecto que la versión Unity.

## Requirements

### Requirement: Celda de un nivel en pantalla
La fila `r` (0 arriba) y la columna `c` de un nivel SHALL corresponder a la celda `(c, 10 − r)` del grid de la escena, de 2 × 2 unidades. Los elementos SHALL colocarse en el centro de su celda, y los personajes centrados en horizontal con los pies en el borde inferior de la celda.

#### Scenario: Jugador del nivel 1
- **WHEN** se dibuja el nivel 1, con el jugador en la fila 5 y la columna 4
- **THEN** el jugador está en la celda (4, 5), con los pies en su borde inferior, en la misma posición de pantalla que en la versión Unity

#### Scenario: Roca del nivel 1
- **WHEN** se dibuja el nivel 1, con una roca en la fila 5 y la columna 8
- **THEN** la roca ocupa el centro de la celda (8, 5)

### Requirement: Fondo, plataformas y escaleras
Cada celda de fondo, plataforma o escalera del nivel SHALL pintarse como tile en su capa. El fondo SHALL pintarse en todas las celdas leídas, aunque tengan otro elemento.

#### Scenario: Celda con roca
- **WHEN** una celda del nivel tiene una roca
- **THEN** esa celda tiene también su tile de fondo detrás de la roca

### Requirement: Aspecto de las plataformas
Cada tile de plataforma SHALL dibujarse según cuáles de sus 8 celdas vecinas tienen también plataforma, con las mismas reglas y en el mismo orden que el tile de reglas de la versión Unity, y SHALL redibujarse cuando cambia una vecina.

#### Scenario: Bloque aislado
- **WHEN** se pinta una plataforma sin ninguna otra plataforma alrededor
- **THEN** se ve el mismo sprite que en la versión Unity para un bloque aislado

#### Scenario: Plataforma que se quita
- **WHEN** al cambiar de nivel desaparece la plataforma de la derecha de otra que se queda
- **THEN** la que se queda cambia al sprite que le corresponde sin esa vecina, como en la versión Unity

### Requirement: Elementos y personajes
Cada roca, puerta, decoración, terreno, demonio, gárgola y santo del nivel SHALL aparecer en su celda, creado en ese orden de tipos y, dentro de cada tipo, en el orden de lectura del nivel. El jugador principal SHALL colocarse en su celda de inicio. Si el nivel no tiene segundo jugador, este SHALL colocarse fuera de la vista, en la celda (−2, 12), y SHALL quedar inactivo: ni se ve ni se actualiza.

#### Scenario: Nivel sin segundo jugador
- **WHEN** se dibuja un nivel sin celda `CP`
- **THEN** el segundo jugador no se ve ni se actualiza

#### Scenario: Nivel con segundo jugador
- **WHEN** se dibuja el nivel 200, con el segundo jugador en la fila 1 y la columna 7
- **THEN** el segundo jugador se ve en la celda (7, 9), teñido de amarillo

### Requirement: Borrado del nivel
Antes de dibujar otro nivel, el juego SHALL quitar los tiles de fondo, plataforma, escalera y terreno de la zona de juego (celdas x 1 a 13, y 1 a 10), destruir todos los elementos creados por el nivel anterior, vaciar sus datos y poner a cero el contador de enemigos y su texto. Las celdas de fondo pintadas fuera de esa zona (columna 14 y fila 10 del nivel) SHALL quedarse como estaban.

#### Scenario: Del nivel 200 al 1
- **WHEN** se pasa del nivel 200, con 53 demonios, al nivel 1
- **THEN** no queda ningún elemento del nivel 200 y solo están los del nivel 1

#### Scenario: Columna 14
- **WHEN** se borra un nivel
- **THEN** los tiles de fondo de la columna 14 siguen pintados
