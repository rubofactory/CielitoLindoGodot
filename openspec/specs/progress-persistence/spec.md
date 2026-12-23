# progress-persistence Specification

## Purpose

Describe qué progreso y qué preferencias del jugador se conservan entre sesiones, en qué formato y cómo se recupera el progreso de la versión Unity, para que el jugador no pierda nada al pasar al port.

## Requirements

### Requirement: Fichero de progreso
El juego SHALL guardar el progreso del modo historia en el fichero `levelsStatusPC.json` de su carpeta de datos de usuario: un estado por nivel para 300 niveles (posición = nivel − 1) y el último nivel cargado. Los niveles de usuario no SHALL modificar este progreso.

#### Scenario: Cerrar tras resolver un nivel
- **WHEN** el jugador resuelve el nivel 4, se guarda el progreso con el nivel 5 como último cargado y cierra el juego
- **THEN** al volver a abrirlo, el nivel 4 aparece resuelto y el último nivel cargado es el 5

### Requirement: Formato compatible con la versión Unity
El fichero SHALL ser JSON con las claves `levelStatusArray`, `lastLevelLoaded` y `version` (valor 1). Cada estado SHALL tener `resolutionTime` (segundos; −1 sin cronometrar), `levelRanking` (0 Gold, 1 Silver, 2 Copper, 3 NotRanked) y `levelState` (0 Resolved, 1 Pending, 2 NotPlayed). Enteros y enums SHALL escribirse como enteros. Los niveles sin datos SHALL guardarse como `{-1, 3, 2}`. Un fichero de la versión Unity SHALL leerse sin cambios, y uno del port SHALL poder leerlo la versión Unity.

#### Scenario: Progreso vacío guardado
- **WHEN** se guarda un progreso sin ningún nivel jugado
- **THEN** el fichero contiene 300 estados con `resolutionTime` −1, `levelRanking` 3 y `levelState` 2, `lastLevelLoaded` 1 y `version` 1

#### Scenario: Fichero de la versión Unity
- **WHEN** el port lee un `levelsStatusPC.json` escrito por la versión Unity con los niveles 1 a 10 resueltos
- **THEN** los niveles 1 a 10 cuentan como resueltos y el último nivel cargado es el del fichero

### Requirement: Nivel resuelto
Un nivel SHALL contar como resuelto solo si su estado guardado es `Resolved`; cualquier otro estado, o la falta de datos, SHALL contar como no resuelto.

#### Scenario: Nivel pendiente
- **WHEN** el estado guardado del nivel 3 es `Pending`
- **THEN** el nivel 3 no cuenta como resuelto

### Requirement: Guardado seguro
El guardado SHALL escribir primero un fichero temporal y después sustituir el definitivo, para que un cierre a mitad de guardado no deje un progreso a medias. Si el guardado falla, el juego SHALL avisar en el registro y continuar sin interrumpir lo que estaba haciendo.

#### Scenario: Disco protegido
- **WHEN** la carpeta de datos no se puede escribir y se guarda el progreso
- **THEN** aparece un aviso en el registro y la partida sigue con normalidad

### Requirement: Lectura tolerante
Al cargar, si no existe el fichero o no se puede leer, el juego SHALL empezar sin niveles resueltos y con el nivel 1 como último cargado, sin errores. Si el fichero tiene menos de 300 estados, los que faltan SHALL contar como no jugados. Si el último nivel cargado es menor que 1, SHALL contar como 1.

#### Scenario: Sin fichero de progreso
- **WHEN** no existe el fichero de progreso ni progreso de la versión Unity que importar
- **THEN** el juego arranca sin niveles resueltos y con el nivel 1 como último cargado

#### Scenario: Fichero de progreso dañado
- **WHEN** el fichero de progreso contiene texto que no es JSON válido
- **THEN** el juego arranca sin niveles resueltos y con el nivel 1 como último cargado, sin errores

#### Scenario: Fichero corto
- **WHEN** el fichero solo tiene 120 estados
- **THEN** los niveles 121 a 300 cuentan como no jugados

### Requirement: Importar el progreso de la versión Unity
Al cargar el progreso por primera vez, si el port no tiene fichero de progreso y existe el `levelsStatusPC.json` de la misma versión del juego en Unity, el juego SHALL copiarlo como su propio progreso sin modificar el de Unity. La carpeta SHALL ser la del producto de la versión (`CielitoLindo` o `CielitoLindo Lite`): `%USERPROFILE%\AppData\LocalLow\RuboFactory\<producto>\` en Windows y `~/.config/unity3d/RuboFactory/<producto>/` en Linux.

#### Scenario: Jugador de la versión Unity
- **WHEN** el jugador tenía resueltos 30 niveles en la versión Unity y abre el port por primera vez
- **THEN** el port muestra esos 30 niveles resueltos y el mismo último nivel cargado

#### Scenario: El port ya tiene progreso
- **WHEN** el port ya tiene su propio fichero de progreso
- **THEN** no se importa nada aunque exista el de la versión Unity

#### Scenario: Versión Lite
- **WHEN** el jugador abre por primera vez la Lite del port y tiene progreso en la Lite y en la completa de Unity
- **THEN** se importa el progreso de la carpeta `CielitoLindo Lite` de Unity, no el de la completa

### Requirement: Consultas de progreso
El juego SHALL poder consultar el primer nivel no resuelto entre el 1 y el nivel máximo del juego (−1 si están todos resueltos), el número de niveles resueltos en ese rango y el último nivel cargado. Las consultas SHALL usar el progreso guardado en ese momento.

#### Scenario: Primer nivel pendiente
- **WHEN** los niveles 1, 2 y 4 están resueltos
- **THEN** el primer nivel no resuelto es el 3 y hay 3 niveles resueltos

#### Scenario: Todo resuelto
- **WHEN** todos los niveles hasta el nivel máximo están resueltos
- **THEN** el primer nivel no resuelto es −1

### Requirement: Borrar el progreso
El juego SHALL poder borrar el progreso: todos los niveles quedan sin datos y el último nivel cargado pasa a ser el 1. Los niveles de usuario no SHALL borrarse.

#### Scenario: Borrado
- **WHEN** se borra el progreso con 12 niveles resueltos
- **THEN** ningún nivel cuenta como resuelto, el último nivel cargado es el 1 y los niveles de usuario siguen existiendo

### Requirement: Preferencias
El idioma elegido, el último nivel de usuario abierto en el editor y la escala de resolución elegida SHALL conservarse entre sesiones como preferencias del jugador, en un fichero de la carpeta de datos de usuario. Las preferencias de la versión Unity no se importan.

#### Scenario: Idioma recordado
- **WHEN** el jugador elige italiano y reinicia el juego
- **THEN** el juego arranca en italiano
