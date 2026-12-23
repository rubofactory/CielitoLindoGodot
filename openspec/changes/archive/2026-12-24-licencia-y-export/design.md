# Design

## Context

- **Licencia en el código.** `GameManager.gameLicense` vale `Free` si `OS.has_feature("cielito_lite")`, y `Pay` si no. Ya la usan `DisableInLiteVersion`, `FreeBannerBehaviour`, `MenuItemRoll`, `LevelManager` (`Ending10Free` y fin del arcade) y `calculateNivelMax`, y las pruebas la fijan a mano.
- **Modo de depuración.** `debugMode` sale de `OS.is_debug_build()`.
- **Lo que no hay todavía:**
  - ningún `export_presets.cfg`;
  - ninguna plantilla de exportación de 4.8 en `%APPDATA%/Godot/export_templates`.
- **`project.godot`:**
  - `config/name="CielitoLindo"`;
  - `custom_user_dir_name="RuboFactory/CielitoLindo"`;
  - icono `res://icon.svg`, que es el de Godot;
  - ni versión ni pantalla de arranque configuradas.
- **`BuildWindows.cs`** (en el original, `Assets/Scripts/Editor/`):
  - construye Full y Lite para Windows x86 (`StandaloneWindows`) y Linux x86_64;
  - la Lite se diferencia por el define `CIELITO_LITE`, que solo existe durante el build, y por el `productName` «CielitoLindo Lite»;
  - la versión es `1.YY.MM.DD[letra]` y se guarda en `PlayerSettings.bundleVersion`;
  - los builds de pruebas son Development Build;
  - antes de un release comprueba `gamePlatform == PC`, que `FPSLimitter` no tenga `tweakEnabled` ni `timeScale` de prueba y que el `AudioManager` de `Logo` no tenga clips vacíos;
  - al terminar restaura `companyName`, `productName` y la plataforma activa.
- **Ajustes del jugador en Unity:**
  - icono `ICONO_Android.png` (128 × 128), el mismo para Full y Lite;
  - splash de Unity con fondo (0,137; 0,122; 0,125);
  - `runInBackground` 1 y `resizableWindow` 0. La ventana ya la cubre `display`.

## Goals / Non-Goals

**Goals:**
- Exportar, con una sola orden, las cuatro variantes con el mismo comportamiento que los builds del original.
- Que la Lite tenga su propio nombre de ventana y su propia carpeta de datos.
- Que las comprobaciones de `BuildWindows` impidan un release con ajustes de prueba.

**Non-Goals:**
- Exportar para macOS, Android o web.
- Firmar los ejecutables.
- Subir los builds a ninguna tienda.
- Reproducir el splash con el logotipo de Unity.
- Generar un build del original: el proyecto Unity es de solo lectura.

## Decisions

### D1. La licencia es una etiqueta de los presets
Las dos variantes Lite llevan `custom_features="cielito_lite"` y las completas no. Es lo más parecido a un define que solo existe durante el build: el código no cambia entre variantes, y `project.godot` no tiene ningún ajuste que decida la licencia.

La alternativa era un ajuste de proyecto que la herramienta cambia y restaura. La descarto porque un fallo a mitad dejaría el proyecto en Lite.

### D2. Nombre y carpeta de datos con overrides por etiqueta
En `project.godot`:
- `config/name.cielito_lite="CielitoLindo Lite"`;
- `config/custom_user_dir_name.cielito_lite="RuboFactory/CielitoLindo Lite"`.

Godot resuelve esos overrides en el juego exportado porque las etiquetas personalizadas del preset se guardan en el `project.binary`. La tarea 1.2 lo ha comprobado con una exportación Lite de prueba, cargando su pack con `--main-pack` desde el ejecutable de Godot, porque el juego exportado no atiende `--script`. La ventana se titula «CielitoLindo Lite», `OS.get_user_data_dir()` es `RuboFactory/CielitoLindo Lite` y la licencia es `Free`. Para leer los overrides hay que usar `ProjectSettings.get_setting_with_override`: `get_setting` devuelve el valor base aunque la etiqueta esté activa. Las sondas de 4.2 usan el mismo método.

Si no funcionara, la alternativa es que `exportar.gd` cambie esos dos ajustes antes de exportar la Lite y los restaure después, como hace `EstadoPlayerSettings` en el original.

### D3. Presets
| Preset | Plataforma | Arquitectura | Etiquetas | Ejecutable |
|---|---|---|---|---|
| `Windows Full` | Windows Desktop | `x86_32` | — | `CielitoLindo.exe` |
| `Windows Lite` | Windows Desktop | `x86_32` | `cielito_lite` | `CielitoLindoLite.exe` |
| `Linux Full` | Linux | `x86_64` | — | `CielitoLindo.x86_64` |
| `Linux Lite` | Linux | `x86_64` | `cielito_lite` | `CielitoLindoLite.x86_64` |

Ajustes comunes a los cuatro presets:
- **Filtro de inclusión:** `assets/Resources/I18n/*.txt, assets/Resources/*.csv`. Los `.txt` no son recursos importados, y los `.csv` usan el importador `keep`.
- **Filtro de exclusión:** `tests/*, tools/*, .port/*, openspec/*`.
- **Ejecutable:** el `.pck` va incrustado (`embed_pck=true`), así que cada build es un único fichero, más fácil de copiar que la pareja ejecutable + `_Data` de Unity.
- **Rutas:** el `export_path` de cada preset queda vacío, porque la ruta la pasa `exportar.gd`.

En Windows:
- el icono queda vacío, así que usa el del proyecto;
- `company_name="RuboFactory"`;
- `product_name` es el de la variante;
- `file_version` y `product_version` los pone `exportar.gd` (D5).

### D4. `tools/exportar.gd`, port de `BuildWindows.cs`
Se lanza así:

```
godot --headless --path . --script res://tools/exportar.gd -- <orden> [opciones]
```

Órdenes, con los métodos de `BuildWindows` que reproducen:

| Orden | Equivale a | Qué hace |
|---|---|---|
| `release-todo` | `ReleaseTodo` | Release nuevo de Windows y Linux, Full y Lite |
| `release <windows\|linux> [full\|lite]` | `ReleaseFullYLite`, `ReleaseLinuxFullYLite` | Release nuevo de una plataforma |
| `release <windows\|linux> <full\|lite> --misma-version` | `ReleaseFull`, `ReleaseLite`, `ReleaseLinuxFull`, `ReleaseLinuxLite` | Rehace un build con la misma versión, si es de hoy |
| `pruebas <windows\|linux> <full\|lite> [--ejecutar]` | `PruebasFull`, `PruebasLite`, `PruebasLinux*` | Build de pruebas; `--ejecutar` solo en Windows |

Cada exportación es `OS.execute(OS.get_executable_path(), ["--headless", "--path", <proyecto>, "--export-release" | "--export-debug", <preset>, <ruta>])`, comprobando el código de salida y que el fichero existe.

Si algo falla, la herramienta escribe el error con `push_error` y sale con código 1, como `EditorApplication.Exit(1)`. Si va bien, lista las rutas completas de los ficheros generados.

**Carpeta de salida:** `../@Builds/BuildsPC/`, relativa a la carpeta del proyecto, igual que en el original. Los prefijos llevan `Godot` para no mezclarse con los builds de Unity:

| Build | Carpeta |
|---|---|
| Release Windows | `CielitoLindoGodotPC{versión}` y `CielitoLindoGodotPCLite{versión}` |
| Release Linux | `CielitoLindoGodotPCLinux{versión}` y `CielitoLindoGodotPCLiteLinux{versión}` |
| Pruebas | `Pruebas/CielitoLindoGodotPC[Lite][Linux]_{yyMMdd_HHmm}` |

### D5. Versión
`CalculaVersion(anterior, nuevoRelease, hoy)` es una función estática pura y se puede probar:
- si `anterior` no es de hoy, devuelve `1.YY.MM.DD`;
- si es de hoy, un release nuevo lleva la letra siguiente (sin letra → `b`, y así hasta `z`; después, error);
- al rehacer un build se mantiene `anterior`.

La versión se guarda en `application/config/version` de `project.godot`, como `bundleVersion` en `ProjectSettings` de Unity. Se escribe editando solo esa línea del texto, porque `ProjectSettings.save()` reescribe el fichero entero. Si falla una exportación, se vuelve a la versión anterior.

En Windows:
- `file_version` tiene que ser numérico, así que lleva `1.YY.MM.DD` sin letra;
- `product_version` lleva la versión completa.

`exportar.gd` escribe los dos en `export_presets.cfg` antes de exportar y deja el fichero como estaba al terminar, como `EstadoPlayerSettings`.

### D6. Comprobaciones
Antes de exportar se comprueba lo siguiente, como `ComprobacionesConfiguracion` del original:
- `GameManager.gamePlatform == PC`;
- `FPSLimitter` con `tweakEnabled == false` y `timeScale == 1`. Se leen los valores por defecto del script, que es un autoload;
- el `AudioManager` sin clips vacíos ni listas vacías o con huecos. En el port es el autoload `scenes/autoload/AudioManager.tscn`, no un nodo de `Logo`;
- además, exclusiva del port: que existan las plantillas `windows_release_x86_32.exe`, `windows_debug_x86_32.exe`, `linux_release.x86_64` y `linux_debug.x86_64` en la carpeta de plantillas de 4.8.

En un release, si alguna comprobación falla, no se exporta nada. En un build de pruebas, las comprobaciones son solo avisos. Las plantillas que faltan son error en los dos casos.

### D7. Icono y pantalla de arranque
- **Icono:** `application/config/icon` pasa a ser `res://assets/Sprites/AppIcon/ICONO_Android.png`, el mismo en las dos versiones, como en Unity.
- **Pantalla de arranque:**
  - `boot_splash/bg_color = Color(0.137, 0.122, 0.125)`, el fondo del splash del original;
  - `boot_splash/show_image=false`.

  El logotipo de Unity no se porta. Tampoco se muestra el de Godot, para que el arranque se parezca al del original.

## Risks / Trade-offs

- **Overrides por etiqueta personalizada (D2):** comprobado en la tarea 1.2; se resuelven en el juego exportado.
- **Windows x86 de 32 bits:** Godot 4.8 tiene plantilla de 32 bits, pero se prueba menos que la de 64. Se mantiene porque es la plataforma del original, que apunta a equipos modestos. Si diera problemas, se trataría como diferencia que el usuario decide.
- **Linux sin probar aquí:** no hay WSL. El build se valida con `file`/cabecera ELF y lo prueba el usuario en un equipo Linux.
- **Icono del ejecutable de Windows:** Godot lo cambia sin `rcedit` desde la 4.3. Se comprueba en el `.exe` exportado.
- **Sin Lite de Unity con la que comparar:** la comparación es con las specs del original y con las pruebas que ya fijan `gameLicense = Free`.
