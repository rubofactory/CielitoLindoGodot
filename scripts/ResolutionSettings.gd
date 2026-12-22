## Port de ResolutionSettings.cs (design D5 de menus).
## Escala de resolución elegible en Opciones: el juego se dibuja a una fracción de la resolución del escritorio y la
## imagen se amplía a pantalla completa, como Screen.SetResolution en FullScreenWindow. La escala elegida se guarda
## en PlayerPrefs ("ResolutionScaleIndex") y se aplica al arrancar.
##
## En Godot: con la escala completa la ventana dibuja como siempre (stretch canvas_items, a la resolución de la
## ventana). Con una escala menor, el viewport raíz pasa a modo VIEWPORT con content_scale_size del tamaño de la
## imagen 1.85:1 que cabe en Ancho x Alto: se dibuja de verdad a esa resolución y Godot la amplía a la pantalla.
## El área visible pasa a medir eso mismo (en modo VIEWPORT el área 2D es la de dibujo; content_scale_factor solo
## la divide), así que lo compensan, como en Unity, quienes dependen de ella: las cámaras ajustan su zoom a la
## altura visible (CameraBackground, tamaño ortográfico fijo) y los lienzos su escala (CanvasScaler).
class_name ResolutionSettings
extends RefCounted

const escalas: Array[float] = [1.0, 0.75, 0.5, 0.375]
const clavePlayerPrefs := "ResolutionScaleIndex"

static var IndiceActual: int = 0

## Solo para las pruebas: resolución nativa forzada (Vector2i.ZERO = la del monitor)
static var nativaForzada: Vector2i = Vector2i.ZERO


## RuntimeInitializeOnLoadMethod(BeforeSceneLoad): lo llama GameManager en su _ready, antes de la primera escena
static func AplicarAlArrancar() -> void:
	IndiceActual = clampi(PlayerPrefs.GetInt(clavePlayerPrefs, 0), 0, escalas.size() - 1)
	if IndiceActual != 0:
		Aplicar()


## Avanza (delta 1, resolución más baja) o retrocede (delta -1) de forma circular, lo guarda y lo aplica
static func Cambiar(delta: int) -> void:
	IndiceActual = (IndiceActual + delta + escalas.size()) % escalas.size()
	PlayerPrefs.SetInt(clavePlayerPrefs, IndiceActual)
	PlayerPrefs.Save()
	Aplicar()


static func Ancho() -> int:
	return Escalar(AnchoNativo())


static func Alto() -> int:
	return Escalar(AltoNativo())


## Display.main.systemWidth: resolución nativa del monitor de la ventana
static func AnchoNativo() -> int:
	return _nativa().x


static func AltoNativo() -> int:
	return _nativa().y


static func _nativa() -> Vector2i:
	if nativaForzada != Vector2i.ZERO:
		return nativaForzada
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


## Redondea al entero más próximo, baja al par y nunca de 2
static func Escalar(nativo: int) -> int:
	var valor := roundi(nativo * escalas[IndiceActual])
	return maxi(2, valor - valor % 2)


static func Aplicar() -> void:
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol == null:
		return
	var ventana := arbol.root
	var base := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")),
			int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	if IndiceActual == 0:
		ventana.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		ventana.content_scale_size = base
		ventana.content_scale_factor = 1.0
		return
	var imagen := TamanoDeImagen(Vector2i(Ancho(), Alto()), float(base.x) / base.y)
	ventana.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	ventana.content_scale_size = imagen
	ventana.content_scale_factor = 1.0


## Rectángulo con la proporción dada que cabe en la resolución (con bandas, como AspectUtility)
static func TamanoDeImagen(resolucion: Vector2i, proporcion: float) -> Vector2i:
	if float(resolucion.x) / resolucion.y > proporcion:
		return Vector2i(roundi(resolucion.y * proporcion), resolucion.y)
	return Vector2i(resolucion.x, roundi(resolucion.x / proporcion))
