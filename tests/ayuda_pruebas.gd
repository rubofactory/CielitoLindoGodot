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


## Para todos los sonidos y espera a que el servidor de audio suelte sus reproducciones (en su hilo, en tiempo
## real): si se sale con sonidos en marcha, Godot avisa de recursos sin liberar
static func paraSonidos(arbol: SceneTree) -> void:
	if AudioManager.instance != null:
		for n in AudioManager.instance.get_children():
			if n is AudioSource:
				n.Stop()
	OS.delay_msec(50)
	await arbol.process_frame


## Libera Main y el CurtainsManager persistente (DontDestroyOnLoad) y para los sonidos
static func cierra(arbol: SceneTree, main: Node) -> void:
	if is_instance_valid(main):
		main.free()
	if is_instance_valid(CurtainsManager.instance):
		CurtainsManager.instance.free()
	await paraSonidos(arbol)
