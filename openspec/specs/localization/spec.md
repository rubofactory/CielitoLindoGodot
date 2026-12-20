# localization Specification

## Purpose

Describe cómo el juego elige su idioma y de dónde salen los textos que ve el jugador, con los mismos ficheros y reglas que la versión Unity, para que cada texto nuevo llegue a todos los idiomas.

## Requirements

### Requirement: Idiomas disponibles
El juego SHALL estar disponible en castellano, inglés, francés, italiano y portugués, cada uno con su fichero de textos (`es.txt`, `en.txt`, `fr.txt`, `it.txt`, `pt.txt`) copiado sin cambios del original. Los cinco ficheros MUST contener las mismas claves y ninguno MUST repetir una clave.

#### Scenario: Texto nuevo
- **WHEN** se añade una clave a `es.txt`
- **THEN** la misma clave debe añadirse a `en.txt`, `fr.txt`, `it.txt` y `pt.txt`

#### Scenario: Ficheros del original
- **WHEN** se comparan los ficheros de textos del port con los del proyecto Unity
- **THEN** su contenido es idéntico

### Requirement: Elección del idioma
El juego SHALL usar el idioma guardado como preferencia del jugador. Si no hay ninguno, SHALL usar el idioma del sistema operativo en código de dos letras. Si no hay fichero para ese idioma, SHALL usar el inglés.

#### Scenario: Sistema en alemán
- **WHEN** no hay idioma guardado y el sistema está en alemán
- **THEN** el juego se muestra en inglés

#### Scenario: Sistema en castellano
- **WHEN** no hay idioma guardado y el sistema está en castellano
- **THEN** el juego se muestra en castellano

#### Scenario: Preferencia guardada
- **WHEN** el idioma guardado es `it` y el sistema está en castellano
- **THEN** el juego se muestra en italiano

### Requirement: Recarga del idioma
Los textos SHALL cargarse antes de que se muestre el primero, y SHALL poder recargarse durante el juego cuando cambia la preferencia de idioma, sustituyendo todos los textos anteriores.

#### Scenario: Cambio de idioma
- **WHEN** el jugador elige francés y se recargan los textos
- **THEN** los textos que se consulten desde ese momento están en francés

### Requirement: Formato de los ficheros de textos
Cada línea que contiene `=` y no empieza por `#` SHALL definir un texto: la clave es lo anterior al primer `=` y el valor, todo lo posterior, sin recortar espacios. Las demás líneas SHALL ignorarse. La secuencia `\n` dentro de un valor SHALL convertirse en un salto de línea. Los finales de línea Windows y Unix SHALL aceptarse por igual. Las claves SHALL seguir el patrón `Escena.Objeto.Componente.propósito`.

#### Scenario: Texto de varias líneas
- **WHEN** un valor contiene `Pulsa Enter\npara continuar`
- **THEN** el texto se muestra en dos líneas

#### Scenario: Valor con signo igual
- **WHEN** una línea es `Main.Ayuda.Text.formula=a=b`
- **THEN** la clave `Main.Ayuda.Text.formula` tiene el valor `a=b`

#### Scenario: Comentario
- **WHEN** una línea empieza por `#`
- **THEN** no define ningún texto aunque contenga `=`

### Requirement: Textos visibles traducidos
Todo texto que vea el jugador en menús, partida, editor, historia y créditos SHALL obtenerse de los ficheros de textos del idioma activo.

#### Scenario: Contador de enemigos
- **WHEN** el idioma activo es el inglés
- **THEN** la etiqueta del contador de enemigos de la partida está en inglés
