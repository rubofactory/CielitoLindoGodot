# level-editor Specification

## Purpose

Describe el editor con el que el jugador crea, guarda y prueba sus propios niveles dentro de la pantalla de juego: la paleta de brochas, la rejilla, los límites, los botones y el cambio de nivel de usuario, con los tiempos y textos de la versión Unity.

## Requirements

### Requirement: Entrar en el editor
Al entrar en el editor SHALL abrirse el último nivel de usuario elegido en el editor, o el 1 si nunca se ha elegido ninguno, con el texto `Nivel: U` y el número en el idioma activo. La brocha seleccionada SHALL ser la de plataforma, con el selector sobre ella. El puntero del ratón SHALL verse mientras se está en el editor, y en el resto del juego SHALL estar oculto.

#### Scenario: Primera vez en el editor
- **WHEN** el jugador entra en el editor sin haber elegido nunca un nivel de usuario
- **THEN** se abre el nivel de usuario 1, se lee `Nivel: U1`, la brocha es la de plataforma y el puntero se ve

#### Scenario: Volver al editor
- **WHEN** el jugador pasó al nivel de usuario 5, salió del editor y vuelve a entrar
- **THEN** se abre el nivel de usuario 5

### Requirement: Elegir brocha
La paleta SHALL ofrecer once brochas: plataforma, escalera, roca, terreno, demonio, santo, gárgola, jugador principal, segundo jugador, puerta y borrador. Un clic sobre una brocha SHALL seleccionarla y poner el selector sobre ella.

#### Scenario: Elegir el demonio
- **WHEN** el jugador hace clic en la brocha del demonio
- **THEN** el selector pasa a la brocha del demonio y los clics siguientes en la rejilla ponen demonios

### Requirement: Colocar en la rejilla
Un clic en una celda del área editable (11 columnas × 8 filas) SHALL sustituir lo que haya en ella por el elemento de la brocha seleccionada, también cuando la celda ya tiene un elemento colocado. Plataformas y escaleras SHALL verse como en la partida, y las plataformas contiguas SHALL unirse igual que en ella. Los demás elementos SHALL verse con su dibujo en el centro de la celda. El borrador SHALL dejar la celda vacía.

#### Scenario: Sustituir un elemento
- **WHEN** una celda contiene una roca y el jugador hace clic en ella con la brocha del demonio
- **THEN** la roca desaparece y la celda contiene un demonio

#### Scenario: Borrar una celda
- **WHEN** el jugador hace clic con el borrador en una celda con una escalera
- **THEN** la celda queda vacía

### Requirement: Límites por nivel
Un nivel de usuario SHALL admitir como máximo un jugador principal, un segundo jugador y dos puertas. Al intentar superar un límite, el editor no SHALL colocar el elemento. Quitar uno de esos elementos, con el borrador o poniendo otro encima, SHALL dejar sitio para otro.

#### Scenario: Tercera puerta
- **WHEN** el nivel ya tiene dos puertas y el jugador intenta colocar otra
- **THEN** la celda no cambia

#### Scenario: Mover al jugador
- **WHEN** el nivel tiene un jugador principal, el jugador lo borra y pone otro en otra celda
- **THEN** el nuevo jugador se coloca sin aviso

### Requirement: Aviso de límite
Al intentar superar un límite, el editor SHALL mostrar durante 2 s el aviso en el idioma activo: `No se pueden añadir más Muertes`, `No se pueden añadir más Parcas` o `No se pueden añadir más Puertas`. Un aviso nuevo SHALL sustituir al que esté en pantalla y volver a contar los 2 s.

#### Scenario: Aviso de la tercera puerta
- **WHEN** el nivel ya tiene dos puertas y el jugador intenta colocar otra
- **THEN** aparece `No se pueden añadir más Puertas` durante 2 s

#### Scenario: Dos avisos seguidos
- **WHEN** aparece el aviso de puertas y, 1,5 s después, el jugador intenta poner un segundo jugador principal
- **THEN** se lee `No se pueden añadir más Muertes` durante 2 s desde ese momento

### Requirement: Botones del editor
El editor SHALL mostrar cuatro botones: jugar, guardar, nivel anterior y nivel siguiente. Los botones de borrar y salir y los rótulos `- Jugar -`, `- Guardar -` y `- Borrar -` SHALL existir desactivados, sin verse ni recibir clics, como en la versión Unity de PC. Al pulsarlo, cada botón SHALL encogerse un poco, teñirse de naranja y sonar con el sonido de menú. Al soltarlo SHALL recuperar su aspecto.

#### Scenario: Pulsar un botón
- **WHEN** el jugador mantiene pulsado el botón de guardar
- **THEN** el botón se ve más pequeño y naranja hasta que suelta el ratón

#### Scenario: Botones desactivados
- **WHEN** el jugador hace clic donde estarían los botones de borrar o de salir
- **THEN** no pasa nada, porque no están en pantalla

### Requirement: Espera entre acciones
Una pulsación SHALL ejecutar la acción del botón solo si ha pasado su espera desde la última acción de ese botón: 2 s jugar, 1,5 s guardar y salir, 0,5 s borrar y 0,125 s anterior y siguiente. Si no ha pasado, la pulsación SHALL sonar y cambiar el aspecto igualmente.

#### Scenario: Doble clic en guardar
- **WHEN** el jugador pulsa guardar dos veces en menos de 1,5 s
- **THEN** suenan las dos pulsaciones, pero el nivel se guarda una sola vez

### Requirement: Guardar y borrar
El botón de guardar SHALL escribir el nivel actual en su fichero de nivel de usuario y mostrar `¡Nivel guardado!` en el idioma activo durante 1 s. La acción de borrar (la del botón desactivado) SHALL vaciar el área editable sin tocar el fichero, que solo cambia al guardar.

#### Scenario: Borrar sin guardar
- **WHEN** se ejecuta la acción de borrar y después se sale del editor sin guardar
- **THEN** al volver, el nivel conserva el contenido guardado antes

#### Scenario: Guardar
- **WHEN** el jugador coloca un demonio y pulsa guardar
- **THEN** aparece `¡Nivel guardado!` durante 1 s y, al volver a abrir ese nivel, el demonio sigue allí

### Requirement: Cambiar de nivel de usuario
Los botones de nivel anterior y siguiente SHALL pasar al nivel de usuario contiguo, sin bajar de 1 ni pasar de 200, mostrarlo desde su fichero (vacío si no tiene fichero) y actualizar `Nivel: U` con su número. El editor SHALL recordar ese número para la próxima vez. El cambio no SHALL guardar el nivel que se estaba editando y SHALL mantener la brocha seleccionada.

#### Scenario: Pasar al nivel 2
- **WHEN** el jugador está en el nivel de usuario 1 y pulsa siguiente
- **THEN** se muestra el nivel de usuario 2 con `Nivel: U2`

#### Scenario: Primer nivel
- **WHEN** el jugador está en el nivel de usuario 1 y pulsa anterior
- **THEN** sigue en el nivel de usuario 1

### Requirement: Probar el nivel
El botón de jugar SHALL guardar el nivel, mostrar `¡A jugar!` en el idioma activo durante 0,75 s y entonces entrar a jugarlo con la transición del telón.

#### Scenario: Probar el nivel
- **WHEN** el jugador pulsa jugar
- **THEN** el nivel se guarda, aparece `¡A jugar!` y, 0,75 s después, se cierra el telón y empieza la partida en ese nivel de usuario

### Requirement: Salir del editor
`Q` y `Escape` SHALL volver al título con la opción del editor de niveles seleccionada. La acción del botón de salir (desactivado en PC) SHALL hacer lo mismo.

#### Scenario: Salir con Q
- **WHEN** el jugador pulsa `Q` en el editor
- **THEN** aparece el título con la opción del editor de niveles resaltada
