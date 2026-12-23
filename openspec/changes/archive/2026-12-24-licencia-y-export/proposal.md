# Proposal

## Why

Con `editor-de-niveles` el juego ya hace todo lo del original, pero solo se puede lanzar desde el editor de Godot. Falta la última pieza del original: sacar las versiones que se distribuyen, la completa y la Lite, para Windows y Linux.

Las diferencias entre las dos versiones ya están en el código:
- `GameManager.gameLicense` lee la etiqueta `cielito_lite`;
- `DisableInLiteVersion`, `FreeBannerBehaviour` y `MenuItemRoll` ocultan el editor y muestran el rótulo «Lite»;
- con `nivelMaxInFreeMode` solo hay 50 niveles y al terminar sale `Ending10Free`.

Pero no hay ningún preset de exportación, así que ninguna compilación lleva esa etiqueta, y las dos versiones compartirían la carpeta de datos. Además, los `.txt` de idiomas y los `.csv` de niveles no entran en una exportación por defecto (`.port/notas.md`), así que el juego exportado arrancaría sin textos ni niveles.

## What Changes

- **Presets de exportación (`export_presets.cfg`).** Cuatro presets, como los builds de `BuildWindows.cs`:
  - Windows x86 de 32 bits, completa y Lite;
  - Linux x86_64, completa y Lite.

  La Lite lleva la etiqueta `cielito_lite`, que hace de define `CIELITO_LITE`. Los cuatro incluyen `assets/Resources/I18n/*.txt` y los `.csv` de niveles.
- **Nombre y carpeta de datos de cada versión.** En Unity el `productName` de la variante decide el título de la ventana y la carpeta de datos. Así, la Lite («CielitoLindo Lite») no comparte progreso, preferencias ni niveles de usuario con la completa («CielitoLindo»). En Godot se hace con overrides por etiqueta de `application/config/name` y `application/config/custom_user_dir_name`.
- **Herramienta de exportación (`tools/exportar.gd`).** Es el port de `BuildWindows.cs` y se ejecuta con `--headless --script`:
  - **Builds de release:** versión `1.YY.MM.DD` del día, con una letra si ya hubo otro ese día. Se puede rehacer un build con la misma versión.
  - **Builds de pruebas:** son de depuración, así que activan `GameManager.debugMode` igual que el Development Build de Unity. Llevan fecha y hora en el nombre de la carpeta.
  - **Comprobaciones antes de exportar:**
    - `gamePlatform` es PC;
    - `FPSLimitter` no tiene ajustes de prueba;
    - el `AudioManager` tiene todos sus clips;
    - las plantillas de exportación de Godot 4.8 están instaladas.
  - **Carpeta de salida:** las versiones de release y de pruebas salen fuera del proyecto, en carpetas separadas.
  - **Al terminar:** el proyecto queda como estaba, salvo la versión nueva.
- **Icono y arranque.**
  - Icono: el del original (`ICONO_Android.png`) para la ventana y el ejecutable de Windows.
  - Pantalla de arranque: en vez del splash de Unity, el color de fondo del splash del original y sin logotipo.

## Capabilities

### New Capabilities
- `game-license`: cubre lo siguiente.
  - La versión gratuita o de pago se fija al exportar.
  - Los niveles disponibles y el contenido exclusivo de la versión de pago (requisitos del original).
  - Cada versión tiene su nombre de ventana y su carpeta de datos.
  - Las cuatro exportaciones, Windows x86 y Linux x86_64 en completa y Lite, con su versión y sus builds de pruebas.

### Modified Capabilities
- `progress-persistence`: la Lite importa el progreso y los niveles de usuario de la carpeta de la Lite de Unity (`CielitoLindo Lite`), no de la de la completa. El fallo salió en la tarea 4.2.

Lo demás que cambia la licencia dentro del juego ya está en las specs principales:
- los 50 niveles de la gratuita, en `game-state` y `level-selector`;
- el menú del título y el rótulo «Lite», en `menus-navigation`;
- los finales de cada versión, en `menus-navigation`, `level-gameplay` y `arcade-mode`.

## Impact

- Ficheros nuevos:
  - `export_presets.cfg`;
  - `tools/exportar.gd`;
  - `tests/test_exportar.gd`.
- Ficheros que cambian:
  - `project.godot`: overrides de la Lite, icono, pantalla de arranque y `application/config/version`;
  - `.port/notas.md`.
- **Requisito previo:** las plantillas de exportación de Godot 4.8 no están instaladas en este equipo y son una descarga externa. El usuario las instala desde el editor (Editor > Gestionar plantillas de exportación) antes de las tareas que exportan.
- **Linux:** el build se genera en Windows, pero no se puede ejecutar aquí, porque no hay WSL. El usuario lo prueba en un equipo Linux.
- **Sin build Lite de Unity para comparar:** en `@Builds/BuildsPC` no hay ninguno, y el proyecto Unity es de solo lectura, así que no se puede generar. La Lite se compara con las specs del original y con el comportamiento que ya cubren las pruebas.
