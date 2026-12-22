## Port de UnityEngine.SceneManagement.SceneManager.LoadScene(nombre): la escena "X" es res://scenes/X.tscn.
## Como en Unity, el cambio se hace al final del fotograma: change_scene_to_file saca la escena actual del árbol
## en el acto, así que se llama diferido y el código que sigue a LoadScene aún ve la escena actual.
## Una escena que no existe da error al cargarla, como cualquier otro recurso que falta (design D6 de
## modo-arcade-y-finales).
class_name SceneManager
extends RefCounted

const CARPETA := "res://scenes/"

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
	var arbol := Engine.get_main_loop() as SceneTree
	arbol.change_scene_to_file.call_deferred(RutaDeEscena(sceneName))


static func RutaDeEscena(sceneName: String) -> String:
	return CARPETA + sceneName + ".tscn"
