## MODIFIED Requirements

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
