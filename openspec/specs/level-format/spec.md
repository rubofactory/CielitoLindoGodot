# level-format Specification

## Purpose

Define el formato CSV de los niveles del juego y de los niveles de usuario, cómo se leen a los datos de un nivel y cómo se escriben los de usuario, con las mismas reglas que la versión Unity para que los ficheros sirvan en las dos versiones.

## Requirements

### Requirement: Ficheros de niveles del original
El juego SHALL leer sus niveles de `NivelesPC.csv`, copiado sin cambios del original, y SHALL leerlo del disco una sola vez por sesión. `Niveles.csv`, `NivelesPC_PrePecor.csv` y `LostLevels.csv` SHALL conservarse sin cambios y sin uso.

#### Scenario: Fichero del original
- **WHEN** se compara `NivelesPC.csv` del port con el del proyecto Unity
- **THEN** su contenido es idéntico byte a byte

#### Scenario: Segunda carga en la sesión
- **WHEN** se carga el nivel 3 después de haber cargado el nivel 1
- **THEN** el nivel 3 se lee de las líneas ya leídas, sin volver a abrir el fichero

### Requirement: Filas de un nivel
Un fichero de niveles SHALL leerse línea a línea, partiendo por `\n` y por comas. Si la primera columna de una línea es un número entero, ese número SHALL pasar a ser el número de nivel en curso; si no, la línea SHALL contar como del último número leído. Las líneas del nivel buscado SHALL formar sus filas en orden, la primera arriba (fila 0).

#### Scenario: Leer un nivel
- **WHEN** se carga el nivel 7 y el fichero tiene 10 líneas que empiezan por `7`
- **THEN** esas líneas son las filas 0 a 9 del nivel, en el orden del fichero

#### Scenario: Línea separadora tras un nivel
- **WHEN** detrás de las 10 líneas del nivel 1 hay una línea `,,,,,,,,,,,,,,,,,,,,,` antes de las del nivel 2
- **THEN** esa línea es la fila 10 del nivel 1, sin elementos, y no cuenta para el nivel 2

#### Scenario: Cabecera del fichero
- **WHEN** la primera línea del fichero es `LEVEL,,,,,,,,,,,,,,,ORDEN ORIGINAL,ORIGEN,...`
- **THEN** no pertenece a ningún nivel que se pueda cargar

### Requirement: Columnas de un nivel
De cada fila SHALL leerse como celdas las columnas 2.ª a 15.ª (índices 1 a 14). Cada celda leída SHALL registrarse como celda de fondo aunque esté vacía, y las columnas a partir de la 16.ª SHALL ignorarse. Cada celda SHALL identificarse por su fila (0 arriba) y su índice de columna (1 a 14).

#### Scenario: Notas de diseño en columnas extra
- **WHEN** una fila del nivel 1 contiene `1,LEGACY,,PLAYER,PL` a partir de la columna 16
- **THEN** el nivel se lee igual que si esas columnas no existieran y el `PL` de las notas no coloca ningún jugador

#### Scenario: Celdas de fondo
- **WHEN** se carga el nivel 1 de `NivelesPC.csv`, con 10 filas de 22 columnas y una línea separadora detrás
- **THEN** el nivel tiene 154 celdas de fondo: 14 por cada una de sus 11 filas

### Requirement: Códigos de celda
Cada celda SHALL interpretarse por su código, sin los espacios ni el retorno de carro finales y distinguiendo mayúsculas: `P` plataforma, `L` escalera, `T` terreno, `R` roca, `DR` puerta, `D` demonio, `S` santo, `G` gárgola, `PL` jugador principal, `CP` segundo jugador. Una celda vacía o con un código desconocido SHALL quedar solo como fondo.

#### Scenario: Espacios finales
- **WHEN** una celda contiene `D  `
- **THEN** la celda es un demonio

#### Scenario: Código desconocido
- **WHEN** una celda contiene `X` o `d`
- **THEN** la celda es solo fondo

#### Scenario: Varios jugadores en el nivel
- **WHEN** un nivel tiene dos celdas `PL`
- **THEN** cuenta como posición del jugador la última de ellas en el orden de lectura

#### Scenario: Nivel sin segundo jugador
- **WHEN** un nivel no tiene ninguna celda `CP`
- **THEN** el nivel no tiene posición de segundo jugador

### Requirement: Códigos de decoración
Los códigos `CD` (vela), `M1` (marca), `SPWL` y `SPWR` (telaraña izquierda y derecha) y `POBB`, `POBS`, `POBL` y `POBR` (montón de huesos grande, pequeño, izquierdo y derecho) SHALL registrarse como decoración de su celda. Las decoraciones SHALL ser solo visuales: no SHALL contar como enemigos ni como elementos sólidos.

#### Scenario: Vela en el nivel 1
- **WHEN** se carga el nivel 1 de `NivelesPC.csv`
- **THEN** tiene dos velas en la fila 4, columnas 5 y 9, que no cuentan como enemigos ni como plataformas

### Requirement: Enemigos por eliminar
Al cargar un nivel, el número de enemigos por eliminar SHALL aumentar en uno por cada celda `D`, `S` o `G` del nivel, sumándose al valor que tuviera: cargar no SHALL ponerlo a cero.

#### Scenario: Nivel con demonios, santos y gárgolas
- **WHEN** se carga, con el contador a cero, un nivel con dos celdas `D`, una `S` y una `G`
- **THEN** hay 4 enemigos por eliminar

### Requirement: Nivel que no está en el fichero
Si el número buscado no aparece en el fichero, el nivel cargado SHALL quedar vacío: sin celdas, sin jugador y con número 0, sin error.

#### Scenario: Nivel inexistente
- **WHEN** se carga el nivel 500 de `NivelesPC.csv`
- **THEN** el nivel no tiene celdas ni jugador y su número es 0

### Requirement: Ficheros de niveles de usuario
Cada nivel de usuario `n` (1 a 200) SHALL guardarse como `U{n}.csv` en la carpeta de datos del port. Si al leer `U{n}.csv` el port no lo tiene y la carpeta de datos de la versión Unity sí, el juego SHALL copiarlo a la carpeta del port sin modificar el original. Si no existe en ninguna, el nivel SHALL cargarse vacío y SHALL registrarse un error.

#### Scenario: Nivel creado en la versión Unity
- **WHEN** el jugador creó `U4.csv` con la versión Unity y abre el nivel de usuario 4 en el port por primera vez
- **THEN** el port copia `U4.csv` a su carpeta de datos y carga ese nivel, y el fichero de la versión Unity no cambia

#### Scenario: Nivel de usuario que no existe
- **WHEN** se carga para jugar el nivel de usuario 9 y no existe `U9.csv` en ninguna carpeta
- **THEN** el nivel queda vacío y se registra un error

#### Scenario: Fichero de usuario vacío
- **WHEN** la versión Unity tiene un `U8.csv` de 0 bytes y el port no tiene `U8.csv`
- **THEN** el port lo copia, vacío, y el nivel de usuario 8 se carga vacío sin registrar ningún error

#### Scenario: Copia del port ya existente
- **WHEN** el port ya tiene `U4.csv` y la versión Unity tiene otro `U4.csv` distinto
- **THEN** el port usa el suyo y no lo sobrescribe

### Requirement: Escritura de un nivel de usuario
Al guardar el nivel de usuario `n`, el juego SHALL escribir `U{n}.csv` con 10 líneas de 14 columnas, cada una terminada en `\n`: la primera columna `n`, la fila superior, la inferior y las columnas 2.ª y 14.ª con `P`, y en las 11 × 8 celdas interiores el código de su elemento o nada si están vacías. Las decoraciones no SHALL formar parte de los niveles de usuario. Si el fichero existe, SHALL sobrescribirse.

#### Scenario: Guardar un nivel de usuario
- **WHEN** se guarda el nivel de usuario 3 con un demonio en la esquina superior izquierda del área editable y lo demás vacío
- **THEN** `U3.csv` tiene 10 líneas que empiezan por `3,P`, la primera y la última son `3,P,P,P,P,P,P,P,P,P,P,P,P,P`, y la segunda es `3,P,D,,,,,,,,,,,P`

#### Scenario: Leído para jugar
- **WHEN** se carga para jugar un `U{n}.csv` escrito por el juego
- **THEN** sus elementos ocupan las mismas celdas que en el editor, dentro del borde de `P`

### Requirement: Lectura de un nivel de usuario para el editor
Al abrir `U{n}.csv` en el editor, el juego SHALL ignorar la primera y la última línea del fichero y, de cada línea, la primera, la segunda y la última columna. Cada celda restante SHALL convertirse en su elemento editable (`P`, `L`, `T`, `R`, `D`, `G`, `S`, `PL`, `CP`, `DR`) o en celda vacía si el código no es uno de ellos. La línea `i` del fichero SHALL ir a la fila `i − 1` del área editable y la columna `j` a la columna `j − 2`.

#### Scenario: Ida y vuelta
- **WHEN** se guarda un nivel de usuario y se vuelve a abrir en el editor
- **THEN** cada celda del área editable tiene el mismo elemento que antes de guardar

#### Scenario: Decoración en un fichero de usuario
- **WHEN** un `U{n}.csv` editado a mano tiene `CD` en una celda interior
- **THEN** esa celda se abre vacía en el editor

#### Scenario: Fichero sin salto de línea final
- **WHEN** un `U{n}.csv` tiene sus 10 líneas pero la última no termina en `\n`
- **THEN** el editor abre las 8 filas interiores igual que si terminara en `\n`

### Requirement: Último nivel cargado
Al cargar un nivel del juego fuera del modo arcade, el juego SHALL guardar el progreso con ese nivel como último cargado, con el estado de los niveles que tenga en ese momento. Cargar un nivel de usuario o jugar en modo arcade no SHALL modificar el progreso guardado.

#### Scenario: Cargar el nivel 9
- **WHEN** se carga el nivel 9 del juego en modo historia
- **THEN** el progreso guardado tiene el nivel 9 como último cargado y conserva los niveles resueltos

#### Scenario: Modo arcade
- **WHEN** se carga el nivel 9 en modo arcade
- **THEN** el progreso guardado no cambia

#### Scenario: Nivel de usuario
- **WHEN** se carga el nivel de usuario 3
- **THEN** el progreso guardado no cambia
