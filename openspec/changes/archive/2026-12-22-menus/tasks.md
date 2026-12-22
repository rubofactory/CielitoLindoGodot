# Tasks

Notas:
- `<U>` = `D:\Dev\Unity\Unity Projects\CielitoLindo27PC` (solo lectura), `<G>` = este proyecto, `<GD>` = `D:\Dev\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe`.
- Las pruebas headless se ejecutan con `<GD> --headless --path <G> --fixed-fps 50 --script res://tests/<prueba>.gd` y deben salir con código 0, sin errores ni avisos de recursos sin liberar.
- Las pruebas usan una carpeta de datos propia (`user://tests/<nombre>`), como las de `Main`, para no tocar el progreso ni las preferencias del jugador.
- Cada prueba nueva se comprueba con mutaciones del código que vigila (cambiar una constante o quitar una condición debe hacerla fallar), restaurando después el fichero.

## 1. Volcados y generador común (D1)

- [x] 1.1 Volcar en JSON con `dump_asset.py --json` `Logo`, `Title`, `Options`, `Language`, `DeleteProgress`, `InfoScrolled`, `Intro10`, `Intro20`, `Intro30` y `Prefabs/FondoCalaveras.prefab` a `.port/tmp/`. Verificar que existen los diez ficheros y que se leen con `JSON.parse_string`
- [x] 1.2 Mover a `tools/construccion_comun.gd` las funciones de `construir_main.gd` que también necesitan los menús: cámara, `TextMesh`, sprite, color, posición, tags, inactivos, owner y errores. Regenerar `Main.tscn` y verificar con `git diff` que solo cambian los UID, y que `test_main_escena`, `test_prefabs_main` y `test_capturas_main` siguen pasando
- [x] 1.3 Crear `tools/construir_menus.gd` con el prefab `scenes/prefabs/FondoCalaveras.tscn`: sprite con filtro lineal, escala 24,1795, alfa 0,4745 y detrás de todo. Añadir a `tests/test_prefabs_main.gd` (o a un `test_prefabs_menus.gd` nuevo) la comprobación de sus valores y verificar que pasa

## 2. Logo y retirada de Arranque (D6)

- [x] 2.1 Portar `LogoMaskFade.cs` a `scripts/LogoMaskFade.gd` y generar `scenes/Logo.tscn`: cámara de tamaño 5, logo, máscara negra y los autoloads que ya hay. Crear `tests/test_logo.gd`:
  - la opacidad baja 0,5 por segundo;
  - `PlayLogo` suena una sola vez al bajar de 0,7;
  - `Title` se pide 0,75 s después de llegar a 0, y una sola vez.

  Verificar que pasa
- [x] 2.2 Mover el atajo `--pantalla=` a `Logo.gd`, solo en ejecuciones de depuración, junto con `PantallaPedida` y su prueba, que sale de `test_escenas.gd`. Verificar que `godot --path . -- --pantalla=selector` abre el selector
- [x] 2.3 Cambiar `run/main_scene` a `Logo.tscn`. Hacer que `SceneManager` cargue `Title` con `InTitle` y un aviso cuando falte la escena pedida, y borrar `Arranque.gd` y `Arranque.tscn`. Adaptar `test_escenas`, `test_cambio_nivel`, `test_selector`, `test_transiciones`, `test_dibujo_nivel` y `test_victoria`, que ahora llegan a `Title` (con un `Title` mínimo provisional hasta el grupo 3 si hace falta). Verificar que todas pasan y que `grep -r Arranque scripts scenes tests` no encuentra nada

## 3. Título y navegación (D2, D3, D4)

- [x] 3.1 Portar a `scripts/` los componentes de las opciones: `MenuItemPCBehaviour`, `MenuItemI18n`, `LevelNumber`, `DisableInLiteVersion`, `FreeBannerBehaviour`, `DebugMode`, `BotonCargarEscena`, `ApplicationQUIT`, `PlayAudioForScene` y `OpenCourtainsOnSceneLoad`. El `OnMouseDown` va sobre `Area2D`, solo si el collider está activo. Verificar que cargan sin errores con `validate_resources.gd`
- [x] 3.2 Generar `scenes/Title.tscn`: textos con la fuente ELRIOTT2 y sus colores, rótulo "Lite" girado 14,38°, `CurtainsManager` con sus cortinas, fondo y el nodo `MenuItemRoll`. Verificar con una captura que la disposición coincide con el volcado (posiciones y escalas)
- [x] 3.3 Portar `MenuItemRoll.cs` a `scripts/MenuItemRoll.gd` como nodo de `Title` que sobrevive a los cambios de escena (D2). Crear `tests/test_menu_titulo.gd`:
  - recorrido circular arriba y abajo, completo y Lite;
  - espera de 0,25 s y eje mantenido;
  - `PlayMenuClip` en cada acción;
  - cada activación con su estado, `arcadeMode`, telón, escena y espera (0,5 s a `Intro10`; 1 s a `Main` en continuar, selector, arcade y editor; 0,25 s a `Options` e `InfoScrolled`) y con el `currentMenuItem` resultante;
  - `D` solo con empezar activo;
  - `Enter` en el logo no hace nada.

  Verificar que pasa
- [x] 3.4 Añadir a `test_menu_titulo.gd`:
  - texto de empezar o continuar con el progreso a 1 y a 20, en dos idiomas;
  - lectura de `CurrentUserLevel`;
  - latido de la opción activa (escala de 1 a 1,1 a 0,08 por segundo, y la anterior vuelve a su tamaño);
  - música del título que no se reinicia;
  - telón que se abre solo con `loadSceneFromGame`;
  - `Escape` que cierra el juego;
  - salir de `Main` con `Escape` y con `Q` llega al título con la opción correcta sin cerrar el juego.

  Verificar que pasa

## 4. Opciones, idioma, resolución y borrar progreso (D3, D4, D5)

- [x] 4.1 Portar `EscapeGotoScene.cs` y generar `scenes/Options.tscn`. Crear `tests/test_menu_opciones.gd` con:
  - recorrido circular de las cuatro opciones;
  - idioma, borrar progreso y volver, con su escena, estado y `currentMenuItem`;
  - `Escape` inmediato al título con opciones.

  Verificar que pasa
- [x] 4.2 Portar `ResolutionSettings.cs` y `ResolutionMenuItemText.cs`:
  - aplicación al arrancar desde el `_ready` de `GameManager`;
  - `content_scale_size` según D5;
  - texto con la etiqueta traducida.

  Añadir a `test_menu_opciones.gd`: escalas y redondeo par para 1920×1080 y para un tamaño impar, recorrido circular hacia delante y hacia atrás, preferencia guardada, valor fuera de rango ajustado y texto actualizado. Verificar que pasa
- [x] 4.3 Portar `LanguageSelectionListener.cs` y generar `scenes/Language.tscn`. Añadir a `test_menu_opciones.gd`:
  - toda la rejilla de navegación (arriba, abajo y lados, incluidas las opciones que no responden a los lados);
  - cada idioma guardado en `Language`, con los textos recargados, el título 0,25 s después y empezar seleccionado;
  - volver y `Escape` a opciones con idioma, sin cambiar el idioma.

  Verificar que pasa
- [x] 4.4 Portar `BorrarProgresoListener.cs` y generar `scenes/DeleteProgress.tscn`. Añadir a `test_menu_opciones.gd`:
  - empieza en "No";
  - los lados alternan y arriba y abajo no hacen nada;
  - "No" vuelve a opciones a los 0,25 s y el progreso queda intacto;
  - "Sí" borra el progreso a los 0,5 s, conserva los niveles de usuario y lleva al título con empezar;
  - `Escape` a opciones con borrar progreso.

  Verificar que pasa
- [x] 4.5 Comprobar con ventana `Main` y `Options` a las cuatro escalas (capturas en el scratchpad): imagen ampliada a pantalla completa, bandas 1.85:1 y textos de `KeyControlCanvas` en su sitio. Anotar en `.port/notas.md` lo que difiera de Unity

## 5. Créditos e introducción (D1, D3)

- [x] 5.1 Portar `RollingText.cs` y `PlayAudioForInfoScene.cs` y generar `scenes/InfoScrolled.tscn`, con textos traducidos, adornos animados, bandas negras y música. Crear `tests/test_creditos_intro.gd`:
  - el bloque empieza en −11 y sube 1,2 u/s;
  - vuelve a −11 al pasar de 34;
  - suena `PlayLevelEditorMusic`;
  - `Enter` lleva al título a los 0,25 s con info;
  - `Escape` lleva al título al momento con info.

  Verificar que pasa
- [x] 5.2 Portar `HistoryModeInput.cs` (sin la parte táctil) y `StoryTextI18n.cs`, y generar `Intro10`, `Intro20` e `Intro30` con su imagen y el texto en un `CanvasLayer`. Añadir a `test_creditos_intro.gd`:
  - el texto empieza a 1 s y avanza una letra cada 0,07 s;
  - `Enter` carga la siguiente a los 0,5 s, una sola vez;
  - la cadena hasta `Main` en `InGame` y nivel 1;
  - `Escape` en cada pantalla lleva al título con empezar.

  Verificar que pasa

## 6. Verificación frente al original

- [x] 6.1 Abrir el original con el MCP de Unity (solo Play, sin guardar) y comprobar si un clic con el cursor bloqueado en `Options` cambia la resolución. Ajustar D4 y su prueba al resultado y anotarlo en `.port/notas.md`
- [x] 6.2 Crear `tests/test_capturas_menus.gd` (con ventana) con capturas de logo, título (completa y Lite), opciones, idioma, borrar progreso, créditos y las tres intros, en castellano y en inglés. Compararlas con capturas de Unity de las mismas pantallas y corregir las diferencias visibles. Verificar que el usuario revisa la comparación
- [x] 6.3 Recorrido completo con ventana: abrir el juego, pasar el logo, cambiar el idioma, volver, borrar el progreso, ver los créditos, empezar el modo historia pasando las tres intros, salir con `Q` al título y cerrar con `Escape`. Verificar que no hay errores en la salida y que el usuario lo da por bueno frente a la versión Unity
- [x] 6.4 Actualizar `.port/notas.md`: quitar la sección "Escena principal provisional", documentar el generador de menús, `MenuItemRoll` como nodo persistente, la escala de resolución, el atajo `--pantalla` en `Logo` y el desvío de escenas no portadas a `Title`. Ejecutar todas las pruebas de `tests/` y verificar que pasan

## Workflow follow-up

- Archivar el cambio con `openspec archive menus` cuando el usuario haya revisado las capturas y el recorrido, y crear la spec principal `menus-navigation` y el requisito nuevo de `display`.
