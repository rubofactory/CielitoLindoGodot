# 11. Persistencia

> **Lo que aprenderás:**
> - Dónde puede escribir un juego: `res://` frente a `user://`.
> - A guardar y leer progreso en JSON, con nombres de campo estables.
> - A guardar de forma segura (escritura atómica) para no corromper la partida.
> - A leer de forma tolerante datos viejos, incompletos o ajenos.
> - Preferencias simples con `ConfigFile`.
>
> **Ficheros:** [PersistenceManager.gd](../../scripts/PersistenceManager.gd), [GameDataSaved.gd](../../scripts/GameDataSaved.gd),
> [LevelStatus.gd](../../scripts/LevelStatus.gd), [PlayerPrefs.gd](../../scripts/PlayerPrefs.gd)

## Dónde guardar: `user://`

`res://` es la carpeta del proyecto. En el juego exportado está dentro de un paquete (`.pck`) de **solo lectura**: no
se puede escribir ahí. Para los datos del jugador está **`user://`**, una carpeta propia del juego en el perfil del
usuario. En este proyecto, por los ajustes de `project.godot`:

- Windows: `%APPDATA%\RuboFactory\CielitoLindo\`
- Linux: `~/.local/share/RuboFactory/CielitoLindo/`

(La versión Lite usa `CielitoLindo Lite`, gracias al override `custom_user_dir_name.cielito_lite`.) Desde el editor
la abres con *Proyecto → Abrir carpeta de datos de usuario*.

El juego guarda allí tres cosas:

| Fichero | Contenido | Quién lo escribe |
|---|---|---|
| `levelsStatusPC.json` | Progreso del modo historia | [PersistenceManager.gd](../../scripts/PersistenceManager.gd) |
| `U1.csv` ... `U200.csv` | Niveles de usuario del editor | [LevelEditorManager.gd](../../scripts/LevelEditorManager.gd) |
| `PlayerPrefs.cfg` | Idioma, último nivel de usuario, escala de resolución | [PlayerPrefs.gd](../../scripts/PlayerPrefs.gd) |

## Qué se guarda: el progreso en JSON

JSON es un formato de texto para datos estructurados: objetos `{clave: valor}`, listas `[...]`, números, textos,
`true`/`false`/`null`. Es legible, todos los lenguajes lo entienden y Godot lo lee y escribe con la clase `JSON`.

El progreso es una lista de 300 estados de nivel (el índice es el nivel menos uno) más el último nivel jugado. Cada
estado es un [LevelStatus.gd](../../scripts/LevelStatus.gd):

<!-- fuente: scripts/LevelStatus.gd -->
```gdscript
var resolutionTime: float = -1.0 # en segundos; negativo significa que no se ha cronometrado
var levelRanking: LevelManager.LevelRanking = LevelManager.LevelRanking.NotRanked # sin ranking por defecto
var levelState: LevelManager.LevelResolution = LevelManager.LevelResolution.NotPlayed # por defecto no jugado


## Mismo objeto que escribe JsonUtility (enums como enteros, en el mismo orden de claves).
func a_diccionario() -> Dictionary:
	return {"resolutionTime": float(resolutionTime), "levelRanking": int(levelRanking), "levelState": int(levelState)}
```

Y el conjunto se convierte en texto con `JSON.stringify`:

<!-- fuente: scripts/GameDataSaved.gd -->
```gdscript
func a_json() -> String:
	var estados: Array = []
	for s in levelStatusArray:
		estados.append((s if s != null else LevelStatus.new()).a_diccionario())
	# sort_keys = false: mismo orden de claves que JsonUtility
	return JSON.stringify({"levelStatusArray": estados, "lastLevelLoaded": lastLevelLoaded, "version": version}, "", false)
```

Reglas de oro que este código respeta, y que te conviene seguir en cualquier juego:

- **Los nombres de campo no se cambian nunca**: son el formato del fichero. Si los cambias, las partidas guardadas
  dejan de leerse. El comentario de la clase lo advierte; aquí, además, el fichero es **el mismo que usa la versión
  Unity**, así que puedes pasar tu progreso de una a otra.
- **Los enums se guardan como enteros**, y por eso los enums `LevelRanking` y `LevelResolution` dicen "no reordenar"
  ([LevelManager.gd:10](../../scripts/LevelManager.gd#L10)).
- **Hay un campo `version`**: si algún día cambia el formato, el juego sabrá qué versión está leyendo y podrá
  convertirla.

¿Cuándo se guarda? Al **cargar** cada nivel del modo historia, con el progreso en memoria y ese nivel como último
jugado ([LevelManager.gd:587](../../scripts/LevelManager.gd#L587)). Completar un nivel solo lo marca en memoria; se
escribe al cargar el siguiente. Así hay un único punto de guardado, fácil de razonar.

## Guardar sin romper nada: escritura atómica

¿Qué pasa si el juego se cierra (o se va la luz) justo mientras escribe el fichero? Que queda a medias y el jugador
pierde todo su progreso. La técnica estándar para evitarlo es la **escritura atómica**: escribir en un fichero
temporal y, cuando está completo, **renombrarlo** sobre el definitivo. Renombrar es una operación instantánea del
sistema operativo: o se ha hecho o no, nunca a medias.

<!-- fuente: scripts/PersistenceManager.gd -->
```gdscript
func _escribirAtomico(contenido: PackedByteArray, ruta: String = "") -> bool:
	if ruta == "":
		ruta = rutaJson
	var rutaTemporal := ruta + ".tmp"
	var f := FileAccess.open(rutaTemporal, FileAccess.WRITE)
	if f == null:
		push_warning("PersistenceManager: no se pudo guardar %s. %s" % [ruta.get_file(), error_string(FileAccess.get_open_error())])
		return false
	f.store_buffer(contenido)
	f.close()

	var final := ProjectSettings.globalize_path(ruta)
	var temporal := ProjectSettings.globalize_path(rutaTemporal)
	if not FileAccess.file_exists(ruta):
		var err := DirAccess.rename_absolute(temporal, final)
```

- `FileAccess.open(ruta, FileAccess.WRITE)` abre (o crea) un fichero para escribir. Devuelve `null` si falla, y
  `FileAccess.get_open_error()` dice por qué; `error_string` lo convierte en texto legible.
- `store_buffer` escribe bytes; `store_string` escribiría texto.
- `ProjectSettings.globalize_path` convierte `user://...` en una ruta real del sistema, que es lo que necesita
  `DirAccess.rename_absolute`.
- Si algo falla, **se avisa y se sigue**. Un error al guardar no debe tirar el juego.

## Leer sin romper nada: lectura tolerante

Al leer pasa lo contrario: el fichero puede no existir (primera partida), estar corrupto, ser de una versión anterior
o tener menos niveles. La lectura asume lo peor:

<!-- fuente: scripts/GameDataSaved.gd -->
```gdscript
static func desde_json(texto: String) -> GameDataSaved:
	var json := JSON.new()
	if json.parse(texto) != OK or not json.data is Dictionary:
		return null
	var d: Dictionary = json.data
	var datos := GameDataSaved.new()
	if d.get("levelStatusArray") is Array:
		for e in d["levelStatusArray"]:
			datos.levelStatusArray.append(LevelStatus.desde_diccionario(e))
	if d.get("lastLevelLoaded") is float or d.get("lastLevelLoaded") is int:
		datos.lastLevelLoaded = int(d["lastLevelLoaded"])
```

- `json.parse` devuelve `OK` o un error, y el resultado queda en `json.data`.
- Se comprueba el **tipo** de cada campo antes de usarlo (`is Array`, `is float`).
- Ojo: **JSON no distingue enteros de decimales**, y Godot lee todos los números como `float`. Por eso se acepta
  `float` o `int` y se convierte con `int()`.
- `d.get("clave")` devuelve `null` si la clave no existe, en vez de dar error como `d["clave"]`.

Después, [`Normalizar`](../../scripts/PersistenceManager.gd#L151) rellena el array hasta 300 posiciones y garantiza un
último nivel válido. El resto del juego puede confiar en que los datos están completos.

### Importar la partida de la versión Unity

Si no hay progreso propio pero existe el de la versión Unity en este ordenador, se copia (sin modificar el original).
Para encontrarlo, el código construye la ruta según el sistema operativo con `OS.has_feature("windows")` y
`OS.get_environment("USERPROFILE")` ([PersistenceManager.gd:39](../../scripts/PersistenceManager.gd#L39)). Es un buen
ejemplo de cómo un port puede ser respetuoso con los jugadores que ya tenían partida.

Con los niveles de usuario pasa lo mismo, pero fichero a fichero: la primera vez que se lee `U{n}.csv`, tanto para
jugarlo como para abrirlo en el editor, [`RutaNivelDeUsuario`](../../scripts/PersistenceManager.gd#L190) copia el de
la versión Unity si el port no lo tiene:

<!-- fuente: scripts/PersistenceManager.gd -->
```gdscript
func RutaNivelDeUsuario(n: int) -> String:
	var ruta := carpetaDatos.path_join("U%d.csv" % n)
	if not FileAccess.file_exists(ruta):
		ImportarNivelDeUsuarioDeUnity(n)
	return ruta
```

## Preferencias: `ConfigFile`

Para datos pequeños tipo "ajustes" Godot trae **`ConfigFile`**: un fichero con secciones y claves, como un `.ini`.
[PlayerPrefs.gd](../../scripts/PlayerPrefs.gd) imita la API de `PlayerPrefs` de Unity encima de él:

<!-- fuente: scripts/PlayerPrefs.gd -->
```gdscript
static func GetInt(clave: String, defecto: int = 0) -> int:
	var v: Variant = _datos().get_value(SECCION, clave, defecto)
	return int(v) if v is int or v is float else defecto


static func SetInt(clave: String, valor: int) -> void:
	_datos().set_value(SECCION, clave, valor)
	Save()
```

- `get_value(seccion, clave, defecto)` devuelve el defecto si no existe. Siempre ten un valor por defecto sensato.
- `Variant` es el tipo "cualquier cosa" de GDScript.
- `_datos()` carga el fichero la primera vez y lo reutiliza (**carga perezosa**).
- Se guarda en cada `Set*`, que es lo más seguro para datos que cambian poco.

El idioma (`Language`), el último nivel de usuario (`CurrentUserLevel`) y la escala de resolución
(`ResolutionScaleIndex`) van aquí.

## Pruébalo tú

1. Juega un par de niveles, abre la carpeta de datos de usuario y mira `levelsStatusPC.json`. Busca el
   `"levelState": 0` (resuelto) de los niveles que hayas completado.
2. **Con una copia de seguridad del fichero**, borra a mano la mitad del JSON para "corromperlo" y arranca el juego:
   empieza con el progreso vacío y avisa en la consola, sin cerrarse. Restaura la copia.
3. Ejecuta `godot --headless --path . --script res://tests/test_persistencia.gd`. Usa su propia carpeta de datos, así
   que no toca tu partida.

## Resumen

- `res://` es de solo lectura en el juego exportado; los datos del jugador van en `user://`.
- JSON para el progreso: nombres de campo estables, enums como enteros y un campo de versión.
- Escritura atómica: fichero temporal + renombrar.
- Lectura tolerante: comprobar tipos, valores por defecto, normalizar.
- `ConfigFile` para preferencias.

Siguiente: [12. Modo arcade y efectos](12-arcade-y-efectos.md).
