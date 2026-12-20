# Design

## Context

Ver proposal.md (Why). Estado de partida:
- **Prefabs ya construidos** por `construir_prefabs_main.gd`, con la misma forma que en Unity:
  - `Rock.tscn`: `Sprite2D` raíz con un `Area2D` de capa 2048 (Rocks), porque es un trigger.
  - `Terrain.tscn`: `Sprite2D` raíz con un `StaticBody2D` de capa 4096 (Terrain).
  - `Daemon.tscn`, `Saint.tscn` y `Gargoyle.tscn`: `Sprite2D` raíz con `AnimatableBody2D` de capa 1024 (Demons), `AnimationPlayer` y la librería de su controller.
- **Lo que ya hace `PlayerMovementCR.gd`:** llama por nombre a `MoveToRight`/`MoveToLeft`, `Dissolve` y `GoToHeavenOrHell` en la raíz del elemento, y cuenta como vivo a un NPC cuya raíz tenga `hit == false`.
- **Lo que ya hace `LevelManager.gd`:**
  - cuenta `demonsAlive` al leer el CSV;
  - tiene `registraLuzCelestial`, `celestialLightsInstancesList`, `actualizaTextoDemons` y `enterLevelCurtains`;
  - `nextLevelCR` ya espera 2 s y decide el final;
  - falta `restaUnDemonYEvaluaEstado` y `evaluaEstado`.
- **Física del original** (`Physics2DSettings`):
  - `queriesHitTriggers` activo y `autoSyncTransforms` apagado;
  - gravedad (0, −9,81) y paso fijo de 0,02 s, igual que los 50 ticks de Godot.
- **Detección de rocas y NPC:** el mismo esquema que el personaje.
  - Rayos de 0,2 unidades a 1,1 del centro, con `RaycastTodos` + `ImpactoMasCercano`, y dos rayos extra en las esquinas para el personaje.
  - Casillas de plataformas y escaleras, que solo se recalculan al cambiar de celda.
- **Rigidbody2D:** todos los NPC tienen masa 1, sin amortiguación lineal, amortiguación angular 0,05 y un `BoxCollider2D` de 2 × 2. El santo tiene gravedad 0 y X y rotación congeladas (`m_Constraints` 5).
- **Notas de `movimiento-jugador` que aplican aquí:**
  - Un `Area2D` tarda dos pasos de física en ver un cuerpo movido a mano.
  - Las corrutinas esperan una señal propia del nodo (`_fotograma`), para pararse al desactivarse y no reanudarse si el nodo se libera.

## Goals / Non-Goals

**Goals:**
- Que rocas, demonios y gárgolas hagan los mismos pasos que en Unity, fotograma a fotograma: mismos avances, esperas, orden de comprobaciones y redondeos. Las pruebas de `movimiento-jugador` sobre niveles reales deben seguir pasando.
- Que el movimiento de muerte de los NPC tenga las mismas velocidades y giro que el `Rigidbody2D` de Unity a 50 Hz.
- Que `PlayerMovementCR.gd` no cambie.

**Non-Goals:**
- Igualar las partículas grano a grano. Son aleatorias también en Unity; se busca la misma forma, color, cantidad y duración.
- La rama arcade de `evaluaEstado` y el GodGoku (proposal.md).

## Decisions

### D1. Detección compartida en un auxiliar, sin tocar al personaje

Rocas, demonios y gárgolas usan un auxiliar nuevo, `scripts/DeteccionRejilla.gd`: una clase pequeña que cada elemento instancia con su nodo (para la consulta de rayos y el espacio de física), con las conversiones de coordenadas como funciones estáticas:
- `raycast`, `raycastTodos` e `impactoMasCercano`, sobre `intersect_ray`, con las mismas opciones que el personaje: `collide_with_areas`, `hit_from_inside` y repetición excluyendo los RID ya encontrados;
- `hasTile`, que emula `WorldToCell` + `HasTile`;
- `redondeaPar`, que es el `Mathf.Round` de Unity (redondeo a par).

El código es el de `PlayerMovementCR.gd`, sacado tal cual.

Alternativa descartada: refactorizar también `PlayerMovementCR.gd` para que use el auxiliar. Quitaría duplicación, pero toca un script ya revisado por el usuario y sus pruebas de mutación. Se deja para cuando haga falta cambiarlo.

### D2. Elementos movidos por transform, como el original

`RockMovement.gd`, `DemonBehaviour.gd` y `GargoyleBehaviour.gd` van en la raíz `Sprite2D` y mueven el nodo en `_process`, como el `Update` del original. Se portan línea a línea:
- `PhysicsCheck`;
- `ComprobarCasillas`, con la caché por celda;
- `ProcessMovement`;
- `bajaPaso`/`subePaso`, que encadenan celdas en el mismo fotograma.

`Time.time` es `GameManager.time` y `Time.deltaTime` es `get_process_delta_time()`. Los tilemaps se buscan una vez por grupo (`LaddersTileMap`, `PlatformsTileMap`), como el `FindWithTag` del original.

Las clases siguen la jerarquía del original:

| Script | Hereda de |
|---|---|
| `NPCBehaviour.gd` | `Sprite2D` |
| `HellNPCBehaviour.gd` | `NPCBehaviour` |
| `DemonBehaviour.gd` | `HellNPCBehaviour` |
| `GargoyleBehaviour.gd` | `HellNPCBehaviour` |
| `SaintBehaviour.gd` | `NPCBehaviour` |

Los métodos abstractos y virtuales pasan a métodos que las subclases sobrescriben. `hit` es una propiedad con setter privado por convención.

### D3. Muerte de los NPC: integrador propio que imita al `Rigidbody2D`

Tras el golpe, en Unity el `Rigidbody2D` pasa a `Dynamic`, el collider a trigger y la capa a Default; después recibe impulsos, un par de giro y gravedad. En Godot, `preparaSalidaDelNivel()` hace esto:
- pone la capa del cuerpo a 1 (Default), con lo que los rayos con las máscaras de Rocks, Terrain, Player y Demons ya no lo ven;
- pone la animación de golpe con el parámetro `IsHittedByDeath`;
- activa una simulación propia en `_physics_process` a 50 Hz, con el mismo orden que Box2D:
  - velocidad lineal: `v += h·(g·gravityScale + F/m)` y después `v *= 1/(1 + h·linearDamping)`;
  - velocidad angular: `ω += h·τ/I` y después `ω *= 1/(1 + h·angularDamping)`;
  - posición: `x += h·v` y `θ += h·ω`;
  - inercia de la caja de 2 × 2 con masa 1: `I = m·(w² + h²)/12`;
  - restricciones del santo: la X y la rotación no cambian.

`AddForce(…, Impulse)` suma `impulso/m` a la velocidad al momento. `AddTorque` (modo fuerza) se aplica en el siguiente paso y se borra después, como las fuerzas de Box2D. El nodo raíz se mueve y gira; el cuerpo hijo va con él. Los parámetros salen del volcado del prefab y quedan como exports.

Alternativa descartada: cambiar `AnimatableBody2D` por `RigidBody2D` al morir. Habría que reparentar el sprite bajo el cuerpo o copiar su transform cada fotograma. Además, el integrador de Godot Physics no es el de Box2D (amortiguación, orden de la gravedad), y en pruebas headless sería menos predecible. Como el NPC ya no choca con nada (es trigger), la simulación propia basta y es determinista.

### D4. Tiempos y corrutinas

- `Invoke(nameof(desactivaYRestaDemon), t)` y las corrutinas de muerte pasan a funciones con `await` sobre la señal propia `_fotograma`, emitida al empezar `_process` de cada elemento. `_espera(segundos)` va sobre `GameManager.time`, como en el personaje, pero se reanuda al empezar el `_process` del fotograma en que se cumple el tiempo, no en el siguiente. Unity reanuda la corrutina en ese fotograma, después de `Update` y antes del siguiente paso de física. Con la espera del personaje, los impulsos llegarían un paso de física tarde. Los `Update` de los personajes ya han corrido en ese fotograma, como en Unity. `Invoke` (`invoca`) usa la misma regla.
  - Si el nivel se borra (`clearLevel` libera la instancia), nada se reanuda. En Unity, `Destroy` cancelaba igual el `Invoke`.
- `SetActive(false)` pasa a `visible = false` + `PROCESS_MODE_DISABLED`. Con el `disable_mode` por defecto (`REMOVE`), el cuerpo sale del espacio de física y el terreno roto deja de verse en los rayos al momento.
- `spriteRenderer.sortingLayerName = "Default"` pasa a `z_index` = índice de `Default` × 100, con la misma tabla de capas de orden que usa el generador.
- La gárgola cambia `modulate` a alfa 0,5 solo cuando cambia `isWaiting`, como el original.

### D5. Victoria en `LevelManager`

Se portan `restaUnDemonYEvaluaEstado()` y `evaluaEstado()`:
- **Rama común y modo historia:** sonido, rótulo con `I18n.Fields` (texto distinto para nivel de usuario), `setPlayerControlIDToNoControl` y `levelStatusArray[nivel - 1]` como resuelto. Después, `enterLevelCurtains("nextLevelCR")`, o `"enterEditorFromLevelCR"` con `loadFromEditor`.
- **Rama arcade** (`extendTime`, `stopTimer`, truenos, contadores): se queda con las llamadas protegidas por `has_method`, como el resto del arcade ahora.
- **El progreso no se escribe aquí.** Como en el original, lo escribe la carga del siguiente nivel (`GuardarProgresoDeNiveles` en `cargaNivelDesdeCsv`). Se mantiene igual.
- **`killAllDaemons()`** golpea con dirección 1 a todos los NPC de las listas de instancias. Solo lo usan las pruebas.

### D6. Efectos: partículas con un script propio y luz generada

- **Partículas.** Los tres efectos usan pocas funciones del `ParticleSystem`:
  - emisión continua por tiempo, durante `lengthInSec` y sin bucle;
  - forma cono, vida, velocidad, tamaño y color iniciales constantes, y modificador de gravedad;
  - en la explosión, tamaño a lo largo de la vida;
  - `stopAction = Destroy`.

  Se porta con `scripts/ParticulasUnity.gd`, un `Node2D` que simula esas funciones y dibuja cuadrados del color inicial con `_draw`. El renderer del original es una malla de cubo vista en ortográfica: se ve como un cuadrado. Se borra solo al morir la última partícula.

  El cono se proyecta al plano de la pantalla según la rotación de la forma:
  - en la explosión (eje +Z, hacia la cámara), cada partícula sale en una dirección al azar con velocidad `v·sin(α)`, con `α` repartido dentro del ángulo del cono como en Unity;
  - en los salpicones (rotación −90°, eje +Y), sale hacia arriba con una desviación de hasta el ángulo del cono.

  Los valores se leen del volcado y se dejan en el `.tscn` de cada efecto, generado por `construir_prefabs_main.gd`.

  Alternativa descartada: `CPUParticles2D`. No puede hacer que la velocidad dependa del ángulo de salida dentro de un cono que apunta a la cámara: la explosión se vería como un anillo uniforme y no como el estallido del original. `GPUParticles2D` tiene la misma limitación y, además, problemas con el renderer Compatibility.
- **Luz celestial (`LuzAscensoCono`).** Es una `Light2D` puntual en cono:
  - ángulo 57,38°, radio interior 0,82 y exterior 11,22, caída 0,5;
  - color (0,53, 0,78, 0,89) e intensidad 5.

  Pasa a `PointLight2D` con una textura de cono generada como las luces de Main (mismo generador y resolución) y `light_mask` según sus capas de orden. La animación de intensidad y el evento `Destroy` a 0,75 s salen de `convert_anims.py`. `DestroyGameObject.gd` es `queue_free()`. Se instancia girada 180° (apuntando hacia abajo), en (x del santo, 25), y se registra en `LevelManager.registraLuzCelestial`.

### D7. Pruebas

- **Cada elemento por separado**, en niveles de usuario hechos a medida con `AyudaPruebas.cargaNivel`, sin dobles:
  - roca: empuje, bloqueos, espera de 0,15 s, caída encadenada y sonido;
  - terreno: desaparece, deja la celda libre y crea la explosión;
  - demonio: caída con espera de 0,1 s;
  - santo: fijo;
  - gárgola: espera semitransparente, intocable, subida;
  - muerte: velocidades del integrador contra los valores de Box2D calculados a mano, salpicón y descuento a los 1,8 s (1,6 s el santo);
  - luz celestial.
- **Victoria** en un nivel real y en uno de usuario, con `killAllDaemons`: rótulo, control, progreso, siguiente nivel o vuelta al editor.
- **Las pruebas de `movimiento-jugador` siguen poniendo sus dobles.** Las que usan niveles reales sin dobles (rutas del nivel 1, puertas) se vuelven a ejecutar y se ajustan solo si el original haría lo mismo.
- **Capturas y revisión del usuario:** capturas en ventana de la explosión, el salpicón y la luz para compararlas con Unity, y una partida de varios niveles.

## Risks / Trade-offs

- [El orden de `_process` entre personaje y elementos es fijo en Godot y en Unity no estaba definido] → Se mantiene el orden del árbol: `LevelManager.Instantiate` añade los elementos al final de Main, así que se procesan después de los personajes, en el orden en que se crearon. Si alguna prueba de interacción depende de él, se documenta en `.port/notas.md`, como la corrección de las teclas de nivel.
- [Latencia de dos pasos de las áreas: las rocas son `Area2D`] → Los rayos no dependen de las señales de área, solo de la posición en el espacio de física, con un paso de retraso como en Unity. Las pruebas esperan los fotogramas necesarios y lo comprueban.
- [El integrador propio puede diferir de Box2D en detalles (límite de traslación por paso, `sleep`)] → Las velocidades del juego (≤ 35 u/s, ω ≈ 15 rad/s) quedan muy por debajo de los límites de Box2D (2 unidades y π/2 por paso). El NPC no duerme mientras cae. Se prueba contra valores calculados a mano.
- [Las partículas son aproximadas] → Mismos parámetros y proyección que el original. Las capturas las revisa el usuario.
- [Muchos NPC (53 en el nivel 200) con rayos cada fotograma] → El original hace lo mismo. Se mide el tiempo por fotograma con el nivel 200 abierto en ventana (texto de FPS del modo de depuración) y se anota si baja de 60 fps.

## Open Questions

- Si el material por defecto de las partículas (`builtin_default#10754`) recibía las luces 2D en Unity. Se resuelve con la captura comparada: solo cambia el `light_mask` del efecto.
