# 5. Entrada

> **Lo que aprenderás:**
> - El *Input Map*: acciones con nombre en lugar de teclas concretas.
> - La diferencia entre "está pulsada" y "se acaba de pulsar".
> - Cómo centralizar la lectura de teclas en un solo nodo y filtrarla por estado del juego.
> - Ejes analógicos con suavizado, zona muerta y mando.
> - Cómo saber qué objeto del mundo está bajo el ratón al hacer clic.
>
> **Ficheros:** [project.godot](../../project.godot) (sección `[input]`),
> [GameInputManager.gd](../../scripts/GameInputManager.gd), [UnityInput.gd](../../scripts/UnityInput.gd),
> [BoxCollider2DRaton.gd](../../scripts/BoxCollider2DRaton.gd), [MenuItemRoll.gd](../../scripts/MenuItemRoll.gd)

## El Input Map

En Godot no se pregunta "¿está pulsada la tecla R?", sino "¿está pulsada la **acción** `R`?". Una acción es un
nombre al que se asignan uno o varios eventos: teclas, botones del ratón o del mando. Se configuran en
*Proyecto → Configuración → Mapa de entrada* y se guardan en la sección `[input]` de `project.godot`.

Ventajas: cambiar una tecla no obliga a tocar código, y una misma acción puede responder a teclado y mando. Por
ejemplo, `Fire1` es el Ctrl izquierdo **o** el botón 0 del mando (A en un mando de Xbox).

Este proyecto nombra las acciones como los `KeyCode` de Unity (`LeftArrow`, `Return`, `R`, `C`...), para que la
traducción del código sea mecánica: `Input.GetKeyDown(KeyCode.R)` pasa a ser `Input.is_action_just_pressed("R")`.
En un proyecto nuevo es mejor nombrarlas por lo que hacen (`reiniciar`, `cambiar_personaje`): si mañana reinicias
con otra tecla, el nombre sigue siendo verdad.

Las tres preguntas básicas:

| Función | Devuelve `true`... | Uso típico |
|---|---|---|
| `Input.is_action_pressed("X")` | mientras se mantiene pulsada | Moverse |
| `Input.is_action_just_pressed("X")` | solo en el fotograma en que se pulsa | Saltar, aceptar, reiniciar |
| `Input.is_action_just_released("X")` | solo en el fotograma en que se suelta | Cargar un disparo |

## Un solo sitio que lee las teclas

Si cada script leyera el teclado por su cuenta, sería difícil saber qué tecla hace qué en cada pantalla. El juego
lo centraliza en [GameInputManager.gd](../../scripts/GameInputManager.gd), un nodo de `Main` que cada fotograma
traduce las teclas en **intenciones** (`keyRight`, `keyReload`, `keychangePlayer`...) según la pantalla:

<!-- fuente: scripts/GameInputManager.gd -->
```gdscript
func ProcessInputs() -> void:
	if GameManager.currentGameState == GameManager.GameState.InGame:
		keyRight = keyRight or Input.is_action_pressed("RightArrow")
		keyLeft = keyLeft or Input.is_action_pressed("LeftArrow")
		keyUp = keyUp or Input.is_action_pressed("UpArrow")
		keyDown = keyDown or Input.is_action_pressed("DownArrow")
		#activamos nivel siguiente y anterior solo en debugmode
		if GameManager.debugMode == true:
			keyNext = keyNext or Input.is_action_just_pressed("X")
			keyPrev = keyPrev or Input.is_action_just_pressed("Z")
		keyReload = keyReload or Input.is_action_just_pressed("R")
		keyExit = keyExit or Input.is_action_just_pressed("Q")
		keychangePlayer = keychangePlayer or Input.is_action_just_pressed("C")
```

Fíjate en dos cosas:

- Las flechas usan `is_action_pressed` (mantener = seguir andando) y las acciones de un golpe, `is_action_just_pressed`.
- `keyRight = keyRight or ...`: el valor se **acumula** hasta que se borra tras un paso de física (lo vimos en el
  capítulo [4](04-tiempo-y-bucle.md)).

Los demás scripts no tocan el teclado: leen `GameInputManager.instance.keyRight`. El personaje, por ejemplo, guarda
la referencia en `input` y pregunta `if input.keyRight:` ([PlayerMovementCR.gd:566](../../scripts/PlayerMovementCR.gd#L566)).

### Un combo de teclas

El huevo de pascua GodGoku se lanza con **abajo + arriba + C** a la vez, o con **G** en modo arcade o depuración:

<!-- fuente: scripts/GameInputManager.gd -->
```gdscript
		if GameManager.arcadeMode or GameManager.debugMode:
			keyComboGodGoku = keyComboGodGoku or Input.is_action_just_pressed("G")
		if not GameManager.arcadeMode:
			keyComboGodGoku = keyComboGodGoku or (keyDown and keyUp and keychangePlayer)
```

Un combo es simplemente una condición sobre varias intenciones a la vez. En el arcade se desactiva para que la C no
lance también la guadaña.

> **Diseño.** Separar "qué tecla" de "qué intención" es la base para añadir mandos, reasignar teclas o controles
> táctiles. El juego original tenía botones táctiles para móvil que escribían en las mismas banderas; el port, que es
> solo de PC, no los trae, pero no tendría que tocar el personaje para añadirlos.

## Ejes analógicos: `UnityInput`

Los menús se manejan también con el stick del mando y con WASD. Para eso el original usaba los **ejes virtuales** de
Unity (`Input.GetAxis("Vertical")`), que devuelven un número entre −1 y 1 con suavizado. Godot tiene
`Input.get_axis("izquierda", "derecha")`, pero sin suavizado. El autoload [UnityInput.gd](../../scripts/UnityInput.gd)
reproduce el comportamiento de Unity:

<!-- fuente: scripts/UnityInput.gd -->
```gdscript
func _actualizar(delta: float) -> void:
	for eje: String in EJES:
		var objetivo: float = _objetivo_teclado(eje)
		var valor: float = _teclado[eje]
		if objetivo != 0.0:
			# snap: al pulsar la dirección contraria se salta a 0 antes de cambiar de sentido
			if valor != 0.0 and signf(valor) != signf(objetivo):
				valor = 0.0
			valor = move_toward(valor, objetivo, SENSIBILIDAD_TECLADO * delta)
		else:
			valor = move_toward(valor, 0.0, GRAVEDAD_TECLADO * delta)
		_teclado[eje] = valor
```

- **Sensibilidad** (3 por segundo): al pulsar, el valor sube de 0 a 1 en un tercio de segundo.
- **Gravedad** (3 por segundo): al soltar, vuelve a 0 a la misma velocidad.
- **Snap**: si cambias de dirección, salta a 0 en vez de pasar despacio por el centro.
- `move_toward(a, b, paso)` acerca `a` a `b` como mucho `paso`. Es la función estrella para suavizados lineales.

El valor del teclado se compara con el del stick y gana el de **mayor valor absoluto**. El stick tiene una **zona
muerta** de 0,19: por debajo, se considera 0. Sin zona muerta, un mando un poco gastado movería el menú solo:

<!-- fuente: scripts/UnityInput.gd -->
```gdscript
func filtrar_mando(nombre: String, crudo: float) -> float:
	var v := -crudo if EJES[nombre]["invertir"] else crudo
	return 0.0 if absf(v) < MUERTA_MANDO else v
```

El eje vertical se invierte porque en Godot el stick hacia arriba da negativo (Y hacia abajo) y en Unity, positivo.

El menú usa el eje como si fuera una tecla, con un umbral de 0,5 y un tiempo mínimo entre acciones:

<!-- fuente: scripts/MenuItemRoll.gd -->
```gdscript
	if GameManager.time > initialtime + waitingSecondsInMenuMovement:
		var downMenuAction := Input.is_action_just_pressed("DownArrow") or _eje("Vertical") < -inputAxisThreshold
		var upMenuAction := Input.is_action_just_pressed("UpArrow") or _eje("Vertical") > inputAxisThreshold
```

`waitingSecondsInMenuMovement` es 0,25 s: si mantienes el stick hacia abajo, la selección baja cuatro opciones por
segundo en vez de una por fotograma. Esto es *game feel* puro: sin ese retardo, el menú sería inmanejable con el
mando.

## El ratón: ¿qué hay bajo el puntero?

Los menús y el editor de niveles también responden a clics. En Unity, un objeto con `BoxCollider2D` recibe
`OnMouseDown` cuando le haces clic. Godot no tiene eso para objetos del mundo 2D (sí para la interfaz con `Control`,
o con `Area2D.input_event`), así que el port lo implementa en [BoxCollider2DRaton.gd](../../scripts/BoxCollider2DRaton.gd),
un `Area2D` que:

1. recibe todos los clics en `_input`;
2. busca, entre todos los colliders del grupo, los activos que contienen el punto;
3. elige el **más cercano a la cámara** (menor `profundidad`, la Z del original);
4. llama a `OnMouseDown` en sus nodos hermanos.

<!-- fuente: scripts/BoxCollider2DRaton.gd -->
```gdscript
static func colliderBajoElPunto(arbol: SceneTree, punto: Vector2) -> BoxCollider2DRaton:
	var mejor: BoxCollider2DRaton = null
	for n in arbol.get_nodes_in_group(GRUPO):
		var c := n as BoxCollider2DRaton
		if c == null or not c.activo() or not c.contienePuntoDePantalla(punto):
			continue
		if mejor == null or c.profundidad < mejor.profundidad:
			mejor = c
	return mejor
```

¿Cómo se sabe si un punto de la **pantalla** cae dentro de un rectángulo del **mundo**? Deshaciendo las
transformaciones: primero la de la cámara (`get_canvas_transform().affine_inverse()`), luego la del propio collider.
Así el punto queda en coordenadas locales del rectángulo y basta comparar con la mitad de su tamaño:

<!-- fuente: scripts/BoxCollider2DRaton.gd -->
```gdscript
	var mundo := get_viewport().get_canvas_transform().affine_inverse() * punto
# ...
		var local := forma.global_transform.affine_inverse() * mundo
		var mitad: Vector2 = (forma.shape as RectangleShape2D).size / 2.0
		if absf(local.x) <= mitad.x and absf(local.y) <= mitad.y:
			return true
```

Una **transformación** (`Transform2D`) es la combinación de posición, rotación y escala de un nodo. Multiplicar un
punto por ella pasa de coordenadas locales a globales; por su inversa (`affine_inverse()`), al revés. Es la misma
idea que `to_local`/`to_global` de `Node2D`, y una herramienta que usarás mucho.

Un detalle de fidelidad: el ratón está **capturado** (oculto y bloqueado) en todo el juego salvo en el editor de
niveles ([CursorVisibility.gd](../../scripts/CursorVisibility.gd)). Unity, con el cursor bloqueado, toma el clic en
el centro de la pantalla, y el port hace lo mismo (`puntoDelRaton`). Por eso, en Opciones, un clic en cualquier sitio
cambia la resolución: es la opción que queda en el centro.

## Pruébalo tú

1. En *Proyecto → Configuración → Mapa de entrada*, añade la tecla `W` a la acción `UpArrow`. Ahora puedes subir
   escaleras con W. ¿Qué otras acciones tendrías que cambiar para jugar con WASD?
2. En [UnityInput.gd](../../scripts/UnityInput.gd), baja `SENSIBILIDAD_TECLADO` a `1.0` y prueba los menús con
   WASD: tardan medio segundo en reaccionar, el tiempo que necesita el eje para llegar al umbral de 0,5 (con 3 eran
   0,17 s). Vuelve a dejarlo y ejecuta `godot --headless --path . --script res://tests/test_ejes.gd`: la prueba de
   los ejes también te habría avisado.
3. Ejecuta la prueba de entrada: `godot --headless --path . --script res://tests/test_entrada.gd`.

## Resumen

- Las acciones del Input Map separan el código de las teclas físicas.
- `is_action_pressed` para mantener, `is_action_just_pressed` para un golpe.
- `GameInputManager` traduce teclas en intenciones según el estado del juego; el resto del código lee intenciones.
- Los ejes suavizados usan sensibilidad, gravedad, snap y zona muerta.
- Para saber qué hay bajo el ratón, se pasa el punto de pantalla a coordenadas locales con transformaciones inversas.

Siguiente: [6. Niveles](06-niveles.md).
