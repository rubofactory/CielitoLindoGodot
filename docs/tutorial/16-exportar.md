# 16. Exportar el juego

> **Lo que aprenderás:**
> - Qué es exportar en Godot: plantillas, presets y el fichero `.pck`.
> - Que los ficheros que no son recursos (`.txt`, `.csv`) hay que incluirlos a mano.
> - Dos versiones del mismo juego (completa y Lite) con **etiquetas de características**.
> - Valores de configuración que cambian según la etiqueta.
> - Automatizar la exportación con un script: comprobaciones, versión del día y código de salida.
> - Un error que solo aparece en el juego exportado.
>
> **Ficheros:** [export_presets.cfg](../../export_presets.cfg), [project.godot](../../project.godot),
> [tools/exportar.gd](../../tools/exportar.gd), [GameManager.gd](../../scripts/GameManager.gd),
> [DisableInLiteVersion.gd](../../scripts/DisableInLiteVersion.gd)

## Qué es exportar

Mientras desarrollas, el editor de Godot ejecuta el juego leyendo los ficheros del proyecto. Para dárselo a otras
personas hay que **exportarlo**: Godot toma una **plantilla de exportación** (un ejecutable del motor ya compilado
para cada sistema, sin editor) y le añade un **pack** (`.pck`) con todos los recursos del juego. En este proyecto el
pack va **incrustado** dentro del ejecutable, así que el juego es un solo fichero.

Las plantillas se descargan desde el editor (*Editor > Gestionar plantillas de exportación*). Hacen falta las de la
misma versión exacta del motor. Se guardan en la carpeta de datos del editor, que depende del sistema:
`%APPDATA%/Godot/export_templates/` en Windows, `~/.local/share/godot/export_templates/` en Linux (en minúsculas) y
`~/Library/Application Support/Godot/export_templates/` en macOS. `tools/exportar.gd` la calcula así
([exportar.gd:323](../../tools/exportar.gd#L323)):

<!-- fuente: tools/exportar.gd -->
```gdscript
	return OS.get_data_dir().path_join("godot" if linux else "Godot").path_join("export_templates").path_join(nombre)
```

`OS.get_data_dir()` es la carpeta de datos del usuario de cada sistema. Ojo con `OS.get_config_dir()`: en Windows es
la misma, pero en Linux es `~/.config`, y ahí no están las plantillas.

## Presets

Un **preset** es una configuración de exportación con nombre: plataforma, arquitectura, qué ficheros incluir, nombre
del producto... Se crean en *Proyecto > Exportar* y se guardan en `export_presets.cfg`. Este proyecto tiene cuatro:

| Preset | Arquitectura | Etiqueta |
|---|---|---|
| Windows Full | x86_32 | — |
| Windows Lite | x86_32 | `cielito_lite` |
| Linux Full | x86_64 | — |
| Linux Lite | x86_64 | `cielito_lite` |

### Incluir ficheros que no son recursos

Godot exporta lo que **conoce** como recurso: escenas, scripts, texturas, sonidos importados... Un `.csv` o un `.txt`
que el código lee con `FileAccess` no es un recurso, y **no se incluye** si no se pide. El juego exportado arrancaría
sin niveles ni textos. Por eso cada preset tiene:

<!-- fuente: export_presets.cfg -->
```ini
include_filter="assets/Resources/I18n/*.txt, assets/Resources/*.csv"
```

Es uno de los errores más comunes al exportar por primera vez en Godot: "en el editor funciona y exportado no".
Prueba **siempre** el juego exportado.

## Dos juegos en uno: etiquetas de características

La versión Lite es gratuita: tiene 50 niveles, no tiene editor de niveles y muestra un aviso. No es otro proyecto:
es el mismo, exportado con una **etiqueta de característica** (*feature tag*) más, `cielito_lite`. En el código se
pregunta con `OS.has_feature`:

<!-- fuente: scripts/GameManager.gd -->
```gdscript
static var gameLicense: GameLicense = GameLicense.Free if OS.has_feature("cielito_lite") else GameLicense.Pay
```

Y a partir de ahí, el resto del juego pregunta por la licencia. El nivel máximo:

<!-- fuente: scripts/GameManager.gd -->
```gdscript
static func calculateNivelMax() -> int:
	if gameLicense == GameLicense.Free:
		return nivelMaxInFreeMode
```

O un componente reutilizable que esconde su nodo padre en la Lite (la opción "Editor de niveles" del menú):

<!-- fuente: scripts/DisableInLiteVersion.gd -->
```gdscript
func _ready() -> void:
	var go := get_parent() as CanvasItem
	if GameManager.gameLicense == GameManager.GameLicense.Pay:
		go.visible = true
		go.process_mode = Node.PROCESS_MODE_INHERIT
	elif GameManager.gameLicense == GameManager.GameLicense.Free:
		go.visible = false # SetActive(false)
		go.process_mode = Node.PROCESS_MODE_DISABLED
```

Godot ya trae etiquetas propias: `windows`, `linux`, `editor_runtime` (ejecutándose desde el editor), `debug`... El
proyecto las usa para, por ejemplo, abrir la ventana de desarrollo solo en el editor
([VentanaDesarrollo.gd](../../scripts/VentanaDesarrollo.gd)) o elegir la carpeta de datos de Unity según el sistema
([PersistenceManager.gd](../../scripts/PersistenceManager.gd)).

> **Viniendo de Unity:** las etiquetas hacen el papel de los *scripting define symbols* (`#if CIELITO_LITE`). La
> diferencia es que en Godot la comprobación ocurre al ejecutar, no al compilar: el código de las dos versiones va en
> los dos ejecutables.

### Configuración que cambia con la etiqueta

En `project.godot`, una opción puede tener un valor distinto para una etiqueta añadiendo `.etiqueta` al nombre:

<!-- fuente: project.godot -->
```ini
config/name="CielitoLindo"
config/name.cielito_lite="CielitoLindo Lite"
```

<!-- fuente: project.godot -->
```ini
config/custom_user_dir_name="RuboFactory/CielitoLindo"
config/custom_user_dir_name.cielito_lite="RuboFactory/CielitoLindo Lite"
```

Así la Lite tiene otro título de ventana y **otra carpeta de datos**: su progreso no se mezcla con el de la completa.
Un detalle que costó encontrar: `ProjectSettings.get_setting` devuelve el valor **base** aunque la etiqueta esté
activa; para leer el valor resuelto hay que usar `get_setting_with_override`.

## Automatizar la exportación

Exportar se puede hacer desde el editor, pero también desde la línea de comandos:

```
godot --headless --path . --export-release "Windows Full" ruta/CielitoLindo.exe
```

[tools/exportar.gd](../../tools/exportar.gd) se apoya en eso para hacer en un solo paso lo que a mano serían muchos:

```
godot --headless --path . --script res://tools/exportar.gd -- release-todo
```

Los argumentos después de `--` son para el script, y los lee con `OS.get_cmdline_user_args()`. Las órdenes son
`release-todo`, `release <windows|linux> [full|lite]` y `pruebas <windows|linux> <full|lite> [--ejecutar]` (un build de
depuración).

Lo que hace un release:

1. **Comprobaciones**: que la plataforma sea PC, que el limitador de FPS no tenga ajustes de prueba olvidados, que el
   `AudioManager` tenga todos sus clips, que estén las plantillas. Si algo falla, no exporta. Mejor un error ahora
   que un juego roto publicado.
2. **Versión**: `1.YY.MM.DD` del día, con una letra si ya hubo un release ese día (`1.26.12.10b`). Se escribe en
   `project.godot`.
3. **Exportar** cada combinación llamando al propio Godot como proceso hijo:

<!-- fuente: tools/exportar.gd -->
```gdscript
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--export-debug" if depuracion else "--export-release", preset, ruta]
	var codigo := OS.execute(OS.get_executable_path(), args, salida, true)
```

4. **Si algo falla, deshacer**: se restaura la versión anterior, para no "gastar" un número de versión en un build
   que no existe.

<!-- fuente: tools/exportar.gd -->
```gdscript
	correcto = error == ""
	_escribe(rutaPresets, textoPresets)
	if not correcto:
		_escribe(rutaProyecto, textoProyecto) # si algo falla no se gasta la versión
		return _falla(error)
```

Los builds salen fuera del proyecto, en `../@Builds/BuildsPC/`, en una carpeta por versión.

La lógica (calcular versión, interpretar argumentos, comprobar) está en funciones `static` separadas de la parte que
exporta de verdad. Así [test_exportar.gd](../../tests/test_exportar.gd) las prueba sin exportar nada.

## Un error que solo existe exportado

Al exportar, los scripts se guardan en formato binario. En ese proceso, el literal `"\uFEFF"` (la marca BOM que
algunos editores ponen al principio de los ficheros de texto) llegaba **vacío**. El código que quitaba la marca hacía
`begins_with("\uFEFF")`, que con una cadena vacía siempre es cierto: quitaba la primera letra de cada fichero de
idioma. Se perdía la primera clave de texto y, por una cadena de efectos, la Muerte no recibía el control. En el
editor todo funcionaba.

La solución fue comparar el código del carácter en vez de un literal:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
static func _quitaBOM(texto: String) -> String:
	return texto.substr(1) if not texto.is_empty() and texto.unicode_at(0) == 0xFEFF else texto
```

Y una prueba que falla si el literal vuelve a aparecer en `scripts/`. La moraleja: prueba el juego exportado, y
convierte cada error encontrado en una prueba.

## Pruébalo tú

1. Instala las plantillas de exportación de tu versión de Godot y exporta el preset "Windows Full" desde
   *Proyecto > Exportar*. Juega el ejecutable.
2. Quita `assets/Resources/*.csv` del `include_filter` de un preset, exporta y arranca: ¿qué pasa? Restáuralo.
3. En el editor, *Proyecto > Configuración del proyecto*, busca `config/name` y fíjate en el override de la Lite.
   Añade la etiqueta `cielito_lite` en *Depurar > Personalizar instancias de ejecución* (campo de etiquetas) o exporta un preset Lite, y comprueba que
   el selector solo llega al nivel 50.

## Resumen

- Exportar = plantilla del motor + pack de recursos.
- Los ficheros leídos con `FileAccess` (`.csv`, `.txt`) hay que incluirlos con `include_filter`.
- Etiquetas de características + `OS.has_feature` = varias versiones del mismo proyecto.
- `opción.etiqueta` en `project.godot` cambia la configuración según la etiqueta.
- Un script de exportación comprueba, versiona, exporta y deshace si falla.
- Prueba siempre el juego exportado.

Siguiente: [17. Ejercicios](17-ejercicios.md).
