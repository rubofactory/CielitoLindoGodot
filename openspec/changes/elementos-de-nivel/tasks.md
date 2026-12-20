# Tasks

Notas:
- `<U>` = `D:\Dev\Unity\Unity Projects\CielitoLindo27PC` (solo lectura), `<G>` = este proyecto, `<GD>` = `D:\Dev\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe`.
- Las pruebas headless se ejecutan con `<GD> --headless --path <G> --fixed-fps 50 --script res://tests/<prueba>.gd` y deben salir con código 0, sin errores ni avisos de recursos sin liberar.
- Las pruebas que abren Main usan `AyudaPruebas.abreMain` (carpeta de datos propia y espías de sonido) y `AyudaPruebas.cargaNivel` para niveles hechos a medida.
- Cada prueba nueva se comprueba con mutaciones del código que vigila (cambiar una constante o quitar una condición debe hacerla fallar), restaurando después el fichero.

## 1. Base común (D1, D4)

- [x] 1.1 Crear `scripts/DeteccionRejilla.gd` con `raycast`, `raycastTodos`, `impactoMasCercano`, `hasTile` y `redondeaPar`, copiando el código de `PlayerMovementCR.gd`, que no cambia. Añadir a `tests/test_deteccion_jugador.gd` un caso que compare el auxiliar con el personaje en las mismas celdas del nivel 1 y verificar que pasa
- [x] 1.2 Crear `scripts/DestroyGameObject.gd` (`Destroy()` → `queue_free()`). Añadir a `AyudaPruebas` lo que necesiten las pruebas de elementos (buscar la instancia de una celda, esperar N fotogramas, posición en unidades de Unity) y verificar que `test_movimiento_jugador` y `test_puertas` siguen pasando

## 2. Rocas (D2)

- [x] 2.1 Portar `RockMovement.cs` a `scripts/RockMovement.gd`: `PhysicsCheck`, `ComprobarCasillas` con caché por celda, `MoveToRight`/`MoveToLeft`, `ProcessMovement` y `bajaPaso`. Ponerlo en la raíz de `Rock.tscn` desde `construir_prefabs_main.gd`, con las máscaras del prefab, y ampliar `tests/test_prefabs_main.gd` con sus valores. Verificar que pasa
- [x] 2.2 Crear `tests/test_rocas.gd` con niveles de usuario a medida:
  - empuje de una celda a 50 u/s, alineado y con sonido;
  - bloqueo por plataforma, escalera, roca, terreno, NPC vivo y personaje;
  - sin moverse si no está apoyada;
  - espera de 0,15 s antes de caer, y apoyo que aparece durante la espera;
  - caída encadenada a 30 u/s sin parar en cada celda;
  - parada sobre personaje, NPC y escalera;
  - sonido al apoyarse;
  - una roca empujada por el personaje real en el nivel 1.

  Verificar que pasa

## 3. Terreno y efecto de explosión (D4, D6)

- [x] 3.1 Crear `scripts/ParticulasUnity.gd` (D6): emisión por tiempo, vida, velocidad, tamaño y color iniciales, gravedad, tamaño a lo largo de la vida, cono proyectado según la rotación de la forma, borrado al morir la última partícula. Generar con `construir_prefabs_main.gd`, desde el volcado, `scenes/prefabs/FX/TerrainExplosion2.tscn`, `SalpiconLava.tscn` y `SalpiconLava2.tscn`. Crear `tests/test_particulas.gd`, que comprueba con semilla fija:
  - número de partículas emitidas por segundo;
  - vida;
  - velocidades proyectadas dentro de lo esperado;
  - caída con gravedad en los salpicones;
  - borrado del nodo al terminar.

  Verificar que pasa
- [x] 3.2 Portar `TerrainBehaviour.cs` a `scripts/TerrainBehaviour.gd` (`Dissolve`: sonido, explosión en su sitio, desactivar con el cuerpo fuera del espacio de física). Ponerlo en `Terrain.tscn` con `explosionPrefab` y ampliar `test_prefabs_main`. Crear `tests/test_terreno.gd`:
  - el personaje golpea un terreno y avanza a su celda;
  - suena el golpe;
  - aparece la explosión;
  - los rayos ya no lo ven;
  - una roca encima cae.

  Verificar que pasa

## 4. NPC (D2, D3, D4)

- [x] 4.1 Portar `NPCBehaviour.cs` y `HellNPCBehaviour.cs` a `scripts/NPCBehaviour.gd` y `scripts/HellNPCBehaviour.gd`:
  - `hit`, `GoToHeavenOrHell`, `puedeSerGolpeado`, `preparaSalidaDelNivel` y `desactivaYRestaDemon`;
  - el integrador del `Rigidbody2D` de D3;
  - la caída al infierno (grito, salto, giro, empujón, `z_index` de Default) y el salpicón bajo y = 2,5.

  Crear `tests/test_fisica_npc.gd`, que compara fotograma a fotograma la velocidad, la posición y el ángulo de un NPC golpeado con los valores de Box2D calculados a mano (impulsos, gravedad, par y amortiguación angular). Verificar que pasa
- [x] 4.2 Portar `DemonBehaviour.cs` a `scripts/DemonBehaviour.gd` y ponerlo en `Daemon.tscn` con los valores del prefab (salpicones, máscaras, impulsos y tiempos); ampliar `test_prefabs_main`. Crear `tests/test_demonios.gd`:
  - quieto con apoyo;
  - espera de 0,1 s y caída a 30 u/s al romper el terreno de debajo;
  - apoyado en escalera, roca, otro NPC y personaje;
  - golpe: deja de bloquear al momento, solo atiende el primer golpe, suenan impacto y grito, salto a los 0,1 s y giro en el sentido del golpe;
  - salpicón y chapoteo una vez;
  - descuento a los 1,8 s, con el texto `Daemons` actualizado.

  Verificar que pasa
- [x] 4.3 Portar `GargoyleBehaviour.cs` a `scripts/GargoyleBehaviour.gd` y ponerlo en `Gargoyle.tscn`; ampliar `test_prefabs_main`. Crear `tests/test_gargolas.gd`:
  - sube al retirar lo que tiene encima, con espera de 0,5 s semitransparente;
  - vuelve a opaca si aparece algo encima durante la espera;
  - subida encadenada a 30 u/s;
  - no atiende golpes mientras espera o sube;
  - quieta y opaca cae como un demonio, con su grito.

  Verificar que pasa
- [x] 4.4 Construir `scenes/prefabs/FX/LuzAscensoCono.tscn` (D6): `PointLight2D` con textura de cono generada, color, energía, `light_mask` y la animación de `AnimLuzAscensoCono` convertida con `convert_anims.py`, cuyo evento llama a `DestroyGameObject.Destroy`. Portar `SaintBehaviour.cs` a `scripts/SaintBehaviour.gd` y ponerlo en `Saint.tscn` con `luzCelestialPrefab`; ampliar `test_prefabs_main`. Crear `tests/test_santos.gd`:
  - fijo sin suelo;
  - golpe con impacto y coro;
  - subida a 16 u/s sin gravedad ni giro y con la X fija;
  - luz una sola vez al pasar de y = 15, en (x, 25), girada 180° y borrada a los 0,75 s;
  - la luz queda en `celestialLightsInstancesList` y desaparece al cambiar de nivel;
  - descuento a los 1,6 s.

  Verificar que pasa

## 5. Victoria (D5)

- [x] 5.1 Portar a `LevelManager.gd` `restaUnDemonYEvaluaEstado`, `evaluaEstado` (rama arcade protegida con `has_method`) y `killAllDaemons`, y quitar el aviso de la cabecera sobre `evaluaEstado`. Crear `tests/test_victoria.gd`:
  - nivel 1: `killAllDaemons`, sonido de nivel completado, `¡Nivel 1 completado!` en castellano e inglés, nadie con el control, nivel 1 resuelto en `levelStatusArray`, y el nivel 2 cargado tras el telón con el progreso guardado en el fichero de la carpeta de la prueba;
  - nivel de usuario 3: `¡Nivel completado!`, vuelta al editor y progreso del modo historia sin cambios;
  - nivel 200 con el resto resueltos: se pide `Ending10`;
  - eliminar a mano a un enemigo de dos: no completa.

  Verificar que pasa

## 6. Cierre

- [x] 6.1 Ejecutar todas las pruebas (`test_audio` sin `--fixed-fps`, `test_game_state` con `-- 200`, y `test_cursor`, `test_pantalla` y `test_capturas_main` con ventana), `<GD> --headless --path <G> --quit-after 120` y, con el MCP de Godot, `Main` en partida unos segundos. Ajustar las pruebas de `movimiento-jugador` que usaban niveles reales solo si el original haría lo mismo, y anotar el motivo. Verificar el código de salida 0 y ningún error ni aviso en la salida
- [x] 6.2 Ampliar `tests/test_capturas_main.gd` con capturas de la explosión del terreno, el salpicón de lava, un santo subiendo con la luz celestial y una gárgola semitransparente. Pedir al usuario que compare las capturas con la versión Unity y que juegue con ventana varios niveles hasta completarlos (incluido uno con santos y gárgolas). Medir el tiempo por fotograma en el nivel 200. Anotar en `.port/notas.md` las diferencias que señale y cómo se resolvieron. Verificar que el usuario da su visto bueno
- [x] 6.3 Anotar en `.port/notas.md`:
  - el integrador propio de los NPC;
  - las partículas con `ParticulasUnity`;
  - los scripts y prefabs que no se portan porque nada los usa;
  - lo que queda para el cambio del GodGoku y el arcade.

  Marcar en `.port/inventario/port-checklist.md` como portados los scripts, los prefabs de elementos y los efectos, y como no portados los que no se usan. Ampliar la skill: imitar `Rigidbody2D` sin colisiones con un integrador propio, `ParticleSystem` sencillo con un script propio y la proyección del cono, y jerarquías de `MonoBehaviour` abstractos en GDScript. Hacer commit
