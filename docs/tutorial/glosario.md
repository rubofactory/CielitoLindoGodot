# Glosario

Términos de Godot, de desarrollo de videojuegos y de este proyecto que aparecen en el tutorial. Entre paréntesis, el
capítulo donde se explican con más detalle.

| Término | Significado |
|---|---|
| **`_draw`** | Función de un `CanvasItem` donde se dibuja a mano (líneas, rectángulos, texturas). Se vuelve a llamar con `queue_redraw()` ([12](12-arcade-y-efectos.md)). |
| **`_physics_process`** | Función que Godot llama a ritmo fijo (aquí 50 veces por segundo), para física y lógica que no debe depender de los FPS ([4](04-tiempo-y-bucle.md)). |
| **`_process`** | Función que Godot llama una vez por fotograma dibujado ([4](04-tiempo-y-bucle.md)). |
| **`_ready`** | Función que se llama cuando el nodo y todos sus hijos han entrado en el árbol ([2](02-conceptos-de-godot.md)). |
| **`await`** | Palabra de GDScript que pausa una función hasta que se emite una señal; con ella se escriben corrutinas ([4](04-tiempo-y-bucle.md)). |
| **Arcade** | Modo de juego con tiempo límite que se recarga al pasar cada nivel ([12](12-arcade-y-efectos.md)). |
| **`Area2D`** | Nodo que detecta qué cuerpos o áreas se solapan con él, sin chocar ([8](08-elementos-y-enemigos.md)). |
| **Autoload** | Script o escena que Godot carga al arrancar y mantiene durante toda la ejecución, accesible por su nombre desde cualquier sitio ([3](03-arquitectura.md)). |
| **BOM** | Carácter invisible U+FEFF que algunos editores ponen al principio de los ficheros de texto ([16](16-exportar.md)). |
| **Bus de audio** | Canal del mezclador por el que pasan sonidos, con su volumen y efectos ([9](09-audio.md)). |
| **`CanvasLayer`** | Capa de dibujo independiente de la cámara, para interfaces ([10](10-interfaz-y-menus.md)). |
| **`CanvasModulate`** | Nodo que tiñe todo lo que se dibuja en su lienzo ([12](12-arcade-y-efectos.md)). |
| **Celda** | Casilla de la rejilla del nivel: 2 × 2 unidades de Unity, 32 × 32 píxeles ([6](06-niveles.md)). |
| **Co-jugador** | El segundo personaje, que se controla alternando el control con la guadaña ([7](07-el-personaje.md)). |
| **Corrutina** | Función que se ejecuta repartida en varios fotogramas, pausándose con `await` ([4](04-tiempo-y-bucle.md)). |
| **CSV** | Fichero de texto con valores separados por comas; aquí, el formato de los niveles ([6](06-niveles.md)). |
| **Delta** | Tiempo transcurrido desde el fotograma anterior, en segundos ([4](04-tiempo-y-bucle.md)). |
| **Determinista** | Que con la misma entrada da siempre el mismo resultado; necesario para las pruebas ([15](15-pruebas.md)). |
| **Doble de prueba** | Objeto falso que sustituye a uno real en una prueba y apunta lo que le piden ([15](15-pruebas.md)). |
| **`DontDestroyOnLoad`** | En Unity, objeto que sobrevive al cambio de escena; aquí se imita colgándolo del `root` ([3](03-arquitectura.md)). |
| **Duck typing** | Llamar a un método sin comprobar la clase del objeto: si lo tiene, funciona ([15](15-pruebas.md)). |
| **Editor de niveles** | Herramienta dentro del juego para crear niveles de usuario ([13](13-editor-de-niveles.md)). |
| **Escena** | Árbol de nodos guardado en un fichero `.tscn` que se puede instanciar ([2](02-conceptos-de-godot.md)). |
| **Espía** | Doble de prueba que, además de sustituir, registra las llamadas; aquí, los de sonido ([15](15-pruebas.md)). |
| **Etiqueta de característica** | *Feature tag*: nombre que activa una exportación o el motor (`windows`, `cielito_lite`) y se consulta con `OS.has_feature` ([16](16-exportar.md)). |
| **Exportar** | Convertir el proyecto en un ejecutable para distribuirlo ([16](16-exportar.md)). |
| **Fotograma** | Cada imagen que dibuja el juego; también cada vuelta del bucle principal ([4](04-tiempo-y-bucle.md)). |
| **GDScript** | Lenguaje de programación de Godot, parecido a Python ([2](02-conceptos-de-godot.md)). |
| **Grupo** | Etiqueta que se pone a nodos para encontrarlos todos a la vez; equivale a los *tags* de Unity ([2](02-conceptos-de-godot.md)). |
| **Headless** | Ejecutar Godot sin ventana ni sonido (`--headless`) ([14](14-escenas-generadas.md)). |
| **I18n** | Internacionalización: soporte de varios idiomas ([10](10-interfaz-y-menus.md)). |
| **Instancia** | Copia de una escena colocada en el árbol ([2](02-conceptos-de-godot.md)). |
| **Integrador** | Fórmula que avanza posición y velocidad en cada paso de tiempo; aquí, Euler semi-implícito ([8](08-elementos-y-enemigos.md)). |
| **JSON** | Formato de texto para datos estructurados; aquí, el progreso del jugador ([11](11-persistencia.md)). |
| **`LevelDTO`** | Objeto que agrupa todo lo instanciado en el nivel actual, para encontrarlo y borrarlo ([6](06-niveles.md)). |
| **Lite** | Versión gratuita del juego: 50 niveles y sin editor ([16](16-exportar.md)). |
| **Lote** | Grupo de cambios que se aplica de una vez para ahorrar trabajo ([13](13-editor-de-niveles.md)). |
| **Máquina de estados** | Modelo en el que algo está en un estado y pasa a otro según reglas; aquí, las animaciones del personaje y el estado del juego ([7](07-el-personaje.md), [3](03-arquitectura.md)). |
| **Modelo y vista** | Separación entre los datos (modelo) y lo que se dibuja a partir de ellos (vista) ([13](13-editor-de-niveles.md)). |
| **Nodo** | Pieza básica de Godot; todo es un árbol de nodos ([2](02-conceptos-de-godot.md)). |
| **NPC** | *Non-player character*: personaje que no controla el jugador (demonios, gárgolas, santos) ([8](08-elementos-y-enemigos.md)). |
| **Override** | Valor que sustituye a otro: en una instancia, a los de su escena; en `project.godot`, al base para una etiqueta ([14](14-escenas-generadas.md), [16](16-exportar.md)). |
| **`owner`** | Nodo dueño de otro dentro de una escena; solo se guardan los nodos con `owner` ([14](14-escenas-generadas.md)). |
| **`PackedScene`** | Recurso que contiene una escena lista para instanciar o guardar ([14](14-escenas-generadas.md)). |
| **Pack (`.pck`)** | Fichero con los recursos del juego exportado ([16](16-exportar.md)). |
| **Plantilla de exportación** | Ejecutable del motor sin editor sobre el que se monta el juego exportado ([16](16-exportar.md)). |
| **`PlayerPrefs`** | Preferencias del jugador (idioma, resolución...); aquí con `ConfigFile` ([11](11-persistencia.md)). |
| **Pool de objetos** | Reutilizar objetos desactivados en vez de crearlos y destruirlos ([13](13-editor-de-niveles.md)). |
| **Port** | Versión de un programa rehecha para otra plataforma o motor ([1](01-el-proyecto.md)). |
| **Preset** | Configuración de exportación con nombre ([16](16-exportar.md)). |
| **`process_mode`** | Propiedad que decide si un nodo se procesa (por ejemplo, desactivado o en pausa) ([3](03-arquitectura.md)). |
| **`process_priority`** | Orden en que se procesan los nodos en un fotograma; menor va antes ([4](04-tiempo-y-bucle.md)). |
| **Rayo** | Consulta de física que busca qué hay en una línea (`intersect_ray`) ([7](07-el-personaje.md)). |
| **Recurso** | Dato que Godot sabe cargar y guardar: texturas, sonidos, escenas, scripts ([2](02-conceptos-de-godot.md)). |
| **RuleTile** | Tile que elige su imagen según sus vecinos ([6](06-niveles.md)). |
| **`SceneTree`** | El árbol de nodos en ejecución y su bucle principal; un script que lo extiende es un programa ([14](14-escenas-generadas.md)). |
| **Señal** | Aviso que emite un nodo y que otros pueden escuchar ([2](02-conceptos-de-godot.md)). |
| **Singleton** | Objeto del que solo hay uno, accesible desde todo el código ([3](03-arquitectura.md)). |
| **`TileMapLayer`** | Nodo que dibuja una rejilla de tiles ([6](06-niveles.md)). |
| **Unidad de Unity** | Medida de posición del original: 16 píxeles, con Y hacia arriba ([1](01-el-proyecto.md)). |
| **`user://`** | Carpeta de datos del usuario donde el juego puede escribir ([11](11-persistencia.md)). |
| **`res://`** | Carpeta del proyecto; en el juego exportado, de solo lectura ([2](02-conceptos-de-godot.md)). |
| **Zona muerta** | Margen alrededor del centro de un stick en el que el movimiento se ignora ([5](05-entrada.md)). |

Vuelve al [índice](README.md).
