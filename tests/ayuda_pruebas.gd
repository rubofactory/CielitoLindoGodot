## Utilidades comunes de las pruebas que instancian Main.
class_name AyudaPruebas
extends RefCounted


## Carpeta de datos propia para PersistenceManager: Main lee y guarda el progreso, que no debe ser el del jugador.
## Se vacía al empezar para que cada ejecución parta del progreso vacío.
static func carpetaDeDatos(nombre: String) -> String:
	var carpeta := "user://tests/" + nombre
	var abs := ProjectSettings.globalize_path(carpeta)
	if DirAccess.dir_exists_absolute(abs):
		for f in DirAccess.get_files_at(abs):
			DirAccess.remove_absolute(abs.path_join(f))
	DirAccess.make_dir_recursive_absolute(abs)
	PersistenceManager.instance.ConfigurarCarpetas(carpeta, "")
	return carpeta


## Pasa PlayerPrefs a user://tests/<nombre>/PlayerPrefs.cfg y vuelve a aplicar la escala de resolución con esas
## preferencias: GameManager ya ha aplicado en su _ready la del usuario, que no debe influir en las pruebas
static func preferenciasDePrueba(nombre: String) -> void:
	PlayerPrefs.Recargar("user://tests/%s/PlayerPrefs.cfg" % nombre)
	ResolutionSettings.AplicarAlArrancar()
	ResolutionSettings.Aplicar()


## Para todos los sonidos y espera a que el servidor de audio suelte sus reproducciones (en su hilo, en tiempo
## real): si se sale con sonidos en marcha, Godot avisa de recursos sin liberar
static func paraSonidos(arbol: SceneTree) -> void:
	if AudioManager.instance != null:
		for n in AudioManager.instance.get_children():
			if n is AudioSource:
				n.Stop()
	OS.delay_msec(50)
	await arbol.process_frame


## Libera la escena (Main o un menú), el CurtainsManager y el MenuItemRoll persistentes (DontDestroyOnLoad) y
## para los sonidos
static func cierra(arbol: SceneTree, main: Node) -> void:
	if is_instance_valid(main):
		main.free()
	if is_instance_valid(CurtainsManager.instance):
		CurtainsManager.instance.free()
	if is_instance_valid(MenuItemRoll.instance):
		MenuItemRoll.instance.free()
	MenuItemRoll.instance = null
	await paraSonidos(arbol)


## Coloca personajes y elementos en celdas dadas de un nivel vacío (movimiento-jugador 1.3). Escribe el nivel de
## usuario U{n}.csv en la carpeta de datos de la prueba y lo carga en Main como desde el editor
## (cargaYDibujaNivelFromEditor), así R lo recarga igual.
## celdas: Vector2i(columna 1-13, fila 0-9 de arriba abajo) -> código del CSV ("P", "L", "R", "T", "D", "PL"...).
## dobles: código ("R", "T", "D", "S", "G") -> script de DoblesElementos que se pone en cada instancia de ese tipo.
## Espera dos pasos de física, para que la física vea los cuerpos en su sitio.
static func cargaNivel(arbol: SceneTree, carpeta: String, n: int, celdas: Dictionary, dobles: Dictionary = {}) -> void:
	var texto := ""
	for fila in 10:
		var linea := str(n)
		for col in range(1, 14):
			linea += "," + String(celdas.get(Vector2i(col, fila), ""))
		texto += linea + ",\n"
	var f := FileAccess.open(carpeta.path_join("U%d.csv" % n), FileAccess.WRITE)
	f.store_string(texto)
	f.close()
	GameManager.currentUserLevel = n
	LevelManager.cargaYDibujaNivelFromEditor(n)
	ponDobles(dobles)
	await arbol.physics_frame
	await arbol.physics_frame


## Pone los dobles de DoblesElementos en las instancias del nivel cargado (código del CSV -> script)
static func ponDobles(dobles: Dictionary) -> void:
	var dto := LevelManager.levelDTO
	var listas := {"R": dto.rocksInstancesList, "T": dto.terrainInstancesList, "D": dto.demonsInstancesList,
			"S": dto.saintsInstancesList, "G": dto.gargoylesInstancesList}
	for codigo in dobles:
		for instancia in listas[codigo]:
			instancia.set_script(dobles[codigo])


## Instancia del nivel cargado con ese código del CSV ("R", "T", "D", "S", "G", "D1"...) en la celda (columna, fila)
## del CSV, o null. Las instancias se colocan con 1 unidad de desplazamiento en Y (celdaAMundo(col, fila, 1)).
static func instanciaEn(codigo: String, col: int, fila: int) -> Node2D:
	var dto := LevelManager.levelDTO
	var listas := {"R": dto.rocksInstancesList, "T": dto.terrainInstancesList, "D": dto.demonsInstancesList,
			"S": dto.saintsInstancesList, "G": dto.gargoylesInstancesList, "D1": dto.doorsInstancesList}
	var donde := LevelManager.celdaAMundo(col, fila, 1)
	for n in listas[codigo]:
		if is_instance_valid(n) and (n as Node2D).global_position.is_equal_approx(donde):
			return n
	return null


## Espera n fotogramas de proceso
static func fotogramas(arbol: SceneTree, n: int) -> void:
	for i in n:
		await arbol.process_frame


## transform.position de Unity de un nodo (unidades de 16 px, Y hacia arriba)
static func posUnity(n: Node2D) -> Vector2:
	return Vector2(n.global_position.x / 16.0, -n.global_position.y / 16.0)


## Posición de un personaje en la celda (columna, fila) del CSV, en píxeles de Godot
static func celda(col: int, fila: int) -> Vector2:
	return LevelManager.celdaAMundo(col, fila, 0)


## Abre Main en partida en el nivel 1, en modo de depuración, con su propia carpeta de datos y las fuentes de
## sonido del personaje y de los elementos (interfaz, rocas, Muerte, puertas, terreno, demonios, gárgolas y santos)
## sustituidas por espías. Con arcade, en modo arcade (sin depuración). Devuelve Main.
static func abreMain(arbol: SceneTree, nombre: String, arcade: bool = false) -> Node2D:
	carpetaDeDatos(nombre)
	preferenciasDePrueba(nombre)
	I18n.idiomaDelSistemaForzado = "es"
	I18n.LoadLanguage()
	GameManager.arcadeMode = arcade
	GameManager.debugMode = not arcade
	GameManager.players = 1
	GameManager.gameLicense = GameManager.GameLicense.Pay
	GameManager.nivelMax = GameManager.calculateNivelMax()
	GameManager.currentLevel = 1
	GameManager.currentLevelLeidoDelProgreso = true
	GameManager.currentGameState = GameManager.GameState.InGame
	await arbol.process_frame # AudioManager.instance se asigna en su _ready
	GameManager.debugMode = not arcade # GameManager._ready lo pone según la build si es su primer fotograma
	espiaFuentes(["UISource", "rockSource", "deathSource", "doorSource", "terrainSource", "demonSource",
			"gargoyleSource", "saintSource"])
	var main: Node2D = load("res://scenes/Main.tscn").instantiate()
	arbol.root.add_child(main)
	arbol.current_scene = main
	await arbol.process_frame
	await arbol.process_frame
	return main


## Sustituye por espías las fuentes de AudioManager indicadas (por nombre de campo) y vacía el registro.
## AudioManager.instance ya debe existir (se asigna en su _ready, el primer fotograma).
static func espiaFuentes(campos: Array) -> void:
	for campo in campos:
		var espia := EspiaSonido.new()
		espia.name = "Espia_" + campo
		espia.fuente = campo
		AudioManager.instance.add_child(espia)
		AudioManager.instance.set(campo, espia)
	EspiaSonido.registro.clear()


## Fuente de sonido que solo apunta lo que se le pide (Play y PlayOneShot), sin sonar: nada queda en el servidor
## de audio. Todos los espías apuntan en el mismo registro, en orden: [fuente, nombre del clip, método, tono]
class EspiaSonido extends AudioSource:
	static var registro: Array = []
	var fuente: String

	func PlayOneShot(unClip: AudioStream, _volumeScale: float = 1.0) -> void:
		registro.append([fuente, _nombre(unClip), "PlayOneShot", pitch])

	func Play() -> void:
		registro.append([fuente, _nombre(clip), "Play", pitch])

	func PlayDelayed(_delay: float) -> void:
		registro.append([fuente, _nombre(clip), "PlayDelayed", pitch])

	static func _nombre(c: AudioStream) -> String:
		return c.resource_path.get_file().get_basename() if c != null else ""


## Clips apuntados por los espías desde el último olvidaSonidos, en orden
static func sonidos() -> Array:
	return EspiaSonido.registro.map(func(r): return r[1])


## Entradas completas del registro ([fuente, clip, método, tono]) desde el último olvidaSonidos
static func registroDeSonidos() -> Array:
	return EspiaSonido.registro.duplicate()


static func olvidaSonidos() -> void:
	EspiaSonido.registro.clear()
