## Port de UnityEngine.SceneManagement.SceneManager.LoadScene(nombre): la escena "X" es res://scenes/X.tscn.
## Como en Unity, el cambio se hace al final del fotograma: change_scene_to_file saca la escena actual del árbol
## en el acto, así que se llama diferido y el código que sigue a LoadScene aún ve la escena actual.
##
## Escenas aún no portadas (los finales y GameOver hasta su cambio; design D6 de menus): se avisa en el log y se
## vuelve al título, que es lo más parecido a terminar y volver al menú.
class_name SceneManager
extends RefCounted

const CARPETA := "res://scenes/"
const ESCENA_SIN_PORTAR := "Title" # escena a la que se va si la pedida no existe

## Última escena pedida, tal como la pidió el código portado (para las pruebas)
static var ultimaEscenaPedida: String = ""
## Todas las escenas pedidas, en orden (para las pruebas)
static var escenasPedidas: Array[String] = []
## Solo para las pruebas: con true, LoadScene apunta la escena pedida pero no cambia de escena, para comprobar
## cuándo y qué escena pide un script sin cargarla
static var soloRegistrar: bool = false


static func LoadScene(sceneName: String) -> void:
	ultimaEscenaPedida = sceneName
	escenasPedidas.append(sceneName)
	if soloRegistrar:
		return
	var ruta := RutaDeEscena(sceneName)
	if not ResourceLoader.exists(ruta):
		push_warning("SceneManager: la escena %s aún no está portada; se vuelve a %s" % [sceneName, ESCENA_SIN_PORTAR])
		ruta = RutaDeEscena(ESCENA_SIN_PORTAR)
		GameManager.currentGameState = GameManager.GameState.InTitle
	var arbol := Engine.get_main_loop() as SceneTree
	arbol.change_scene_to_file.call_deferred(ruta)


static func RutaDeEscena(sceneName: String) -> String:
	return CARPETA + sceneName + ".tscn"
