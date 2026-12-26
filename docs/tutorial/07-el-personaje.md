# 7. El personaje

> **Lo que aprenderás:**
> - A diseñar un movimiento por celdas: estados, intenciones y restricciones.
> - A "ver" el entorno con **rayos** de física (`intersect_ray`) y consultando la rejilla.
> - Gravedad de puzle: caer celda a celda, con una pequeña espera antes.
> - Interacciones: empujar, romper, golpear, cruzar puertas.
> - Pasar el control a otro personaje con una animación.
> - Una máquina de estados de animación escrita como datos.
>
> **Ficheros:** [PlayerMovementCR.gd](../../scripts/PlayerMovementCR.gd), [Player.tscn](../../scenes/prefabs/Player.tscn),
> [DoorBehaviour.gd](../../scripts/DoorBehaviour.gd), [ColorController.gd](../../scripts/ColorController.gd)

## La idea: un personaje que piensa en celdas

En un plataformas "de acción", el personaje tiene velocidad, aceleración y salto, y se mueve con
`CharacterBody2D.move_and_slide()`, que resuelve las colisiones. En un **juego de puzles por celdas** eso estorba: no
quieres que el personaje se quede a medias entre dos casillas ni que resbale. Muerte funciona así:

- Siempre está **quieta en una celda** o **en mitad de un paso** hacia la celda vecina.
- Un paso mide una celda (2 unidades) y se hace a 10 unidades por segundo (0,2 s por celda).
- Solo se decide qué hacer **cuando está quieta**. Durante el paso no hay vuelta atrás.
- No hay salto. Si no hay nada debajo, cae una celda; y otra; y otra.

Por eso no usa física para moverse: cambia su posición a mano y usa la física solo para **mirar alrededor**.

## El fotograma del personaje

Cada fotograma, [`_process`](../../scripts/PlayerMovementCR.gd#L101) hace lo mismo en el mismo orden:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
func _process(_delta: float) -> void:
	if not _startHecho:
		Start()
	_fotograma.emit()
	_compruebaPuertas()
	# Comprobamos el entorno para determinar el estado
	ProcessLevelChange()
	ProcessPlayerChange()
	PhysicsCheck()
	if ProcessMovement():
		# En este punto conocemos el estado de la física y del movimiento:
		# podemos elegir la animación adecuada
		ProcessAnimation()
	_evaluaAnimator()
```

1. **¿Está delante de una puerta?** (`_compruebaPuertas`)
2. **Teclas de nivel**: reiniciar, salir, nivel siguiente/anterior, GodGoku (`ProcessLevelChange`).
3. **Cambio de personaje**: lanzar la guadaña (`ProcessPlayerChange`).
4. **Mirar alrededor** (`PhysicsCheck`).
5. **Decidir y moverse** (`ProcessMovement`).
6. **Elegir animación** (`ProcessAnimation` y `_evaluaAnimator`).

Es un patrón muy reutilizable: **percibir → decidir → actuar → mostrar**. Si separas así tu código, cada parte se
entiende y se prueba por separado.

Hay **dos** personajes en `Main`, `Player` y `CoPlayer`, con el mismo script. Cada uno tiene un `playerControlID` y
solo responde a las teclas el que coincide con `GameManager.playerControlID`.

## Percibir 1: rayos de física

Un **rayo** (*raycast*) es una consulta: "si trazo una línea desde aquí hasta allí, ¿con qué choca primero?". En Godot
se hace con el **espacio de física directo** del mundo:

```gdscript
# Ejemplo genérico, no del proyecto
var espacio := get_world_2d().direct_space_state
var consulta := PhysicsRayQueryParameters2D.create(desde, hasta, mascara)
var choque := espacio.intersect_ray(consulta)   # {} si no choca; si choca: collider, position, normal, rid...
```

(Para rayos fijos que se repiten cada fotograma también existe el nodo `RayCast2D`, más cómodo en el editor.)

Muerte lanza rayos muy cortos (0,2 unidades) justo por fuera de su cuerpo, hacia abajo, arriba y los lados, para
saber qué tiene pegado. El origen queda 0,1 unidades por fuera para no chocar consigo misma:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
	var raycastDetectionSize := 0.2 # Longitud de cada rayo
	var raycastDownDetectionOffset := 0.1
	var raycastUpDetectionOffset := 2.1
	var raycastSideDetectionOffset := 1.1
```

La consulta se prepara una sola vez y se reutiliza ([PlayerMovementCR.gd:1049](../../scripts/PlayerMovementCR.gd#L1049)).
Dos opciones importantes, que se fijan en `_ready`:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
	_consultaRayo.collide_with_areas = true # Physics2D.queriesHitTriggers del proyecto
	_consultaRayo.collide_with_bodies = true
	_consultaRayo.hit_from_inside = true # Physics2D.queriesStartInColliders del proyecto
```

- `collide_with_areas`: los rayos ven también los `Area2D` (las rocas son áreas).
- `hit_from_inside`: si el rayo empieza dentro de un collider, cuenta como choque.

### Un rayo que devuelve todo lo que toca

`intersect_ray` devuelve solo el **primer** choque. Pero hacia abajo Muerte necesita saber si hay roca, terreno,
enemigo **o** el otro personaje, cada cosa en su capa. En vez de cuatro rayos, el port lanza uno con todas las capas y
repite la consulta **excluyendo** lo ya encontrado, hasta que no choca con nada más:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
	var excluidos: Array[RID] = [propioCollider.get_rid()]
	var impactos: Array = []
	while impactos.size() < MAX_IMPACTOS:
		_consultaRayo.exclude = excluidos
		var hit := _espacio.intersect_ray(_consultaRayo)
		if hit.is_empty():
			break
		impactos.append({"collider": hit["collider"], "distance": _distancia(desde, hit["position"])})
		excluidos.append(hit["rid"])
	return impactos
```

Luego `ImpactoMasCercano(impactos, rocksLayer)` filtra por capa con una operación de bits:
`mask & collider.collision_layer != 0` significa "el collider está en alguna de las capas de la máscara"
([PlayerMovementCR.gd:1085](../../scripts/PlayerMovementCR.gd#L1085)).

Un detalle fino: el collider propio se excluye desde el principio. ¿Por qué podría el rayo chocar con uno mismo si
sale de fuera del cuerpo? Porque el personaje mueve su posición en `_process`, pero el mundo físico no ve la nueva
posición hasta el siguiente paso de física. Subiendo una escalera, el cuerpo "físico" se quedaba atrás, el rayo de
abajo empezaba dentro de él y Muerte creía estar pisando suelo. El comentario de
[PlayerMovementCR.gd:1034](../../scripts/PlayerMovementCR.gd#L1034) lo cuenta. Es un ejemplo perfecto de por qué
mezclar movimiento manual y física requiere cuidado.

## Percibir 2: preguntar a la rejilla

Las plataformas y escaleras son tiles: no hace falta un rayo, basta preguntar al `TileMapLayer` si hay algo en una
celda. Se consulta la celda de la derecha, la de la izquierda, la de debajo de los pies y la de encima de la cabeza:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
static func HasTile(tilemap: TileMapLayer, posicionUnity: Vector2) -> bool:
	var local := tilemap.to_local(_aGodot(posicionUnity))
	var tam := Vector2(tilemap.tile_set.tile_size)
	var celdaUnity := Vector2i(floori(local.x / tam.x), floori(-local.y / tam.y))
	return tilemap.get_cell_source_id(Vector2i(celdaUnity.x, -celdaUnity.y - 1)) != -1
```

`to_local` pasa una posición global a coordenadas de la capa, dividir por el tamaño del tile da la celda, y
`get_cell_source_id` devuelve −1 si está vacía. `floori` redondea hacia abajo también con negativos (−0,5 → −1),
que es lo que hace falta para que el borde entre dos celdas caiga en la correcta.

El resultado de percibir es un puñado de **banderas**: `downNearWall`, `rightNearRock`, `isOnLadder`,
`upNearDemon`... ([PlayerMovementCR.gd:272](../../scripts/PlayerMovementCR.gd#L272)). Toda la decisión posterior se
toma solo con ellas.

## Decidir: intenciones y restricciones

[`ProcessMovement`](../../scripts/PlayerMovementCR.gd#L546) separa **lo que el jugador quiere** (`wantMoveTo*`) de
**lo que se puede** (`canMoveTo*`, `canFall`):

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
	var isGroundedOrOnLadder := downNearTerrain or downNearRock or downNearDemon or downNearWall or isOverLadder or downNearPlayer or isOnLadder

	# Solo atendemos a los controles si este personaje tiene el control y además está en un sitio sólido para moverse
	if playerControlID == GameManager.GetPlayerControlID() and isGroundedOrOnLadder:
		if input.keyRight: wantMoveToRight = true
		if input.keyLeft: wantMoveToLeft = true
		if input.keyUp: wantMoveToUp = true
		if input.keyDown: wantMoveToDown = true

	# Aquí usamos lo detectado en PhysicsCheck para ver qué can* pasan a false
	if downNearWall or downNearTerrain or downNearRock or downNearDemon or downNearPlayer:
		canMoveToDown = false
		canFall = false
	if upNearWall or upNearDemon or upNearRock or upNearPlayer or upNearTerrain: canMoveToUp = false
	if not isOnLadder: canMoveToUp = false # Solo vamos a permitir que suba cuando esté en una escalera
	if isOnLadder or isOverLadder: canFall = false # Si estoy en una escalera no voy a caer
	if canFall: # Si puede caer no se puede mover ni a derecha ni a izquierda
		canMoveToRight = false
		canMoveToLeft = false
```

Leído en castellano, son las **reglas del juego**:

- Solo obedeces si tienes el control y estás apoyado o en una escalera (no hay control en el aire).
- Algo sólido debajo te impide bajar y caer. Algo encima te impide subir.
- Solo se sube por escaleras, y en una escalera no se cae.
- Si vas a caer, no puedes andar.

Escribir las reglas como banderas booleanas hace que añadir una nueva sea añadir una línea. Esto es diseño de juego
convertido directamente en código.

### Los estados del movimiento

El personaje tiene un pequeño conjunto de estados, guardados también como banderas:

```mermaid
stateDiagram-v2
    [*] --> Quieto
    Quieto --> AndandoDerecha: quiere derecha y puede
    Quieto --> AndandoIzquierda: quiere izquierda y puede
    Quieto --> Subiendo: quiere arriba, en escalera
    Quieto --> Bajando: quiere abajo y puede
    Quieto --> Cayendo: nada debajo
    Quieto --> PausaTrasRoca: golpea una roca
    AndandoDerecha --> Quieto: llega a la celda
    AndandoIzquierda --> Quieto: llega a la celda
    Subiendo --> Quieto: llega a la celda
    Bajando --> Quieto: llega a la celda
    Cayendo --> Quieto: llega a la celda
    PausaTrasRoca --> Quieto: 0,25 s
```

`isStill` es "Quieto"; `isMovingToRight`, `isFalling`, `isWaitingAfterHitRock`... son los demás. Al llegar a la celda
de destino el personaje vuelve a `isStill = true` y en el siguiente fotograma vuelve a decidir. Las posiciones de
destino se redondean a la celda con `_redondeaPar` ([PlayerMovementCR.gd:1128](../../scripts/PlayerMovementCR.gd#L1128)),
que imita el `Mathf.Round` de C#: redondea los empates (2,5) al par, a diferencia del `round` de Godot.

### Caer con un instante de gracia

Cuando el personaje se queda sin suelo, no cae en el acto: espera **0,1 s** (`waitingSecondsBeforeFalling`). Si en
ese tiempo aparece algo debajo (una roca que llega, por ejemplo), no cae. Las caídas siguientes se encadenan sin
espera (`waits` cuenta las celdas caídas seguidas):

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
			if canFall:
				isStill = false
				isFalling = true
				finalPositionY = _redondeaPar(initialPositionY - stepSize)
				if waits < 1:
					# Primera caída: espera waitingSecondsBeforeFalling antes de empezar a bajar
					initialTime = GameManager.time
					finalTime = initialTime + waitingSecondsBeforeFalling
				else:
					# Caídas seguidas: empieza a bajar en este mismo fotograma
					_ponPos(Vector2(_pos().x, _pos().y - incrementoEnY))
```

Es pariente del *coyote time* de los plataformas (un margen para saltar justo después de salir de un borde): un
pequeño colchón que hace que el juego se sienta justo y no tramposo.

### Girarse cuesta un momento

Si el personaje acaba de andar y das la vuelta, se gira y se bloquea 0,2 s antes de andar en la otra dirección.
Girarse estando parado, en cambio, es instantáneo:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
			if wantMoveToRight and not isMovingToLeft:
				if direction < 0:
					FlipCharacterDirection()
					if GameManager.time - lastTimeInLeftOrRightMovement < 0.5: # Si me he movido a izquierda o derecha hace menos de 0.5 segundos, espero en el giro
						blockMovement(waitingSecondsInDirectionChange)
```

El efecto: si acabas de andar y tocas la dirección contraria, Muerte se da la vuelta y se para un instante; si
sueltas la tecla en ese tiempo, te has **girado sin moverte**. Si llevaba un rato parada, girarse y dar el paso van
juntos. Ese pequeño freno evita pasarse de celda al ir y volver deprisa, algo que en un puzle castiga mucho. (Para
golpear no hace falta mirar antes: pulsar hacia una roca gira al personaje y golpea en el mismo fotograma.)

Girar el sprite es cambiar el signo de su escala X ([`FlipCharacterDirection`](../../scripts/PlayerMovementCR.gd#L820)).
Como el pivote está en el centro de los pies, el sprite gira sobre sí mismo.

## Actuar: la guadaña

Cuando el personaje quiere ir hacia un lado y allí hay algo, en lugar de andar **golpea**. Lo que pasa depende de
qué hay:

| Delante hay... | Efecto | El personaje... |
|---|---|---|
| Roca | La roca recibe `MoveToRight(1)`: se desliza una celda | Se queda 0,25 s parado |
| Terreno | El terreno recibe `Dissolve()`: explota y desaparece | Avanza a su celda |
| Demonio, santo, gárgola | Recibe `GoToHeavenOrHell(direction)` | Avanza a su celda |

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
					if rightNearTerrain and not isFalling:
						# El terreno no bloquea: se disuelve mientras avanzamos hacia su celda (finalPositionX ya calculado arriba)
						SetTrigger("Attack")
						if rigthTerrainToHit.has_method("Dissolve"): rigthTerrainToHit.call("Dissolve")
						isStill = false
						isMovingToRight = true
```

Fíjate en `has_method` + `call`: el personaje no sabe qué clase es el terreno, solo le pide "disuélvete si sabes".
Así los elementos del nivel se pueden cambiar sin tocar el personaje. (`rigthTerrainToHit`, con la errata, es el
nombre del original: el port lo conserva para poder comparar.)

`SetTrigger("Attack")` lanza la animación de ataque (lo vemos al final del capítulo).

### Copiar también los fallos del original

La roca se detecta con dos rayos por lado, uno a media altura y otro arriba, pero la roca **a golpear** solo la da el
central. Si una roca está más alta (por ejemplo, cayendo por el lado del personaje), solo la toca el rayo de arriba:
`rightNearRock` es `true` y `rigthRockToHit` es `null`. En el original de Unity eso da un `NullReferenceException`
justo después de lanzar el ataque y el sonido, y el error corta el resto del `Update` de ese fotograma.

El port reproduce **lo que se ve** (ataque y golpe, y nada más en ese fotograma) sin el error:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
						SetTrigger("Attack")
						AudioManager.PlayScytheVSRockHit()
						if rigthRockToHit == null:
							return false # el original da NullReferenceException (TryGetComponent sobre null) y corta su Update
```

Por eso `ProcessMovement` devuelve un `bool` y `_process` solo llama a `ProcessAnimation` si es `true`. En GDScript
un error en tiempo de ejecución también aborta la función, pero solo esa: quien la llamó sigue adelante. Imitar un
error "por accidente" daría un comportamiento distinto del de Unity y llenaría el registro de errores. En un juego
nuevo, lo natural sería comprobar el `null` antes y decidir qué hacer; en un port fiel, primero se averigua qué hacía
el original. La prueba `_rocaSoloArriba` de [test_rocas.gd](../../tests/test_rocas.gd) lo comprueba a los dos lados,
y además verifica que no sale ningún error capturándolos con un `Logger` (lo verás en el capítulo 15).

## Puertas

Una puerta es un `Sprite2D` con un `Area2D` hijo ([Door.tscn](../../scenes/prefabs/Door.tscn)). Las puertas van de
dos en dos: si pulsas arriba delante de una (y no hay escalera), apareces en la otra.

**¿Estoy delante de una puerta?** Se pregunta a las áreas de las puertas si solapan el cuerpo del personaje:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
func _compruebaPuertas() -> void:
	var enPuerta := false
	for door in get_tree().get_nodes_in_group("Door"):
		var trigger := door.get_node_or_null("Area2D") as Area2D
		if trigger != null and trigger.monitoring and trigger.overlaps_body(propioCollider):
			# OnTriggerStay2D: la guarda como puerta origen
			sourceDoor = door
			sourceDoorPosition = door.global_position
			enPuerta = true
	isOnDoor = enPuerta # sin solape: OnTriggerExit2D
```

¿Por qué no usar las señales `body_entered`/`body_exited`? Porque un `Area2D` tarda **dos** pasos de física en
enterarse de un cuerpo que se ha movido a mano, y Unity tarda uno. `overlaps_body` en cada fotograma da la respuesta
a tiempo. (Lo apunta [notas.md](../../.port/notas.md).)

**¿Está bloqueada la puerta de destino?** La puerta sí usa las señales para **contar** lo que tiene delante (rocas,
enemigos, el otro personaje). Si hay algo, `isBlocked` es `true` y suena un aviso en vez de cruzar
([DoorBehaviour.gd:37](../../scripts/DoorBehaviour.gd#L37)). Contar entradas y salidas, en vez de un sí/no, permite
que dos cosas a la vez delante de la puerta no la desbloqueen al irse solo una.

**Cruzar**: se busca la otra puerta del nivel entre las instancias que creó el `LevelManager`, se anima la puerta de
origen y se coloca al personaje en la de destino, con un bloqueo de 0,5 s ([PlayerMovementCR.gd:699](../../scripts/PlayerMovementCR.gd#L699)).

## Pasar el control: la guadaña voladora

En los niveles con co-jugador, la tecla C lanza la guadaña al otro personaje y le pasa el control:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
	if input.keychangePlayer and LevelManager.levelHasCoPlayer() and (playerControlID == GameManager.GetPlayerControlID()):
		# Quitamos el control a ambos personajes; lo recupera el destino cuando le llega la guadaña
		GameManager.setPlayerControlIDToNoControl()
		throwScythe()
```

1. **Nadie tiene el control** mientras la guadaña vuela: así no puedes mover a ninguno a medias.
2. La guadaña vuela girando hasta el otro (el bucle con `await` del capítulo [4](04-tiempo-y-bucle.md)).
3. Al llegar, el destino recibe `GetControl()`, que pone su `playerControlID` como el activo.

Es una transición de control **con feedback**: el jugador ve hacia dónde pasa el control. Un simple cambio instantáneo
funcionaría, pero se entendería peor.

La guadaña se instancia la primera vez y después se **reutiliza** ocultándola y mostrándola. Crear y destruir nodos
tiene un coste; reutilizarlos es la idea básica del *object pooling*, que verás a lo grande en el editor de niveles.

El co-jugador es el mismo `Player.tscn` con el nodo [ColorController.gd](../../scripts/ColorController.gd) activado,
que lo tiñe de amarillo con `self_modulate`. El color **multiplica** la textura: el blanco queda amarillo y el negro,
negro.

## Mostrar: la máquina de estados de animación

Las animaciones (`Stand`, `Walking`, `Climbing`, `Falling`, `Attack`, `StandUnderRock`...) están en un
`AnimationPlayer`. En Unity las elegía un **Animator**: una máquina de estados con transiciones que dependen de
parámetros (`IsFalling`, `IsGrounded`...). Godot tiene un equivalente, el `AnimationTree` con una
`AnimationNodeStateMachine`, pero sus reglas de evaluación son distintas. Para reproducir el original exactamente,
el port escribe la máquina **como datos**:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
const TRANSICIONES := {
	"Stand": [
		["Falling", [["IsFalling", true]]],
		["Climbing", [["IsOnLadder", true], ["IsMovingUpOrDown", true]]],
		["StandUnderRock", [["IsUnderRock", true]]],
		["StandClimbing", [["IsOnLadder", true], ["IsMovingUpOrDown", false], ["IsGrounded", false]]],
		["Walking", [["IsMovingRightOrLeft", true], ["IsGrounded", true]]],
		["StandNoScythe", [["NoControl", true]]],
	],
	"Falling": [
		["Stand", [["IsGrounded", true]]],
	],
```

Cada estado tiene una lista ordenada de transiciones; cada transición, un destino y unas condiciones. El evaluador
es corto:

<!-- fuente: scripts/PlayerMovementCR.gd -->
```gdscript
func _evaluaAnimator() -> void:
	for t in TRANSICIONES_ANY_STATE:
		if _cumple(t[1]):
			_cambiaEstado(t[0], t[1])
			return
	for t in TRANSICIONES.get(estadoAnimator, []):
		if _cumple(t[1]):
			_cambiaEstado(t[0], t[1])
			return
```

- Primero se miran las transiciones desde **cualquier estado** (*AnyState*): el ataque interrumpe lo que sea.
- Después, las del estado actual, en orden. Gana la primera que se cumple.
- Como mucho una transición por fotograma.
- Un **trigger** (`Attack`, `AttackEnd`) es un parámetro que se pone a `true` y se **consume** al usarlo.

`ProcessAnimation` solo rellena los parámetros a partir de las banderas del movimiento
([PlayerMovementCR.gd:878](../../scripts/PlayerMovementCR.gd#L878)). Así la lógica de "qué animación toca" vive en una
tabla que se lee de un vistazo, y la lógica del movimiento no sabe nada de animaciones.

> **Patrón: tablas en lugar de `if`.** Cuando tengas muchas reglas del tipo "si A y B, entonces X", escríbelas como
> datos y un evaluador pequeño. Son más fáciles de revisar, de comparar con un diseño y de cambiar.

### Eventos de animación

Algunas animaciones llaman a funciones en momentos concretos: los pasos suenan en ciertos fotogramas de `Walking`,
y al final de `Attack` se activa `AttackEnd`. En Godot se hace con una **pista de llamada a método** en la animación
(*Call Method Track*): en el fotograma elegido, llama a `PlayDeathFootStepClip()` del nodo
([PlayerMovementCR.gd:859](../../scripts/PlayerMovementCR.gd#L859)). Abre `Walking` en el panel *Animación* del editor
y verás los fotogramas clave de esa pista.

## Pruébalo tú

1. Cambia `waitingSecondsBeforeFalling` de `0.1` a `0.5` y camina hacia un hueco: Muerte se queda medio segundo
   flotando antes de caer, como en los dibujos animados. ¿Podría cruzar el hueco andando en ese tiempo? (Pista:
   mira qué pasa con `canMoveToRight` cuando `canFall` es `true`.) Vuelve a dejarlo.
2. Cambia `waitingSecondsInDirectionChange` a `0.0`, anda unas celdas y da la vuelta tocando la tecla contraria muy
   brevemente. Compara con el valor original: sin el freno es mucho más fácil pasarse de celda.
3. Ejecuta las pruebas del personaje:
   `godot --headless --path . --fixed-fps 50 --script res://tests/test_movimiento_jugador.gd` y
   `test_deteccion_jugador.gd`. Lee una de sus comprobaciones y relaciónala con una regla de este capítulo.
4. Añade una fila a `TRANSICIONES["Walking"]` que no se cumpla nunca y comprueba con `test_animacion_jugador.gd` que
   todo sigue igual. Después quítala.

## Resumen

- Movimiento por celdas: quieto o en mitad de un paso; solo se decide quieto; el último tramo se pega a la celda.
- Percibir con rayos cortos (con máscaras de capa) y consultando las celdas de los tilemaps.
- Decidir separando intenciones (`want`) de restricciones (`can`).
- Interactuar llamando por nombre a la función del objeto que hay delante.
- La animación la elige una máquina de estados escrita como tabla, separada del movimiento.

Siguiente: [8. Elementos y enemigos](08-elementos-y-enemigos.md).
