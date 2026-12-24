# 8. Elementos y enemigos

> **Lo que aprenderás:**
> - A reutilizar código con **herencia**: una clase base de enemigo y sus variantes.
> - A compartir la detección de entorno con **composición** (un objeto ayudante).
> - Comportamientos de puzle: rocas que se empujan y caen, terreno que se rompe, enemigos que caen o vuelan.
> - A escribir tu propia física sencilla (un integrador) cuando la del motor no encaja.
> - A dibujar partículas con `_draw`.
> - Cómo se detecta que el nivel está completado.
>
> **Ficheros:** [RockMovement.gd](../../scripts/RockMovement.gd), [TerrainBehaviour.gd](../../scripts/TerrainBehaviour.gd),
> [NPCBehaviour.gd](../../scripts/NPCBehaviour.gd), [HellNPCBehaviour.gd](../../scripts/HellNPCBehaviour.gd),
> [DemonBehaviour.gd](../../scripts/DemonBehaviour.gd), [GargoyleBehaviour.gd](../../scripts/GargoyleBehaviour.gd),
> [SaintBehaviour.gd](../../scripts/SaintBehaviour.gd), [DeteccionRejilla.gd](../../scripts/DeteccionRejilla.gd),
> [ParticulasUnity.gd](../../scripts/ParticulasUnity.gd)

## Las mismas reglas para todos

Las rocas, los demonios y las gárgolas viven en la misma rejilla que Muerte y siguen el mismo esquema que vimos en el
capítulo anterior: **percibir** (`PhysicsCheck`) → **decidir y moverse** (`ProcessMovement`), por celdas, con el
último tramo pegado a la celda. Lo que cambia es *qué* deciden.

Para no copiar cuatro veces el código de los rayos, el port lo sacó a una clase propia,
[DeteccionRejilla.gd](../../scripts/DeteccionRejilla.gd), que cada elemento crea pasándose a sí mismo:

<!-- fuente: scripts/RockMovement.gd -->
```gdscript
func _ready() -> void:
	laddersTilemap = BuscaTilemap("LaddersTileMap")
	platformTilemap = BuscaTilemap("PlatformsTileMap")
	if laddersTilemap == null or platformTilemap == null:
		set_process(false)
	_det = DeteccionRejilla.new(self)
```

Esto es **composición**: la roca *tiene* un detector, en vez de *ser* un detector. Úsala cuando varias clases
necesitan la misma capacidad pero no son "el mismo tipo de cosa". Fíjate también en `set_process(false)`: si falta
algo imprescindible, el nodo deja de procesarse en vez de llenar la consola de errores cada fotograma.

## Una optimización: mirar la rejilla solo al cambiar de celda

Las plataformas y escaleras no cambian durante un nivel. Si una roca está quieta en una celda, preguntar cada
fotograma "¿hay plataforma a mi derecha?" da siempre la misma respuesta. Así que las rocas y los NPC guardan en qué
celda hicieron la última comprobación y solo repiten si han cambiado de celda:

<!-- fuente: scripts/RockMovement.gd -->
```gdscript
	var celdaPlataformas := DeteccionRejilla.celdaGodot(platformTilemap, pos)
	var celdaEscaleras := DeteccionRejilla.celdaGodot(laddersTilemap, pos)
	if not hayCasillasComprobadas or celdaPlataformas != celdaPlataformasComprobada or celdaEscaleras != celdaEscalerasComprobada:
		hayCasillasComprobadas = true
		celdaPlataformasComprobada = celdaPlataformas
		celdaEscalerasComprobada = celdaEscaleras
		ComprobarCasillas()
```

Es una **caché**: guardar un resultado caro y reutilizarlo mientras sus datos de entrada no cambian. En el nivel 200,
con muchos demonios, el juego tarda unos 3,6 ms por fotograma (lo mide [notas.md](../../.port/notas.md)); sin
cachés así sería bastante más. Los rayos (rocas, terreno, enemigos, jugador) sí se lanzan cada fotograma, porque eso
sí se mueve.

## Rocas

Una roca ([RockMovement.gd](../../scripts/RockMovement.gd)) hace dos cosas:

- **Caer** celda a celda si no tiene nada debajo, a 30 unidades por segundo, con una espera de 0,15 s antes de la
  primera celda.
- **Deslizarse** una celda cuando la golpea la guadaña, a 50 unidades por segundo, si el hueco está libre.

El personaje no mueve la roca: le **envía un mensaje** y la roca decide en su propio `ProcessMovement`:

<!-- fuente: scripts/RockMovement.gd -->
```gdscript
func MoveToRight(stepsArg: int) -> void:
	moveToRightMessage = true
	steps = stepsArg
	stepsCounter = 0
```

<!-- fuente: scripts/RockMovement.gd -->
```gdscript
	if moveToRightMessage:
		wantMoveToRight = true
		moveToRightMessage = false # Mensaje recibido: lo consumimos
# ...
	# A diferencia del jugador, la roca no atraviesa escaleras: una escalera al lado también la bloquea
	if rightNearWall or rightNearRock or rightNearLadder or rightNearTerrain or rightNearDemon or rightNearPlayer:
		canMoveToRight = false
```

Dejar el mensaje en una bandera y procesarlo en el propio ciclo del objeto evita que el personaje tenga que conocer
las reglas de la roca. Además, la roca nunca se mueve "a mitad" de su fotograma, sino en el sitio de siempre.

Una roca en el aire no se puede empujar (`if canFall: canMoveToRight = false`), y una roca empujada que se queda sin
suelo empieza a caer: así se resuelven muchos puzles, dejando caer rocas sobre los demonios para inmovilizarlos o
para hacer puentes.

### Caída sin tirones

La primera versión movía la roca un trozo por fotograma y se paraba un fotograma en cada celda, lo que daba una caída
a trompicones. La versión actual, al llegar a una celda, comprueba en el mismo fotograma si puede seguir y usa lo que
"sobra" del avance en la celda siguiente ([`bajaPaso`](../../scripts/RockMovement.gd#L366)). El demonio hace lo mismo:

<!-- fuente: scripts/DemonBehaviour.gd -->
```gdscript
	# comprobamos ya la celda nueva; si no hay nada sólido debajo, encadena el paso siguiente sin esperar
	PhysicsCheck()
	if not puedeCaer():
		waits = 0
		return
	pos = _pos()
	initialPositionX = pos.x
	initialPositionY = pos.y
	isStill = false
	isFalling = true
	finalPositionY = initialPositionY - stepSize
	# el sobrante es menor que el avance; si un fotograma muy largo cruza varias celdas, cada una se comprueba aquí
	bajaPaso(avance - distancia)
```

La función se llama a sí misma (**recursión**) con el avance que queda. Si un fotograma fuera tan largo que la caída
cruzara tres celdas, cada celda se comprobaría por separado y el demonio nunca atravesaría el suelo.

## Terreno

El terreno ([TerrainBehaviour.gd](../../scripts/TerrainBehaviour.gd)) es lo más simple: un `Sprite2D` con un
`StaticBody2D`. Al recibir `Dissolve()`, suena, crea la explosión y **se desactiva** (no se borra: lo borrará el
`LevelManager` al limpiar el nivel). Lo vimos entero en el capítulo [2](02-conceptos-de-godot.md).

## Los NPC: una familia de clases

Demonios, santos y gárgolas tienen mucho en común (el personaje los golpea igual, cuentan como enemigos, salen
volando al morir) y algunas diferencias (unos caen al infierno y otros suben al cielo; las gárgolas vuelan). Es el
caso de libro para la **herencia**:

```mermaid
classDiagram
    Sprite2D <|-- NPCBehaviour
    NPCBehaviour <|-- HellNPCBehaviour
    NPCBehaviour <|-- SaintBehaviour
    HellNPCBehaviour <|-- DemonBehaviour
    HellNPCBehaviour <|-- GargoyleBehaviour
    class NPCBehaviour {
        hit
        GoToHeavenOrHell(direction)
        puedeSerGolpeado()
        iniciaMuerte(direction)
        desactivaYRestaDemon()
        pasoDeFisica(h)
    }
    class HellNPCBehaviour {
        PhysicsCheck()
        ProcessMovement()
        GoToHeavenOrHellMovementCR()
        salpicón de lava
    }
    class DemonBehaviour {
        cae celda a celda
    }
    class GargoyleBehaviour {
        sube celda a celda
        intocable mientras espera o vuela
    }
    class SaintBehaviour {
        quieto; sube al cielo
    }
```

En GDScript se hereda de otra clase con `extends NombreDeClase`. La subclase puede **sobrescribir** una función
escribiendo otra con el mismo nombre, y llamar a la de su padre con `super()`.

### El método plantilla

La clase base define el **esqueleto** del golpe y deja huecos para que cada subclase los rellene:

<!-- fuente: scripts/NPCBehaviour.gd -->
```gdscript
func GoToHeavenOrHell(direction: int) -> void:
	if hit or not puedeSerGolpeado():
		return
	hit = true # nos aseguramos de que este código solo corre una vez cuando le golpean
	iniciaMuerte(direction)


## Condición extra para aceptar el golpe. Por defecto siempre se acepta; GargoyleBehaviour la sobrescribe
func puedeSerGolpeado() -> bool:
	return true


## Sonido, animación y movimiento propios de cada NPC al morir. Se llama una sola vez, con hit ya a true
func iniciaMuerte(_direction: int) -> void:
	pass
```

Esto es el patrón **método plantilla** (*template method*): el padre fija el orden (comprobar, marcar, morir) y los
hijos solo cambian los pasos. La gárgola, por ejemplo, rechaza el golpe mientras espera o vuela:

<!-- fuente: scripts/GargoyleBehaviour.gd -->
```gdscript
func puedeSerGolpeado() -> bool:
	return not isWaiting and not isFlying
```

La bandera `hit` garantiza que el golpe solo se procesa **una vez**, aunque lleguen varios (la guadaña, GodGoku...).
Y el personaje la consulta para no seguir viendo como "vivo" a un enemigo que está saliendo de la pantalla.

### Ciclo de proceso con un `Update` sobrescribible

La base implementa `_process` y llama a una función `Update()` que las subclases sobrescriben:

<!-- fuente: scripts/NPCBehaviour.gd -->
```gdscript
func _process(_delta: float) -> void:
	_fotograma.emit()
	Update()


## Update del original; las subclases lo sobrescriben
func Update() -> void:
	pass
```

Así la emisión de `_fotograma` (que necesitan las corrutinas) ocurre siempre, aunque una subclase olvide llamar a
`super()`. La gárgola sí lo llama, y añade su propio comportamiento: se ve semitransparente mientras espera, para
avisar de que es intocable:

<!-- fuente: scripts/GargoyleBehaviour.gd -->
```gdscript
func Update() -> void:
	super()

	# si está esperando es intocable y la mostramos semitransparente; solo tocamos el color cuando cambia
	if isWaiting != estabaEsperando:
		estabaEsperando = isWaiting
		self_modulate = Color(1, 1, 1, 0.5) if isWaiting else Color.WHITE
```

> **Diseño.** La transparencia es un ejemplo de **telegrafiar**: comunicar al jugador el estado de un enemigo con un
> cambio visual claro. Sin ella, el golpe fallido a una gárgola parecería un error del juego.

### Demonios y gárgolas: espejos

El demonio cae si no tiene nada debajo; la gárgola **sube** si no tiene nada encima, tras esperar medio segundo.
Comparar [`ProcessMovement` del demonio](../../scripts/DemonBehaviour.gd#L118) con
[el de la gárgola](../../scripts/GargoyleBehaviour.gd#L131) es un buen ejercicio: son casi la misma función con el
signo cambiado. Ojo a un detalle: las gárgolas tienen escaleras como obstáculo (`upNearLadder`), los demonios se
apoyan en ellas.

## La muerte de un NPC: física hecha a mano

Al recibir el golpe, un demonio da un saltito, gira y cae fuera de la pantalla hacia la lava; un santo sube recto al
cielo. En Unity eso lo hacía un `Rigidbody2D` (un cuerpo con física real) al que se le daban impulsos.

Godot tiene `RigidBody2D`, pero su motor de física no es el de Unity (Box2D), y los números no salen iguales. Como el
NPC ya no choca con nada mientras cae (su collider pasa a ser un *trigger*), basta con **integrar** el movimiento a
mano: gravedad, velocidad, giro. El port lo hace en el mismo orden que Box2D:

<!-- fuente: scripts/NPCBehaviour.gd -->
```gdscript
func pasoDeFisica(h: float) -> void:
	var inercia := masa * (tamanoCaja.x * tamanoCaja.x + tamanoCaja.y * tamanoCaja.y) / 12.0
	var v := velocidad + h * (GRAVEDAD * escalaGravedad + _fuerza / masa)
	var w := velocidadAngular + h * _par / inercia
	_fuerza = Vector2.ZERO
	_par = 0.0
	v *= 1.0 / (1.0 + h * amortiguacionLineal)
	w *= 1.0 / (1.0 + h * amortiguacionAngular)
	if restricciones & 1:
		v.x = 0.0
	if restricciones & 2:
		v.y = 0.0
	if restricciones & 4:
		w = 0.0
	velocidad = v
	velocidadAngular = w
	global_position += DeteccionRejilla.aGodot(h * v)
	rotation -= h * w # en Godot el giro positivo es horario
```

Si nunca has visto un integrador, léelo despacio, porque es la física de casi cualquier juego:

1. **La aceleración cambia la velocidad**: `v += h · (gravedad + fuerza / masa)`. `h` es el paso de tiempo (0,02 s).
2. **El par cambia la velocidad de giro**: `ω += h · par / inercia`. La inercia de una caja dice cuánto le cuesta
   girar.
3. **La amortiguación frena** un poco cada paso (como el rozamiento del aire).
4. **Las restricciones** anulan componentes: el santo tiene la X y el giro congelados, así que sube recto.
5. **La velocidad cambia la posición**: `x += h · v`. Lo mismo con el ángulo.

Esto se llama **integración de Euler semi-implícita** (primero la velocidad, luego la posición con la velocidad
nueva). Es simple, estable y es lo que usan Box2D y Godot por dentro. Se ejecuta en `_physics_process`, a 50 Hz,
solo cuando el NPC está muerto (`dinamico`).

Los impulsos son cambios instantáneos de velocidad:

<!-- fuente: scripts/NPCBehaviour.gd -->
```gdscript
func AddImpulse(impulso: Vector2) -> void:
	velocidad += impulso / masa
```

Y la secuencia de la muerte de un demonio es una corrutina: grito, pausa, salto, pausa, giro y empujón hacia abajo:

<!-- fuente: scripts/HellNPCBehaviour.gd -->
```gdscript
	AddImpulse(DeteccionRejilla.ARRIBA * impulsoSalto) # pequeño salto antes de caer
	if not await _espera(segundosAntesDeCaer, gen):
		return

	# le añadimos un giro y una fuerza
	AddTorque(-torqueGiro if direction > 0 else torqueGiro)
	AddImpulse(DeteccionRejilla.ABAJO * impulsoCaida)
	invoca(desactivaYRestaDemon, segundosHastaDesactivar) # esperamos a que salga de la pantalla para desactivarlo
```

El sentido del giro depende de hacia dónde mira Muerte al golpear: el demonio sale despedido "hacia el lado del golpe".
Detalles así son los que dan **jugosidad** (*juiciness*) a un juego: el golpe se siente.

Al morir, el NPC pasa además a la capa de dibujo de delante (`z_index = Z_DEFAULT`), para no quedar tapado por el
jugador mientras cae ([HellNPCBehaviour.gd:123](../../scripts/HellNPCBehaviour.gd#L123)).

### La lava y el cielo

Cuando un demonio golpeado baja de cierta altura, salpica lava: dos efectos de partículas y un sonido
([HellNPCBehaviour.gd:70](../../scripts/HellNPCBehaviour.gd#L70)). El santo, al pasar de cierta altura, hace aparecer
una luz celestial, que se registra en el nivel para borrarla al cambiar de nivel
([SaintBehaviour.gd:33](../../scripts/SaintBehaviour.gd#L33)).

## Partículas dibujadas a mano

Godot tiene dos sistemas de partículas, `GPUParticles2D` y `CPUParticles2D`. Los efectos del original (la explosión del
terreno y los salpicones) usaban una forma de emisión en cono **apuntando a la cámara**, algo 3D que esos nodos 2D no
reproducen. El port escribe un sistema mínimo en [ParticulasUnity.gd](../../scripts/ParticulasUnity.gd): cada
partícula es un diccionario con posición, velocidad y edad; `_process` las mueve y `_draw` las pinta como cuadrados:

<!-- fuente: scripts/ParticulasUnity.gd -->
```gdscript
	for p in particulas:
		p["edad"] += delta
		if p["edad"] >= vida:
			continue
		p["vel"] += Vector2(0, -GRAVEDAD * gravedad) * delta
		p["pos"] += p["vel"] * delta
		vivas.append(p)
	particulas = vivas
# ...
	elif particulas.is_empty():
		queue_free() # Stop Action = Destroy
	queue_redraw()
```

<!-- fuente: scripts/ParticulasUnity.gd -->
```gdscript
func _draw() -> void:
	for p in particulas:
		var lado := tamanoDe(p) * PX
		var centro := Vector2(p["pos"].x, -p["pos"].y) * PX
		draw_rect(Rect2(centro - Vector2(lado, lado) / 2.0, Vector2(lado, lado)), color)
```

- `_draw()` es la función donde un `CanvasItem` dibuja con primitivas (`draw_rect`, `draw_line`, `draw_circle`...).
- No se llama sola cada fotograma: hay que pedirlo con `queue_redraw()`.
- Cuando no quedan partículas ni emisión, el nodo se borra solo. Un efecto que se limpia a sí mismo no necesita que
  nadie lo vigile.

Para un juego nuevo, empieza con `CPUParticles2D` o `GPUParticles2D`: tienen editor visual y son mucho más rápidos. El
dibujo a mano tiene sentido para efectos muy concretos o muy pocos.

## ¿Nivel completado?

Cada NPC, cuando ya ha salido de la pantalla, se desactiva y avisa al `LevelManager`:

<!-- fuente: scripts/NPCBehaviour.gd -->
```gdscript
func desactivaYRestaDemon() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	LevelManager.restaUnDemonYEvaluaEstado()
```

`restaUnDemonYEvaluaEstado` resta uno a `demonsAlive` y llama a [`evaluaEstado`](../../scripts/LevelManager.gd#L719).
Si llega a cero: suena el *jingle*, aparece "¡Nivel N completado!", nadie tiene el control, se apunta el nivel como
resuelto y, 2 segundos después, el telón lleva al siguiente nivel.

¿Por qué esperar a que el enemigo salga de la pantalla en vez de contar en el momento del golpe? Porque así el jugador
**ve** caer al último demonio antes del rótulo. El orden de los acontecimientos es parte del diseño.

## Pruébalo tú

1. Cambia `impulsoSalto` de 5 a 15 en el inspector de `scenes/prefabs/Daemon.tscn` (o en
   [HellNPCBehaviour.gd](../../scripts/HellNPCBehaviour.gd)) y golpea un demonio: ahora sale disparado hacia arriba
   antes de caer.
2. En [GargoyleBehaviour.gd](../../scripts/GargoyleBehaviour.gd), cambia la transparencia de `0.5` a `0.2`. ¿Se lee
   mejor o peor el estado de la gárgola?
3. Ejecuta `godot --headless --path . --fixed-fps 50 --script res://tests/test_fisica_npc.gd`: compara fotograma a
   fotograma la física de los NPC con valores calculados a mano.
4. Reto: crea un `ParticulasUnity` desde código al golpear una roca (copia cómo lo hace `TerrainBehaviour.Dissolve`
   con `explosionPrefab`).

## Resumen

- Composición (`DeteccionRejilla`) para compartir capacidades; herencia (`NPCBehaviour`) para familias de tipos.
- El método plantilla fija el orden y deja huecos (`puedeSerGolpeado`, `iniciaMuerte`).
- Las cachés evitan repetir consultas cuyo resultado no cambia.
- Un integrador de Euler semi-implícito es la física de casi cualquier juego: aceleración → velocidad → posición.
- `_draw` + `queue_redraw` para dibujar a mano.
- El nivel se completa cuando el último enemigo sale de la pantalla.

Siguiente: [9. Audio](09-audio.md).
