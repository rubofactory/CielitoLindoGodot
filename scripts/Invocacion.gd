## Invoke y corrutinas con WaitForSeconds de Unity para los scripts de menús.
## invoca crea un Timer hijo del nodo que llama: si el nodo se destruye antes de tiempo (cambio de escena), el
## Timer se va con él y la llamada no se hace, como un Invoke pendiente de un MonoBehaviour destruido.
## Los Timer cuentan en tiempo de proceso (el mismo delta que Time.deltaTime) y no se paran con la pausa.
class_name Invocacion
extends RefCounted


## Llama a metodo pasados segundos (Invoke(nombre, segundos))
static func invoca(nodo: Node, metodo: Callable, segundos: float) -> void:
	var t := Timer.new()
	t.name = "Invoke_" + metodo.get_method()
	t.one_shot = true
	t.wait_time = maxf(segundos, 0.001) # wait_time 0 no está permitido; Invoke(x, 0) espera al fotograma siguiente
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.timeout.connect(func():
		t.queue_free()
		metodo.call())
	nodo.add_child(t)
	t.start()
