# Tasks

Notas: `<U>` = `D:\Dev\Unity\Unity Projects\CielitoLindo27PC` (solo lectura), `<G>` = este proyecto, `<GD>` = `D:\Dev\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe`. Las pruebas se ejecutan con `<GD> --headless --path <G> --script res://tests/test_formato_niveles.gd` y deben salir con código 0.

## 1. Datos de nivel (D1)

- [x] 1.1 Crear `scripts/DTOs/LevelElementDTO.gd` (`row`, `col`, `_init(rowArg, colArg)`) y `scripts/DTOs/LevelDTO.gd` (`number` y las 15 listas de celdas como `Array[LevelElementDTO]`, `player`, `coPlayer`), con los nombres y el orden de campos de `<U>/Assets/Scripts/DTOs/`; verificar que `<GD> --headless --path <G> --quit-after 30` no da errores de script

## 2. Lectura de niveles (spec `level-format`, D2, D3)

- [x] 2.1 Crear `tests/test_formato_niveles.gd` con los casos de `NivelesPC.csv` de D7 (niveles 1, 2 y 200, nivel 500 inexistente, caché de líneas) y los valores esperados sacados a mano del CSV; verificar que se ejecuta y falla porque falta `cargaNivelDesdeCsv`
- [x] 2.2 Añadir a `scripts/LevelManager.gd` `levelDTO`, `demonsAlive`, `lineasNivelesPC`, los auxiliares `_tryParseInt` y de quitar BOM, y `cargaNivelDesdeCsv(nivelACargar, isUserLevel)` para el fichero del juego, con el mismo recorrido que el C# (líneas 674-847) y el comentario de D2 en el punto de las llamadas que faltan; verificar que pasan los casos de 2.1
- [x] 2.3 Añadir `tests/datos/niveles_limite.csv` (espacios finales, `d` y `X`, `PL` en la columna 18, dos `PL`, fin `\r\n`, BOM, línea con espacios antes del número) y sus casos en el test, con lo que leería el C#; verificar que pasan
- [x] 2.4 Comprobar con un recuento independiente (script de PowerShell sobre `NivelesPC.csv`) que, para los 200 niveles, el número de celdas de cada código y de enemigos coincide con lo que da `cargaNivelDesdeCsv`; añadir ese recuento al test como tabla esperada y verificar que pasa

## 3. Carpeta e importación de niveles de usuario (D5)

- [x] 3.1 Añadir `carpetaDatos` a `PersistenceManager.ConfigurarCarpetas` y `RutaNivelDeUsuario(n)` con la importación desde `carpetaUnity`; añadir al test los casos de importación, fichero vacío (se copia), fichero inexistente en las dos carpetas y no sobrescritura, comprobando que el fichero de la carpeta Unity de prueba no cambia (bytes y fecha); verificar que pasan y que `tests/test_persistencia.gd` sigue saliendo con 0
- [x] 3.2 Hacer que `cargaNivelDesdeCsv(n, true)` lea de `RutaNivelDeUsuario(n)` y registre el error del original si no existe; añadir al test la carga para jugar de un `U{n}.csv` y la de uno inexistente; verificar que pasan

## 4. Escritura y lectura para el editor (D1, D4, D6)

- [x] 4.1 Crear `scripts/EditorElement.gd` (`EditorElementType`, `type`, `brush`, `prefabInstance`) y `scripts/LevelEditorManager.gd` con `Brush`, `levelElements`, `generateLevelCSVString`, `MakeTextFile` y `SaveCurrentUserLevel`; añadir al test el texto exacto de `U3.csv` de la spec y uno con todas las brochas; verificar que pasan
- [x] 4.2 Añadir `LeeCeldasDesdeCsv` y el auxiliar equivalente a `File.ReadAllLines`; añadir al test la ida y vuelta, la decoración `CD` que se abre vacía y el fichero sin `\n` final; verificar que pasan
- [x] 4.3 Añadir al test una comparación con los niveles reales de la versión Unity: para cada `U{n}.csv` no vacío de `PersistenceManager.CarpetaDeUnity()` (en este equipo, `U1` a `U7`), leerlo con `LeeCeldasDesdeCsv`, llenar `levelElements`, poner `GameManager.currentUserLevel = n` y comparar `generateLevelCSVString()` con los bytes del fichero. Los ficheros se leen sin copiarlos ni modificarlos y no se añaden al repositorio; si la carpeta no existe, el caso se salta con un aviso. Verificar igualdad byte a byte en los siete y que la fecha de modificación de los ficheros no cambia

## 5. Cierre

- [x] 5.1 Ejecutar todos los `tests/*.gd` en headless y `<GD> --headless --path <G> --quit-after 120`; verificar código de salida 0 en todos y sin errores en la salida
- [x] 5.2 Marcar en `.port/inventario/port-checklist.md` `LevelDTO` y `LevelElementDTO` como portados y anotar `LevelManager`, `LevelEditorManager` y `EditorTileMap` como parciales; hacer commit

## Workflow follow-up

- Revisar con el usuario y archivar el cambio (`openspec archive formato-niveles`) cuando las tareas estén hechas.
- Siguiente cambio previsto: el que porte `Logo` y la cadena de escenas hasta `Main`, o directamente la jugabilidad de `Main`; decidirlo al archivar.
