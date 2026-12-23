## Port de EditorButton.cs: botón del editor de niveles (jugar, guardar, borrar, nivel siguiente o anterior y
## salir). Es un nodo hijo del Sprite2D del GameObject (el SpriteRenderer) y hermano de su BoxCollider2DRaton, que
## le reparte OnMouseDown y OnMouseUp.
class_name EditorButton
extends Node

## Acciones posibles de un EditorButton; no reordenar (mismo orden que en el original)
enum EditorButtonType {
	Play, ## guarda el nivel y entra a jugarlo
	Save, ## guarda el nivel de usuario actual
	Delete, ## vacía el nivel de usuario actual
	NextUserLevel, ## pasa al siguiente nivel de usuario, hasta GameManager.userLevelMax
	PrevUserLevel, ## vuelve al nivel de usuario anterior, como mínimo el 1
	Exit, ## sale a la pantalla de título
}

## Acción que ejecuta este botón. Se elige en la escena.
@export var type: EditorButtonType

var originalScale: Vector2 # Escala del botón sin pulsar, para restaurarla al soltarlo
var originalColor: Color # Color del sprite sin pulsar, para restaurarlo al soltarlo
var spriteRenderer: Sprite2D

# Textos 3D de aviso compartidos por todos los botones (su Label hace de TextMesh y su visibilidad de
# MeshRenderer): los rellena el primer _ready que los encuentra y se vuelven a buscar si la escena se ha recargado
static var levelSavedText: Label
static var playLevelText: Label

# Control de pulsaciones repetidas del botón
var initialtime: float = 0 # GameManager.time (Time.time) de la última pulsación que ejecutó una acción
var waitingSecondsInPulsations: float = 0.5 # Espera base entre acciones, en segundos; cada tipo de botón la multiplica


## Awake y Start: guarda el SpriteRenderer del botón, su escala y su color originales y, si aún no se han
## encontrado, busca por grupo (etiqueta) los textos "Nivel guardado" y "A jugar". Si falta alguno, avisa por
## consola y el botón funciona sin mostrar ese texto.
func _ready() -> void:
	spriteRenderer = get_parent() as Sprite2D
	if not is_instance_valid(levelSavedText):
		levelSavedText = _textoDe("LevelSavedText")
	if not is_instance_valid(playLevelText):
		playLevelText = _textoDe("PlayLevelText")
	originalScale = spriteRenderer.scale
	originalColor = spriteRenderer.self_modulate


func _textoDe(tag: String) -> Label:
	var objeto := get_tree().get_first_node_in_group(tag)
	if objeto == null:
		push_warning("EditorButton: no se encuentra el objeto con etiqueta " + tag)
		return null
	return objeto.get_node_or_null("TextMesh/Label") as Label


## Al pulsar el botón, cambia su aspecto, reproduce el sonido de menú y ejecuta su acción si ha pasado suficiente
## tiempo desde la última.
func OnMouseDown() -> void:
	spriteRenderer.scale = originalScale * 0.95 # Reducimos un poco el tamaño del botón al pulsarlo
	spriteRenderer.self_modulate = Color(1.0, 0.6, 0.0, 1.0) # Naranja mientras está pulsado
	AudioManager.PlayMenuClip()

	# Cada acción exige una espera distinta desde la última pulsación para evitar repeticiones:
	# jugar 2 s, guardar y salir 1,5 s, borrar 0,5 s y cambiar de nivel 0,125 s.
	# El sonido y el cambio de aspecto se producen siempre, aunque la acción se ignore.
	match type:
		EditorButtonType.Play:
			if GameManager.time > initialtime + waitingSecondsInPulsations * 4:
				initialtime = GameManager.time
				ShowTextAndPlay()
		EditorButtonType.Save:
			if GameManager.time > initialtime + waitingSecondsInPulsations * 3:
				initialtime = GameManager.time
				ShowTextAndSave()
		EditorButtonType.Delete:
			if GameManager.time > initialtime + waitingSecondsInPulsations:
				initialtime = GameManager.time
				LevelEditorManager.ClearUserLevel()
		EditorButtonType.NextUserLevel:
			if GameManager.time > initialtime + waitingSecondsInPulsations / 4:
				initialtime = GameManager.time
				if GameManager.currentUserLevel < GameManager.userLevelMax:
					GameManager.currentUserLevel += 1
					# Solo en memoria: LevelEditorManager guarda los PlayerPrefs en disco al pausar la app o salir de la escena
					PlayerPrefs.SetInt("CurrentUserLevel", GameManager.currentUserLevel)
					LevelEditorManager.LoadUserLevelFromCSV(GameManager.currentUserLevel)
		EditorButtonType.PrevUserLevel:
			if GameManager.time > initialtime + waitingSecondsInPulsations / 4:
				initialtime = GameManager.time
				if GameManager.currentUserLevel > 1:
					GameManager.currentUserLevel -= 1
					# Solo en memoria: LevelEditorManager guarda los PlayerPrefs en disco al pausar la app o salir de la escena
					PlayerPrefs.SetInt("CurrentUserLevel", GameManager.currentUserLevel)
					LevelEditorManager.LoadUserLevelFromCSV(GameManager.currentUserLevel)
		EditorButtonType.Exit:
			if GameManager.time > initialtime + waitingSecondsInPulsations * 3:
				initialtime = GameManager.time
				LevelManager.ExitToTitle()
				# PC: al volver al título, el menú queda en la opción del editor de niveles
				GameManager.currentMenuItem = GameManager.MenuItem.LevelEditor
				GameManager.currentGameState = GameManager.GameState.InTitle
		_:
			pass


## Al soltar el botón, recupera su escala y color originales.
func OnMouseUp() -> void:
	spriteRenderer.scale = originalScale
	spriteRenderer.self_modulate = originalColor


## Muestra el aviso traducido "Nivel guardado", guarda el nivel de usuario actual en su CSV y oculta el aviso al
## cabo de 1 segundo.
func ShowTextAndSave() -> void:
	var texto := levelSavedText
	var hayTexto := is_instance_valid(texto)
	if hayTexto:
		texto.text = I18n.Fields["Main.LevelEditor.LevelSavedText.text"]
		# Mostramos el texto
		texto.visible = true
	# Guardamos
	LevelEditorManager.SaveCurrentUserLevel()
	# Esperamos un poco
	await get_tree().create_timer(1.0, false).timeout
	# Ocultamos el texto
	if hayTexto and is_instance_valid(texto):
		texto.visible = false


## Muestra el aviso traducido "A jugar", guarda el nivel de usuario y los PlayerPrefs, y a los 0,75 segundos entra
## a jugar el nivel con la transición de cortinas (LevelManager.enterLevelFromEditorCR).
func ShowTextAndPlay() -> void:
	var texto := playLevelText
	var hayTexto := is_instance_valid(texto)
	if hayTexto:
		texto.text = I18n.Fields["Main.LevelEditor.PlayLevelText.text"]
		# Mostramos el texto
		texto.visible = true
	# Guardamos el nivel y, con PlayerPrefs.Save, el nivel de usuario seleccionado
	LevelEditorManager.SaveCurrentUserLevel()
	PlayerPrefs.Save()
	# Esperamos un poco
	await get_tree().create_timer(0.75, false).timeout
	if not is_instance_valid(LevelManager.instance):
		return # la escena ya no existe (StopCoroutine al destruirse el botón)
	# Ocultamos el texto
	if hayTexto and is_instance_valid(texto):
		texto.visible = false
	# Entramos en el nivel. La corrutina se lanza en LevelManager para que siga aunque este botón se desactive
	LevelManager.instance.enterLevelCurtains("enterLevelFromEditorCR")
