# menus-navigation Specification

## Purpose

Describe el recorrido del jugador por las pantallas fuera de la partida: logo, título, opciones, idioma, resolución, borrar progreso, créditos e introducción. También cómo se manejan con el teclado y cuánto tarda cada transición.

## Requirements

### Requirement: Pantalla del logo
El juego SHALL empezar en la pantalla del logo. Una máscara negra que lo cubre SHALL desvanecerse perdiendo 0,5 de opacidad por segundo. El sonido del logo SHALL dispararse cuando la opacidad baje de 0,7. Cuando llegue a cero, el título SHALL cargarse 0,75 s después.

#### Scenario: Abrir el juego
- **WHEN** el jugador lanza el juego
- **THEN** el logo aparece desde negro en unos 2 s, suena el sonido del logo y unos 0,75 s después se ve el título

#### Scenario: Sonido del logo una sola vez
- **WHEN** la máscara pasa de opacidad 0,7 a 0
- **THEN** el sonido del logo se dispara una sola vez

### Requirement: Opciones del título
El título SHALL mostrar, de arriba abajo: empezar o continuar, seleccionar nivel, modo arcade, editor de niveles, opciones e info, con los textos en el idioma activo. Al entrar en el título por primera vez SHALL estar seleccionada empezar o continuar; al volver de otra pantalla, la opción que esa pantalla indique.

#### Scenario: Primera vez en el título
- **WHEN** el título aparece tras el logo
- **THEN** la opción activa es empezar o continuar

### Requirement: Texto de empezar o continuar
Al mostrarse el título, el juego SHALL leer el último nivel cargado del progreso. Si es el 1, la primera opción SHALL decir que empieza el modo historia; si es mayor, que continúa en ese nivel. El último nivel de usuario guardado como preferencia SHALL recuperarse en ese momento.

#### Scenario: Partida nueva
- **WHEN** no hay progreso guardado
- **THEN** la primera opción dice "- Empezar el modo historia -" (en castellano)

#### Scenario: Partida empezada
- **WHEN** el último nivel cargado es el 20
- **THEN** la primera opción dice "- Continuar en nivel 20 -" (en castellano)

### Requirement: Recorrido circular del título
Las flechas arriba y abajo, o el eje vertical más allá de 0,5, SHALL mover la opción activa del título de forma circular. En la versión Lite el recorrido SHALL saltarse el editor de niveles.

#### Scenario: De info a empezar
- **WHEN** la opción activa es info y el jugador pulsa la flecha abajo
- **THEN** la opción activa pasa a empezar o continuar

#### Scenario: De empezar a info
- **WHEN** la opción activa es empezar o continuar y el jugador pulsa la flecha arriba
- **THEN** la opción activa pasa a info

#### Scenario: Versión Lite
- **WHEN** en la versión Lite la opción activa es modo arcade y el jugador pulsa la flecha abajo
- **THEN** la opción activa pasa a opciones

### Requirement: Ritmo de las acciones de menú
Entre dos acciones de menú aceptadas SHALL pasar más de 0,25 s. Cuenta como acción cualquier flecha, el eje vertical u horizontal más allá de 0,5, `Enter`, el `Enter` del teclado numérico o el botón principal, y cada una reinicia la espera. Mantener pulsado el eje o la flecha izquierda SHALL repetir la acción cada 0,25 s.

#### Scenario: Dos pulsaciones seguidas
- **WHEN** el jugador pulsa la flecha abajo dos veces en 0,1 s
- **THEN** la opción activa avanza una sola posición

#### Scenario: Eje mantenido
- **WHEN** el jugador mantiene el eje vertical hacia abajo durante 1 s
- **THEN** la opción activa avanza una posición cada 0,25 s, aproximadamente

### Requirement: Sonido de menú
Cada movimiento de la opción activa y cada activación de una opción SHALL sonar con el sonido de menú.

#### Scenario: Mover la selección
- **WHEN** el jugador pulsa la flecha abajo en el título
- **THEN** suena el sonido de menú

### Requirement: Latido de la opción activa
La opción activa SHALL crecer y encoger sin parar entre su tamaño normal y 1,1 veces ese tamaño, a 0,08 unidades de escala por segundo. Las demás opciones SHALL verse a su tamaño normal.

#### Scenario: Cambio de opción
- **WHEN** la opción activa pasa de seleccionar nivel a modo arcade
- **THEN** seleccionar nivel vuelve a su tamaño normal y modo arcade empieza a latir

### Requirement: Empezar o continuar
Activar empezar o continuar SHALL jugar en modo historia. Si el nivel actual es el 1, la introducción SHALL cargarse 0,5 s después. Si es mayor, el telón SHALL cerrarse y la partida en ese nivel SHALL empezar 1 s después.

#### Scenario: Empezar desde el nivel 1
- **WHEN** el nivel actual es el 1 y el jugador activa empezar
- **THEN** 0,5 s después se ve la primera pantalla de la introducción

#### Scenario: Continuar en el nivel 20
- **WHEN** el nivel actual es el 20 y el jugador activa continuar
- **THEN** se cierra el telón y empieza la partida en el nivel 20 sin introducción

### Requirement: Entrar en la partida desde el título
Activar seleccionar nivel, modo arcade o editor de niveles SHALL cerrar el telón y, 1 s después, entrar en la pantalla de juego en el estado de selector, de partida en modo arcade o de editor, respectivamente. Seleccionar nivel y editor SHALL dejar el modo arcade desactivado.

#### Scenario: Seleccionar nivel
- **WHEN** el jugador activa seleccionar nivel
- **THEN** se cierra el telón y 1 s después se ve el selector de niveles

#### Scenario: Modo arcade
- **WHEN** el jugador activa modo arcade
- **THEN** se cierra el telón y 1 s después empieza la partida con el modo arcade activado

### Requirement: Ir a opciones y a créditos
Activar opciones SHALL cargar la pantalla de opciones 0,25 s después, con idioma seleccionado. Activar info SHALL cargar los créditos 0,25 s después.

#### Scenario: Abrir opciones
- **WHEN** el jugador activa opciones en el título
- **THEN** 0,25 s después se ve la pantalla de opciones con idioma resaltado

### Requirement: Cerrar el juego desde el título
`Escape` en el título SHALL cerrar el juego.

#### Scenario: Salir
- **WHEN** el jugador pulsa `Escape` en el título
- **THEN** el juego se cierra

### Requirement: Modo de depuración desde el título
Con empezar o continuar como opción activa en el título, la tecla `D` SHALL encender o apagar el modo de depuración.

#### Scenario: Activar la depuración
- **WHEN** el modo de depuración está apagado, la opción activa es empezar y el jugador pulsa `D`
- **THEN** el modo de depuración queda encendido

### Requirement: Telón al volver al título
Si se llega al título desde la pantalla de juego con el telón cerrado, el telón SHALL abrirse al aparecer el título.

#### Scenario: Salir de la partida
- **WHEN** el jugador sale de la partida al título con `Q`
- **THEN** el título aparece tras el telón, que se abre

### Requirement: Música de los menús
El título SHALL poner la música de menú si no está sonando ya; si ya suena, SHALL seguir sin cortarse. Los créditos SHALL poner su propia música.

#### Scenario: Volver de opciones
- **WHEN** el jugador vuelve de opciones al título
- **THEN** la música de menú sigue sonando sin empezar de nuevo

#### Scenario: Ver los créditos
- **WHEN** el jugador abre los créditos
- **THEN** suena la música de los créditos

### Requirement: Título de la versión Lite
En la versión Lite, el título SHALL ocultar la opción del editor de niveles y mostrar el rótulo "Lite". En la versión completa, el rótulo no SHALL verse.

#### Scenario: Versión completa
- **WHEN** se abre el título de la versión completa
- **THEN** se ve la opción del editor de niveles y no se ve el rótulo "Lite"

### Requirement: Pantalla de opciones
Opciones SHALL ofrecer idioma, resolución, borrar progreso y volver, con recorrido circular. Idioma SHALL llevar a la pantalla de idioma con castellano seleccionado. Borrar progreso SHALL llevar a la confirmación con "No" seleccionado. Volver SHALL llevar al título con opciones seleccionada. Cada carga SHALL hacerse 0,25 s después.

#### Scenario: Volver desde opciones
- **WHEN** el jugador activa volver en opciones
- **THEN** aparece el título con la opción de opciones resaltada

#### Scenario: Recorrido circular
- **WHEN** la opción activa es volver y el jugador pulsa la flecha abajo
- **THEN** la opción activa pasa a idioma

### Requirement: Resolución en opciones
La opción de resolución SHALL mostrar el ancho y el alto de la resolución actual ("- Resolución: 1920x1080 -" en castellano). Derecha o `Enter` SHALL pasar a la escala siguiente, y la flecha izquierda a la anterior. El texto SHALL actualizarse al momento.

#### Scenario: Bajar la resolución
- **WHEN** el escritorio es de 1920×1080, la escala es la completa y el jugador pulsa `Enter` sobre resolución
- **THEN** el texto pasa a "- Resolución: 1440x810 -"

### Requirement: Pantalla de idioma
La pantalla de idioma SHALL ofrecer castellano arriba; portugués y francés en una columna e italiano e inglés en otra; y volver abajo. Arriba y abajo SHALL recorrerla así: castellano, portugués, francés, volver, castellano, y desde italiano, inglés y volver. Izquierda y derecha SHALL cambiar de columna en la misma fila.

#### Scenario: Cambio de columna
- **WHEN** la opción activa es portugués y el jugador pulsa la flecha derecha
- **THEN** la opción activa pasa a italiano

#### Scenario: Subir desde inglés
- **WHEN** la opción activa es inglés y el jugador pulsa la flecha arriba
- **THEN** la opción activa pasa a italiano

### Requirement: Elegir un idioma
Activar un idioma SHALL guardarlo como preferencia, recargar los textos y, 0,25 s después, volver al título con empezar o continuar seleccionada. Volver SHALL regresar a opciones con idioma seleccionado sin cambiar el idioma.

#### Scenario: Cambiar a francés
- **WHEN** el jugador elige francés
- **THEN** vuelve al título, todos los textos están en francés y el idioma se recuerda al reiniciar el juego

### Requirement: Confirmación de borrar progreso
La confirmación SHALL mostrar un aviso y las opciones "Sí" y "No", y empezar con "No" seleccionado. Izquierda y derecha SHALL alternar entre ellas; arriba y abajo no SHALL hacer nada. "No" SHALL volver a opciones 0,25 s después, con borrar progreso seleccionado. "Sí" SHALL, 0,5 s después, borrar el progreso y volver al título con empezar seleccionado.

#### Scenario: Confirmar el borrado
- **WHEN** el jugador ha resuelto 12 niveles, elige "Sí" y lo activa
- **THEN** el progreso se borra y el título ofrece empezar el modo historia

#### Scenario: Cancelar
- **WHEN** el jugador activa "No"
- **THEN** vuelve a opciones con borrar progreso resaltado y el progreso sigue intacto

### Requirement: Créditos
Los créditos SHALL mostrar los textos traducidos subiendo a 1,2 unidades por segundo desde 11 unidades por debajo del centro. Al pasar de 34 unidades, SHALL volver a empezar desde abajo. `Enter` SHALL volver al título 0,25 s después con info seleccionada.

#### Scenario: Salir de los créditos
- **WHEN** el jugador pulsa `Enter` en los créditos
- **THEN** 0,25 s después vuelve al título con info resaltada

### Requirement: Introducción
La introducción SHALL constar de tres pantallas, cada una con una imagen y un texto traducido. El texto SHALL aparecer letra a letra, empezando 1 s después de abrirse la pantalla, a una letra cada 0,07 s. `Enter` o el botón principal SHALL cargar la pantalla siguiente 0,5 s después, aunque el texto no haya terminado. Tras la tercera SHALL empezar la partida en el nivel 1.

#### Scenario: Ver la introducción
- **WHEN** el jugador empieza el modo historia y pulsa `Enter` en las tres pantallas
- **THEN** empieza la partida en el nivel 1

#### Scenario: Una sola carga por pantalla
- **WHEN** el jugador pulsa `Enter` dos veces seguidas en la primera pantalla
- **THEN** se carga una sola vez la segunda pantalla

### Requirement: Escape en los menús
`Escape` SHALL llevar al momento, sin espera ni telón, a la pantalla anterior con la opción de la que se vino seleccionada. Desde opciones, al título con opciones. Desde idioma, a opciones con idioma. Desde borrar progreso, a opciones con borrar progreso. Desde créditos, al título con info. Desde la introducción, al título con empezar.

#### Scenario: Escape en idioma
- **WHEN** el jugador pulsa `Escape` en la pantalla de idioma
- **THEN** aparece opciones con idioma resaltado y el idioma no cambia

#### Scenario: Escape en la introducción
- **WHEN** el jugador pulsa `Escape` en la segunda pantalla de la introducción
- **THEN** aparece el título con empezar o continuar resaltada

### Requirement: Final del modo historia
La pantalla final del modo historia SHALL mostrar una imagen y el texto de despedida de la versión (el de la versión de pago o el de la gratuita, que invita a comprar la completa), traducido. El texto SHALL aparecer letra a letra como en la introducción: empieza 1 s después de abrirse la pantalla, a una letra cada 0,07 s.

#### Scenario: Final de la versión de pago
- **WHEN** se abre la pantalla final en la versión de pago con el idioma en castellano
- **THEN** el texto "Has sido una buena ayuda y Muerte puede volver a la fiesta. ¡Gracias por jugar!" aparece letra a letra

#### Scenario: Final de la versión gratuita
- **WHEN** se abre la pantalla final de la versión gratuita
- **THEN** el texto invita a comprar la versión completa

### Requirement: Salir del final del modo historia
En la pantalla final del modo historia, `Enter` o el botón principal SHALL cargar el título 0,5 s después, una sola vez, aunque el texto no haya terminado. `Escape` no SHALL hacer nada en esta pantalla.

#### Scenario: Enter en el final
- **WHEN** el jugador pulsa `Enter` en la pantalla final
- **THEN** 0,5 s después aparece el título

#### Scenario: Escape en el final
- **WHEN** el jugador pulsa `Escape` en la pantalla final
- **THEN** la pantalla final sigue abierta
