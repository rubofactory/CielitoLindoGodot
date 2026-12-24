# 10. Interfaz y menús

> **Lo que aprenderás:**
> - `Camera2D`: zoom, color de fondo y cómo mantener el encuadre a cualquier resolución.
> - `CanvasLayer` y nodos `Control`: interfaz que no se mueve con la cámara.
> - Textos en el mundo frente a textos de interfaz.
> - Un menú navegable con teclado y mando como máquina de estados.
> - Feedback de selección (latido) y transiciones con telón.
> - Traducción a varios idiomas con un diccionario de claves.
> - Escalar la resolución interna para máquinas lentas.
>
> **Ficheros:** [CameraBackground.gd](../../scripts/CameraBackground.gd), [CanvasScaler.gd](../../scripts/CanvasScaler.gd),
> [MenuItemRoll.gd](../../scripts/MenuItemRoll.gd), [MenuItemPCBehaviour.gd](../../scripts/MenuItemPCBehaviour.gd),
> [CurtainsManager.gd](../../scripts/CurtainsManager.gd), [I18n.gd](../../scripts/I18n/I18n.gd),
> [UIManager.gd](../../scripts/UIManager.gd), [ResolutionSettings.gd](../../scripts/ResolutionSettings.gd)

## La cámara

Una `Camera2D` decide qué trozo del mundo 2D se ve. Su `global_position` es el centro de la pantalla y su `zoom`, la
ampliación (2 = todo el doble de grande). Debe haber una cámara activa por escena; si no, se ve el mundo desde el
origen.

Las cámaras del juego llevan [CameraBackground.gd](../../scripts/CameraBackground.gd), que hace dos cosas:

<!-- fuente: scripts/CameraBackground.gd -->
```gdscript
func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(backgroundColor, 1.0)) # el alfa de la cámara no se usa en pantalla
	zoomBase = zoom
	get_viewport().size_changed.connect(_ajustaZoom)
	_ajustaZoom()


func _ajustaZoom() -> void:
	var altoBase := float(ProjectSettings.get_setting("display/window/size/viewport_height"))
	zoom = zoomBase * (get_viewport().get_visible_rect().size.y / altoBase)
```

- `set_default_clear_color` fija el color con que se "borra" la pantalla antes de dibujar: el fondo donde no hay nada.
- Se conecta a la señal `size_changed` del viewport para reajustar el zoom si cambia el tamaño. Así la cámara siempre
  enseña la misma **altura de mundo**, aunque la imagen se dibuje a otra resolución (ver "Escala de resolución" al
  final).
- `ProjectSettings.get_setting(...)` lee un ajuste de `project.godot` desde el código.

El zoom base lo calcula el generador de la escena a partir del tamaño ortográfico de la cámara de Unity (la mitad de
la altura visible, en unidades): `zoom = 720 / (2 × tamaño × 16)`. La cámara de `Main` tiene zoom 2,5, que corresponde
a un tamaño de 9: se ven 18 unidades de alto, es decir, 9 celdas de 32 px ampliadas a 80 px.

## Interfaz: `CanvasLayer` y `Control`

Lo que dibuja un `Node2D` está **en el mundo**: si la cámara se mueve, se mueve con él. Para la interfaz (el número
de nivel, el contador de demonios, la ayuda de teclas) queremos lo contrario: que se quede fija en la pantalla. Para
eso existe **`CanvasLayer`**: una capa de dibujo independiente, con su propia transformación, que no sigue a la cámara.
Su propiedad `layer` decide qué capa va delante.

Dentro se ponen nodos **`Control`** (`Label`, `TextureRect`, `Button`, contenedores...), los nodos de interfaz de
Godot. Se colocan con **anclas** (*anchors*: a qué parte del padre se pegan, de 0 a 1) y **márgenes** (*offsets*:
cuántos píxeles desde ese punto). Un `Label` anclado abajo a la derecha se queda abajo a la derecha aunque la pantalla
cambie de proporción.

`Main` tiene dos: `InGameCanvas` (nivel, demonios, temporizador del arcade) y `KeyControlCanvas` (la ayuda de teclas).

### Escalar la interfaz como en Unity

Los tamaños de la interfaz del original están en unidades de un `CanvasScaler` de Unity con una resolución de
referencia (800 × 600). [CanvasScaler.gd](../../scripts/CanvasScaler.gd) es un `Control` raíz que escala todo su
contenido para que esas unidades se vean igual:

<!-- fuente: scripts/CanvasScaler.gd -->
```gdscript
	if uiScaleMode == ScaleMode.ScaleWithScreenSize:
		escala = base.x / referenceResolution.x
	else:
		# píxeles reales por píxel base del stretch
		var real := get_viewport().get_final_transform().get_scale().x
		escala = scaleFactor / real if real > 0 else scaleFactor
	position = Vector2.ZERO
	scale = Vector2.ONE * escala
	size = base / escala
```

Con 1332 px de ancho y 800 de referencia, la escala es 1,665: un texto de tamaño 30 en Unity se ve como uno de 50. En
un proyecto nuevo diseñarías la interfaz directamente al tamaño de la ventana (1332 × 720) y el `stretch` del proyecto
haría el resto.

`mouse_filter = MOUSE_FILTER_IGNORE` evita que este `Control` que cubre toda la pantalla se "trague" los clics.

### Textos en el mundo

Algunos textos están **en el mundo**, no en la interfaz: los números del selector de niveles, "¡Nivel completado!",
las opciones del título. En Unity eran `TextMesh`, un texto con transformación 3D. El port los construye como un
`Node2D` (con la escala de Unity), un hijo `TextMesh` y dentro un `Label`. Por eso verás rutas como
`get_node("TextMesh/Label")` ([LevelManager.gd:975](../../scripts/LevelManager.gd#L975)) y la utilidad
[TextMeshUnity.gd](../../scripts/TextMeshUnity.gd) para cambiar su texto o su color.

## Un menú con teclado: máquina de estados

Los menús se manejan con flechas y Enter (y con ratón). [MenuItemRoll.gd](../../scripts/MenuItemRoll.gd) es una
**máquina de estados** sobre `GameManager.currentMenuItem`: cada opción es un estado, arriba y abajo pasan a otro, y
Enter ejecuta su acción. El `match` hace de tabla:

<!-- fuente: scripts/MenuItemRoll.gd -->
```gdscript
			GameManager.MenuItem.SelectLevel:
				if GameManager.currentGameState == GameManager.GameState.InTitle:
					if downMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.ArcadeMode
					elif upMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.currentMenuItem = GameManager.MenuItem.StartAtLevel
					elif accessMenuAction:
						AudioManager.PlayMenuClip()
						GameManager.arcadeMode = false
						GameManager.currentGameState = GameManager.GameState.InLevelSelector
						CurtainsManager.instance.closeCurtains(CurtainsManager.defaultCurtainsSpeed)
						CargarEscena("Main", 1.0)
```

Lee cómo se entra en el selector de niveles: sonido, se fija el estado al que se va (`InLevelSelector`), se cierra el
telón y, un segundo después, se carga `Main`. `Main` leerá ese estado al arrancar y colocará la cámara en el selector
(capítulo [3](03-arquitectura.md)).

El menú es **circular** (de la última opción se pasa a la primera) y salta las opciones que no existen: en la versión
Lite el editor de niveles está oculto y "Modo arcade" baja directamente a "Opciones"
([MenuItemRoll.gd:85](../../scripts/MenuItemRoll.gd#L85)).

> **Alternativa en Godot.** Los `Control` de Godot traen navegación con teclado y mando de serie: los `Button`
> reciben el foco, las flechas lo mueven (`focus_neighbor_*`) y Enter emite `pressed`. Para un menú nuevo es lo más
> rápido. El port no lo usa porque las opciones del original son textos en el mundo, no botones de interfaz.

### Que se note qué está seleccionado

La opción activa **late**: crece y encoge sin parar. [MenuItemPCBehaviour.gd](../../scripts/MenuItemPCBehaviour.gd):

<!-- fuente: scripts/MenuItemPCBehaviour.gd -->
```gdscript
func _process(delta: float) -> void:
	if menuItem == GameManager.currentMenuItem:
		nowSize = transform.scale.x
		if growing == true:
			if nowSize < maxSize:
				transform.scale = transform.scale + Vector2(speed, speed) * delta
			else:
				growing = false
		else:
			if nowSize > minSize:
				transform.scale = transform.scale - Vector2(speed, speed) * delta
			else:
				growing = true
	else:
		transform.scale = Vector2(minSize, minSize)
```

Cada opción tiene este script con su `menuItem`. Si es la seleccionada, anima su escala entre `minSize` y
`maxSize`; si no, vuelve al tamaño normal. No hace falta que el menú avise a las opciones: cada una mira el estado
global. Es una forma sencilla de **feedback**, y junto al clic de sonido hace que el menú se sienta vivo.

(Aquí `transform` es una variable del script que guarda el `Node2D` padre; no confundir con la propiedad `transform`
de los nodos 2D.)

### Los clics del ratón

Las opciones también responden al ratón con los `BoxCollider2DRaton` del capítulo [5](05-entrada.md), que llaman a
`OnMouseDown` en scripts como [BotonCargarEscena.gd](../../scripts/BotonCargarEscena.gd) o
[LanguageSelectionListener.gd](../../scripts/LanguageSelectionListener.gd).

## El telón

Las transiciones entre pantallas usan un **telón**: dos cortinas que se cierran desde los lados, se cambia lo que hay
detrás y se abren. Hay cinco pares de cortinas distintos con catrinas, y cada transición elige uno al azar. Lo
gestiona [CurtainsManager.gd](../../scripts/CurtainsManager.gd):

<!-- fuente: scripts/CurtainsManager.gd -->
```gdscript
	# Al cerrar las cortinas elegimos un índice de cortina aleatorio; se usará también al abrirlas
	var index := randi_range(0, curtainPairsCount() - 1) # Random.Range(0, n) con enteros excluye n
	# Se guarda en GameManager (estático) para que openCurtainsCR use el mismo par tras cargar la escena
	GameManager.curtainIndex = index
	# Reproducimos el sonido de cierre
	AudioManager.PlayCloseCurtainClip()
	# Cerramos las cortinas: cada frame se mueven stepX * Time.deltaTime hasta llegar a la posición cerrada
	var positionAX := curtainAOpenX
	var positionBX := curtainBOpenX
	while positionAX <= curtainAClosedX and positionBX >= curtainBClosedX:
		if not _parValido(index):
			return
		_coloca(curtainA[index], positionAX)
		_coloca(curtainB[index], positionBX)
		await get_tree().process_frame
		positionAX = positionAX + stepX * get_process_delta_time()
		positionBX = positionBX - stepX * get_process_delta_time()
```

Fíjate en el truco para que cerrar y abrir usen **las mismas cortinas** aunque entre medias se cambie de escena: el
índice se guarda en una variable estática de `GameManager`, que sobrevive al cambio. Las cortinas se colocan
respecto a la cámara (`initialize`), así funcionan en cualquier escena y en cualquier zona de `Main`.

Las transiciones cubren cambios bruscos (la cámara salta del selector al nivel) y dan ritmo: el jugador sabe que
"empieza algo nuevo". La función [`enterLevelCurtains`](../../scripts/LevelManager.gd#L1063) del capítulo
[4](04-tiempo-y-bucle.md) es el ejemplo completo: ocultar la interfaz, cerrar, cambiar, abrir, mostrar.

## Idiomas: un diccionario de claves

Ningún texto visible está escrito en el código: todos salen de ficheros de texto, uno por idioma, en
[assets/Resources/I18n/](../../assets/Resources/I18n/). El formato es `clave=valor`:

<!-- fuente: assets/Resources/I18n/es.txt -->
```
Main.InGameCanvas.LevelText.text.level=Nivel: 
Main.InGameCanvas.DemonsText.text.daemons=Daemons: 
Main.LevelEditor.LevelSavedText.text=¡Nivel guardado!
```

[I18n.gd](../../scripts/I18n/I18n.gd) carga el fichero del idioma elegido en un diccionario estático, `I18n.Fields`, y
el código pide los textos por su clave:

<!-- fuente: scripts/LevelManager.gd -->
```gdscript
	levelText.text = I18n.Fields["Main.InGameCanvas.LevelText.text.level"] + str(nivel) #"Nivel: "+ nivel
```

El idioma es el guardado en las preferencias o, si no hay, el del sistema (`OS.get_locale_language()`), y si no hay
fichero para ese idioma, inglés. La carga ocurre en `_static_init`, una función que Godot llama **una vez** cuando se
usa la clase por primera vez: así los textos están listos antes de que nadie los pida.

Los textos de interfaz estáticos llevan un nodo hijo [UITextI18n.gd](../../scripts/UITextI18n.gd) con su clave, que
copia el texto en el `Label`. Al cambiar de idioma, se recarga el diccionario y se vuelve al título: todos los textos
se regeneran.

> **En Godot nativo** existe un sistema de traducción integrado: ficheros CSV o `.po` con las traducciones,
> `TranslationServer.set_locale("es")` y la función `tr("CLAVE")`. Los `Label` traducen solos su texto si es una
> clave. Para un proyecto nuevo, usa ese. El port mantiene el formato del original para compartir los ficheros.

## La ayuda de teclas

Con Espacio aparece un panel con las teclas de la pantalla actual. [UIManager.gd](../../scripts/UIManager.gd) decide
qué filas mostrar según el estado, y solo toca la interfaz **cuando algo cambia**:

<!-- fuente: scripts/UIManager.gd -->
```gdscript
	if ayudaTecladoAplicada and GameManager.showPCControls == ultimoShowPCControls \
			and GameManager.currentGameState == ultimoEstado and godGokuDisponible == ultimoGodGokuDisponible:
		return
```

Cambiar `visible` cada fotograma no es caro, pero el patrón "recuerda lo último que aplicaste y no hagas nada si no ha
cambiado" es útil en cualquier interfaz que se actualiza en `_process`.

## Escala de resolución

En Opciones se puede bajar la resolución interna a 0,75, 0,5 o 0,375 de la del monitor, para ordenadores lentos.
[ResolutionSettings.gd](../../scripts/ResolutionSettings.gd) cambia el modo de escalado de la ventana:

<!-- fuente: scripts/ResolutionSettings.gd -->
```gdscript
	if IndiceActual == 0:
		ventana.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		ventana.content_scale_size = base
		ventana.content_scale_factor = 1.0
		return
	var imagen := TamanoDeImagen(Vector2i(Ancho(), Alto()), float(base.x) / base.y)
	ventana.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	ventana.content_scale_size = imagen
	ventana.content_scale_factor = 1.0
```

- **`CANVAS_ITEMS`** (el modo del proyecto): se dibuja a la resolución real de la pantalla, escalando cada elemento.
  Nítido.
- **`VIEWPORT`**: se dibuja a una resolución pequeña (`content_scale_size`) y la imagen final se amplía. Más rápido,
  más borroso.

Al cambiar la resolución interna cambia también el tamaño del área visible, y por eso la cámara (`_ajustaZoom`) y el
`CanvasScaler` (`_ajusta`) escuchan `size_changed`: para seguir mostrando lo mismo.

`TamanoDeImagen` calcula el rectángulo más grande con proporción 1,85:1 que cabe en la pantalla. En una pantalla 16:9
sobran franjas arriba y abajo: las **bandas negras** (*letterbox*), que mantienen la composición del juego en
cualquier monitor.

## Pruébalo tú

1. En [MenuItemPCBehaviour.gd](../../scripts/MenuItemPCBehaviour.gd) o en el inspector de una opción del título,
   duplica `growFactor`: el latido se vuelve exagerado. ¿Dónde está el punto en que llama la atención sin molestar?
2. En [es.txt](../../assets/Resources/I18n/es.txt), cambia el valor de `Main.InGameCanvas.LevelText.text.level` por
   `Pantalla: ` y juega en castellano. Cambia el valor, no añadas otra línea con la misma clave: `I18n` avisa de las
   claves repetidas y se queda con la primera.
3. Ejecuta `godot --headless --path . --script res://tests/test_i18n.gd`: comprueba que los cinco idiomas tienen las
   mismas claves. Es la prueba que te salvará cuando añadas un texto y olvides traducirlo.

## Resumen

- La cámara decide qué se ve; su zoom se ajusta para mostrar siempre la misma altura de mundo.
- `CanvasLayer` + `Control` para interfaz fija; `Node2D` + `Label` para texto en el mundo.
- Un menú es una máquina de estados sobre la opción seleccionada; cada opción anima su propio latido.
- El telón oculta los cambios bruscos; el índice de cortina sobrevive en una variable estática.
- Los textos salen de ficheros por idioma; el código solo conoce claves.
- `CONTENT_SCALE_MODE_VIEWPORT` dibuja a menos resolución y amplía.

Siguiente: [11. Persistencia](11-persistencia.md).
