# 17. Ejercicios

> **Lo que aprenderás:** a aplicar lo visto modificando el juego de verdad. Los ejercicios van de menor a mayor
> dificultad. Cada uno indica los capítulos que conviene haber leído y por dónde empezar.
>
> Antes de empezar, crea una rama de git (`git switch -c practicas`) para poder volver atrás con
> `git restore .` o `git switch main`. Y recuerda: `Main.tscn` y las escenas de menú se generan con los scripts de
> `tools/` ([capítulo 14](14-escenas-generadas.md)); para practicar puedes tocarlas en el editor, pero en el proyecto
> real los cambios van en el generador.

## Nivel 1: cambiar datos

### 1.1 Tu primer nivel en el CSV
*Capítulos: [6](06-niveles.md).*

Copia la línea de un nivel de [NivelesPC.csv](../../assets/Resources/NivelesPC.csv) al final del fichero con un
número nuevo (el siguiente al último) y modifícala: añade una roca, quita una escalera. Juégalo desde el selector.

### 1.2 Un idioma más
*Capítulos: [10](10-interfaz-y-menus.md).*

Copia [es.txt](../../assets/Resources/I18n/es.txt) como `ca.txt` (o el idioma que quieras), traduce algunas líneas y
fuerza el idioma con `I18n.idiomaDelSistemaForzado = "ca"` ([I18n.gd:16](../../scripts/I18n/I18n.gd#L16)). ¿Qué pasa con las claves que no traduces?

### 1.3 Más tiempo en el arcade
*Capítulos: [12](12-arcade-y-efectos.md).*

Cambia `timeExtension` en [LevelManager.gd:1170](../../scripts/LevelManager.gd#L1170) para que cada nivel dé 60
segundos. Ejecuta `test_arcade.gd` y lee qué pruebas fallan: te dicen qué partes del juego dependían de ese valor.

### 1.4 Un sonido distinto
*Capítulos: [9](09-audio.md).*

Cambia el clip de la puerta en la escena del `AudioManager` por otro sonido del proyecto y baja el volumen del bus
`Door` en `default_bus_layout.tres`.

## Nivel 2: cambiar comportamiento

### 2.1 Muerte más rápida
*Capítulos: [4](04-tiempo-y-bucle.md), [7](07-el-personaje.md).*

El avance de cada fotograma está en `incrementoEnX` ([PlayerMovementCR.gd:549](../../scripts/PlayerMovementCR.gd#L549)).
Duplícalo. ¿Se rompe algo? Pista: el personaje se mueve celda a celda; si el avance de un fotograma se pasa de la
celda, hay que recortarlo.
Ejecuta `test_movimiento_jugador.gd`.

### 2.2 Demonios con prisa
*Capítulos: [8](08-elementos-y-enemigos.md).*

Haz que los demonios golpeados caigan al infierno el doble de rápido sin cambiar la subida de las gárgolas. ¿Dónde
tiene que ir el cambio, en `HellNPCBehaviour` o en `DemonBehaviour`? Justifica la respuesta con la jerarquía de
clases. Pista: `velocidadCaida`, [DemonBehaviour.gd:100](../../scripts/DemonBehaviour.gd#L100).

### 2.3 Un aviso al guardar
*Capítulos: [13](13-editor-de-niveles.md).*

En el editor, al guardar, muestra además cuántos demonios y santos tiene el nivel ("Guardado: 3 demonios, 1 santo"),
contándolos en `levelElements`.

### 2.4 Una opción nueva en preferencias
*Capítulos: [11](11-persistencia.md).*

Añade a `PlayerPrefs` una preferencia `MostrarFPS` (0 o 1) y haz que el contador de FPS de la partida solo se vea si
vale 1. Comprueba que se mantiene al cerrar y abrir el juego.

## Nivel 3: añadir cosas

### 3.1 Un elemento nuevo: el pincho
*Capítulos: [6](06-niveles.md), [8](08-elementos-y-enemigos.md).*

Crea un elemento "pincho" con código `K` en el CSV: un `Area2D` que, si el jugador entra, reinicia el nivel (como la
tecla R). Pasos:

1. Una escena `Spike.tscn` con un `Sprite2D`, un `Area2D` y su `CollisionShape2D`.
2. Un script que conecte `body_entered` y llame a la misma función que usa la recarga del nivel.
3. Leer `K` en [`dibujaNivel`](../../scripts/LevelManager.gd#L866) e instanciar la escena en esa celda.
4. Que `clearLevel` también lo borre (apúntalo en una lista del `LevelDTO`).
5. Una prueba con `AyudaPruebas.cargaNivel` que lo compruebe.

### 3.2 Una brocha nueva
*Capítulos: [13](13-editor-de-niveles.md).*

Añade el pincho del ejercicio anterior al editor: un valor más en el enum `Brush`, su botón en la paleta, su
conversión a `K` al guardar y de `K` al cargar.

### 3.3 Un efecto de pantalla
*Capítulos: [12](12-arcade-y-efectos.md).*

Haz que la cámara tiemble medio segundo cuando una roca cae al suelo. Pista: una corrutina con `await` que mueva el
`offset` de la `Camera2D` con valores aleatorios cada fotograma y lo devuelva a cero al acabar. ¿Cómo evitas que dos
temblores seguidos se pisen? (Mira el contador `_generacion` del [capítulo 4](04-tiempo-y-bucle.md).)

### 3.4 Un récord por nivel
*Capítulos: [11](11-persistencia.md).*

Guarda en el JSON de progreso el menor tiempo en que se ha completado cada nivel y muéstralo en el selector. Ten en
cuenta que los ficheros de progreso antiguos no tendrán ese campo: el código tiene que aceptarlos.

## Nivel 4: proyectos

### 4.1 Tu propio juego de rejilla
*Todos los capítulos.*

Empieza un proyecto nuevo de Godot y construye, desde cero, un juego de rejilla mínimo reutilizando las ideas de este:
niveles en CSV, un personaje que se mueve celda a celda con rayos, un elemento empujable y una puerta de salida. No
copies el código: vuelve a escribirlo, consultando los capítulos cuando te atasques.

### 4.2 Deshacer
*Capítulos: [7](07-el-personaje.md), [8](08-elementos-y-enemigos.md).*

Añade una tecla para deshacer el último movimiento. Pista: guarda una "foto" del estado (posiciones de personajes,
rocas y terreno, NPC vivos) cada vez que el jugador termina un paso, en una pila. Deshacer es sacar la última foto y
recolocar todo. ¿Qué pasa con las cosas que están cayendo en ese momento?

### 4.3 Generador de niveles
*Capítulos: [6](06-niveles.md), [14](14-escenas-generadas.md).*

Escribe un script de `tools/` que genere niveles al azar en formato CSV (con jugador, una puerta... ) y los guarde
como niveles de usuario. Después piensa cómo comprobar que un nivel generado se puede resolver.

---

Si haces alguno, añade su prueba en `tests/`: es la mejor forma de saber que funciona, y de que siga funcionando.

Vuelve al [índice](README.md) o consulta el [glosario](glosario.md).
