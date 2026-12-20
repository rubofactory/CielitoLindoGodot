## Port de UnityEngine.SceneManagement.SceneManager.LoadScene(nombre): la escena "X" es res://scenes/X.tscn.
## Como en Unity, el cambio se hace al final del fotograma: change_scene_to_file saca la escena actual del árbol
## en el acto, así que se llama diferido y el código que sigue a LoadScene aún ve la escena actual.
##
## PROVISIONAL (design main-escena-y-niveles D9): mientras una escena no esté portada (Title, Ending10...),
## se avisa en el log y se carga Arranque, que vuelve a abrir Main. Al portar Title hay que quitar el desvío
## (ver .port/notas.md).
class_name SceneManager
extends RefCounted

const CARPETA := "res://scenes/"
const ESCENA_PROVISIONAL := "Arranque"

## Última escena pedida, tal como la pidió el código portado (para las pruebas)
static var ultimaEscenaPedida: String = ""


static func LoadScene(sceneName: String) -> void:
	ultimaEscenaPedida = sceneName
	var ruta := RutaDeEscena(sceneName)
	if not ResourceLoader.exists(ruta):
		push_warning("SceneManager: la escena %s aún no está portada; se carga %s" % [sceneName, ESCENA_PROVISIONAL])
		ruta = RutaDeEscena(ESCENA_PROVISIONAL)
	var arbol := Engine.get_main_loop() as SceneTree
	arbol.change_scene_to_file.call_deferred(ruta)


static func RutaDeEscena(sceneName: String) -> String:
	return CARPETA + sceneName + ".tscn"
