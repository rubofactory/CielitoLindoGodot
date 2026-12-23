# Tasks

## 1. Plantillas y prueba de overrides

- [x] 1.1 Pedir al usuario que instale las plantillas de exportación de Godot 4.8 (Editor > Gestionar plantillas de exportación) y verificar que existen `windows_release_x86_32.exe`, `windows_debug_x86_32.exe`, `linux_release.x86_64` y `linux_debug.x86_64`
- [x] 1.2 Probar los overrides por etiqueta de D2 con un preset Windows provisional con `cielito_lite`: exportar a la carpeta temporal, arrancar el ejecutable con `--headless --quit-after` y un script que escriba `OS.get_user_data_dir()`, `ProjectSettings.get_setting("application/config/name")` y `GameManager.gameLicense`. Verificar que salen «CielitoLindo Lite», su carpeta y `Free`, y borrar después la carpeta de datos Lite que haya creado la prueba. Si no salen, usar la alternativa de D2 y anotarlo en `design.md`

## 2. Proyecto y presets

- [x] 2.1 En `project.godot`, añadir:
  - los overrides `config/name.cielito_lite` y `config/custom_user_dir_name.cielito_lite`;
  - el icono `ICONO_Android.png`;
  - `boot_splash/bg_color` y `boot_splash/show_image=false`;
  - `application/config/version`, sin valor hasta el primer release.
- [x] 2.2 Crear `export_presets.cfg` con los cuatro presets de D3 (plataforma, arquitectura, etiquetas, filtros, `embed_pck`, nombres de empresa y producto)
- [x] 2.3 Crear `tests/test_exportar.gd` con estas comprobaciones de los presets:
  - hay cuatro;
  - cada uno tiene su plataforma y su arquitectura;
  - solo los Lite llevan `cielito_lite`;
  - los filtros incluyen los `.txt` y los `.csv` que hay en `assets/Resources` y excluyen `tests`, `tools`, `.port` y `openspec`.

  Y estas de `project.godot`:
  - los dos overrides con sus valores;
  - el icono y la pantalla de arranque.

## 3. Herramienta de exportación

- [x] 3.1 Crear `tools/exportar.gd` con las órdenes de D4, `CalculaVersion` (D5), la escritura y la restauración de `application/config/version` y de las versiones de Windows en los presets, las comprobaciones de D6, las rutas de salida y la salida con código 1 si hay error
- [x] 3.2 Ampliar `tests/test_exportar.gd`:
  - **`CalculaVersion`:** primer release del día, segundo (`b`), siguiente letra, después de `z`, rehacer con la misma versión, y versión anterior de otro día.
  - **Comprobaciones de D6:** con un `FPSLimitter`, un `AudioManager` y una carpeta de plantillas de prueba, cada fallo se detecta, y en un build de pruebas solo avisa.
  - **Versión:** escribir y restaurar la versión no cambia nada más de `project.godot` ni de `export_presets.cfg`.

  Comprobar las pruebas con mutaciones.

## 4. Exportaciones

- [x] 4.1 Ejecutar `exportar.gd release-todo` y verificar:
  - salen los cuatro ficheros en sus carpetas, con la versión del día;
  - `project.godot` solo cambia en la versión y `export_presets.cfg` queda igual;
  - el `.exe` tiene el icono, la versión de fichero y la de producto;
  - los de Linux son ELF x86_64.
- [x] 4.2 Arrancar los dos ejecutables de Windows con `--headless --quit-after` y un script de comprobación. Verificar el nombre, la carpeta de datos, la licencia, que los textos de los idiomas se cargan y que hay 200 niveles en la completa y 50 en la Lite. Antes, copiar la carpeta de datos del usuario y la de la Lite, si existe; al terminar, restaurarlas y compararlas con la copia
- [x] 4.4 Corregir la carpeta de importación de Unity: `PersistenceManager.CarpetaDeUnity()` usa la carpeta del producto de la versión, `CielitoLindo` o `CielitoLindo Lite` (delta `progress-persistence`), con su prueba en `test_persistencia.gd`. Volver a exportar los cuatro builds con la misma versión y repetir la 4.2 con la Lite
- [x] 4.5 Corregir la marca BOM en el juego exportado. Los scripts van en binario (`script_export_mode=2`) y el literal `"\uFEFF"` llega vacío, así que `begins_with` quitaba la primera letra de los `.txt` de idiomas: faltaba la clave de «Nivel:», `cargaYDibujaNivel` se cortaba y la Muerte no recibía el control (lo vio el usuario en la 5.1). `I18n.LoadLanguage`, `LevelManager._quitaBOM` y `LevelEditorManager.LeeLineas` miran `unicode_at(0) == 0xFEFF`, y `test_exportar.gd` comprueba que no quedan literales `\uFEFF` en `scripts/`. Volver a exportar con la misma versión y comprobar en los dos packs la clave y la carga del nivel 50
- [x] 4.3 Ejecutar `exportar.gd pruebas windows full` y verificar que el build de pruebas es de depuración (`OS.is_debug_build()` y `GameManager.debugMode`)

## 5. Verificación con el usuario

- [x] 5.1 Recorrido del build de release de Windows con el usuario, frente a la versión Unity. Antes se copian las carpetas de datos de las dos versiones, y al terminar se restauran y se comparan con la copia.
  - **Completa:** pantalla de arranque, icono, título de la ventana, título del juego con el editor, una partida y salir.
  - **Lite:** sin el editor y con el rótulo «Lite», solo 50 niveles en elegir nivel, progreso separado de la completa y `Ending10Free`, con el progreso preparado.

  Verificar que el usuario lo da por bueno. El build de Linux lo prueba el usuario en un equipo Linux si tiene uno; si no, queda anotado como no probado.
- [x] 5.2 Actualizar `.port/notas.md` con:
  - los presets;
  - los overrides por etiqueta;
  - las órdenes de `exportar.gd`;
  - la versión;
  - las plantillas necesarias.

  Ejecutar todas las pruebas de `tests/` y verificar que pasan
