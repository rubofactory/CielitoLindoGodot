# Equivalencias Unity (C#) -> Godot 4 (GDScript)

Revisa `gotchas.md` para cada fila marcada con ⚠.

## Ciclo de vida de MonoBehaviour

| Unity | Godot | Notas |
|---|---|---|
| `Awake()` | `_init()` (sin acceso al árbol) o `_enter_tree()` | ⚠ Si Awake usa otros nodos, usa `_ready()` y revisa el orden. |
| `Start()` | `_ready()` | ⚠ `_ready` va de hijos a padres; Start de Unity, tras todos los Awake. |
| `Update()` | `_process(delta)` | |
| `FixedUpdate()` | `_physics_process(delta)` | Ajusta `physics_ticks_per_second` = 1 / Fixed Timestep. |
| `LateUpdate()` | `_process` con `process_priority` alto, o `call_deferred` | |
| `OnEnable()/OnDisable()` | `_enter_tree()/_exit_tree()` o una señal propia al cambiar activo | ⚠ `SetActive` no tiene equivalente directo. |
| `OnDestroy()` | `_exit_tree()` o `_notification(NOTIFICATION_PREDELETE)` | |
| `OnApplicationQuit()` | `_notification(NOTIFICATION_WM_CLOSE_REQUEST)` | Activa `get_tree().auto_accept_quit` si hace falta controlar el cierre. |
| `OnApplicationFocus/Pause` | `NOTIFICATION_APPLICATION_FOCUS_IN/OUT` | |
| `OnGUI()` | Nodos Control o `_draw()` | |
| `OnDrawGizmos()` | No se porta (editor). | |

## Objetos y jerarquía

| Unity | Godot |
|---|---|
| `GameObject` + componentes | Nodo raíz del tipo del componente principal + hijos para los demás |
| Prefab | `PackedScene` (`.tscn`); `Instantiate(p)` -> `p.instantiate()` + `add_child()` |
| `Instantiate(p, pos, rot, parent)` | `var n = p.instantiate(); parent.add_child(n); n.global_position = ...` (añádelo **antes** de fijar `global_position`) |
| `Destroy(go)` / `Destroy(go, t)` | `queue_free()` / `get_tree().create_timer(t).timeout.connect(n.queue_free)` ⚠ |
| `DestroyImmediate` | `free()` |
| `gameObject.SetActive(b)` | `visible = b` + `process_mode = PROCESS_MODE_DISABLED/INHERIT` + desactivar colisiones ⚠ |
| `activeSelf` / `activeInHierarchy` | campo propio / `is_visible_in_tree()` |
| `GetComponent<T>()` | `get_node("Hijo")`, `$Hijo`, `%Unico`, o el propio nodo si el script está en él |
| `GetComponentInChildren<T>()` | `find_children("*", "Clase", true, false)` |
| `GameObject.Find("n")` | `get_tree().root.find_child("n", true, false)` (lento: cachea) |
| `FindWithTag` / `FindGameObjectsWithTag` | grupos: `get_tree().get_first_node_in_group(tag)` / `get_nodes_in_group(tag)` |
| `FindObjectOfType<T>()` | grupo o autoload; o recorrer `get_tree().root` |
| `CompareTag("x")` | `is_in_group("x")` |
| `transform.parent` / `SetParent(p)` | `get_parent()` / `reparent(p)` |
| `transform.GetChild(i)` / `childCount` | `get_child(i)` / `get_child_count()` |
| `DontDestroyOnLoad` (singleton) | Autoload (Project Settings > Globals) |
| `name` | `name` (StringName; ⚠ Godot renombra si hay duplicados entre hermanos) |

## Transform (2D)

PPU = píxeles por unidad del mundo. Ver `asset-conversion.md` para el detalle.

| Unity | Godot |
|---|---|
| `transform.position` (x, y) | `global_position = Vector2(x * PPU, -y * PPU)` |
| `transform.localPosition` | `position` (misma conversión) |
| `transform.eulerAngles.z` (grados, antihorario) | `rotation = -deg_to_rad(z)` / `rotation_degrees = -z` |
| `transform.localScale` | `scale` (x, y iguales); escala negativa en x: `scale.x = -1` o `flip_h` |
| `transform.Translate(v)` | `position += v` (convertido) |
| `Vector3.up` | `Vector2.UP` ⚠ en Godot es (0, -1) |
| `Vector2/3.Distance`, `Lerp`, `MoveTowards` | `a.distance_to(b)`, `a.lerp(b, t)`, `a.move_toward(b, d)` |
| `Quaternion.Euler(0,0,z)` | `-deg_to_rad(z)` |

## Corrutinas, tiempo e invocaciones

| Unity | Godot |
|---|---|
| `StartCoroutine(F())` + `IEnumerator F()` | `F()` declarada como función con `await`; llámala sin `await` para que corra "en paralelo" |
| `yield return null` | `await get_tree().process_frame`; en corrutinas de un nodo que se desactiva o se libera, mejor una señal propia emitida al empezar su `_process` (ver gotchas, "Vida de los objetos") |
| `yield return new WaitForSeconds(t)` | `await get_tree().create_timer(t).timeout` ⚠ (escala de tiempo) |
| `WaitForSecondsRealtime(t)` | `create_timer(t, true, false, true)` (ignore_time_scale) |
| `WaitForFixedUpdate` | `await get_tree().physics_frame` |
| `WaitForEndOfFrame` | `await RenderingServer.frame_post_draw` |
| `WaitUntil(cond)` | `while not cond: await get_tree().process_frame` |
| `yield return StartCoroutine(G())` | `await G()` |
| `StopCoroutine` / `StopAllCoroutines` | No existe: usa un contador de "generación" o una bandera que la corrutina comprueba tras cada `await` ⚠ |
| `Invoke("M", t)` | `get_tree().create_timer(t).timeout.connect(M)` |
| `InvokeRepeating("M", t0, dt)` | `Timer` (wait_time=dt, autostart tras t0) |
| `CancelInvoke` | detener el `Timer` / desconectar |
| `Time.deltaTime` | `delta` (o `get_process_delta_time()`) |
| `Time.fixedDeltaTime` | `1.0 / Engine.physics_ticks_per_second` |
| `Time.time` | `Time.get_ticks_msec() / 1000.0` (no se escala) ⚠ o acumular `delta` |
| `Time.timeScale` | `Engine.time_scale` |
| `Time.frameCount` | `Engine.get_process_frames()` |
| `Application.targetFrameRate` | `Engine.max_fps` |
| `QualitySettings.vSyncCount` | `DisplayServer.window_set_vsync_mode(...)` |

## Entrada

| Unity | Godot |
|---|---|
| `Input.GetKeyDown(KeyCode.X)` | `Input.is_action_just_pressed("accion")` (define la acción en InputMap con la misma tecla) |
| `Input.GetKey` / `GetKeyUp` | `is_action_pressed` / `is_action_just_released` |
| `Input.GetAxis("Horizontal")` | `Input.get_axis("izquierda", "derecha")` ⚠ sin suavizado (GetAxisRaw es lo exacto) |
| `Input.GetButtonDown("Submit")` | `ui_accept` o acción propia |
| `Input.anyKeyDown` | `_unhandled_input(e)` con `e.is_pressed() and not e.is_echo()` |
| `Input.mousePosition` | `get_viewport().get_mouse_position()` (Y hacia abajo) |
| `Input.touches`, joystick táctil | `InputEventScreenTouch/Drag`; `TouchScreenButton` |
| Input System (acciones) | InputMap con las mismas acciones |

## Física 2D

| Unity | Godot |
|---|---|
| `Rigidbody2D` Dynamic | `RigidBody2D` (o un integrador propio si no hay contactos: ver gotchas, Física) |
| `Rigidbody2D` Kinematic movido por código | `CharacterBody2D` o `AnimatableBody2D` |
| `Rigidbody2D` Static / collider sin rigidbody | `StaticBody2D` |
| Collider con `isTrigger` | `Area2D` + `CollisionShape2D` |
| `BoxCollider2D` (size, offset) | `CollisionShape2D` + `RectangleShape2D(size * PPU)`, `position = (offset.x, -offset.y) * PPU` |
| `CircleCollider2D` / `CapsuleCollider2D` / `PolygonCollider2D` | `CircleShape2D` / `CapsuleShape2D` / `CollisionPolygon2D` (puntos con Y invertida) |
| `OnTriggerEnter2D(c)` / `Exit` | `Area2D.body_entered` / `area_entered` / `body_exited` |
| `OnCollisionEnter2D` | `RigidBody2D` con `contact_monitor` + `body_entered`; o `get_slide_collision()` en CharacterBody2D |
| `Physics2D.Raycast(o, dir, dist, mask)` | `get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(o, o + dir * dist, mask))` ⚠ dirección Y, máscara, triggers |
| `Physics2D.Raycast` con `ContactFilter2D` / `RaycastAll` (todos los impactos) | repetir `intersect_ray` añadiendo a `exclude` el RID de cada collider encontrado, con un máximo; la distancia es `from.distance_to(hit.position)` |
| `Physics2D.OverlapBox/Circle/Point` | `intersect_shape` / `intersect_point` |
| `LayerMask` (bit n = capa n) | `collision_mask`: misma posición de bit (capa Unity n = capa Godot n+1 en el inspector) |
| `Physics2D.gravity` | `physics/2d/default_gravity` (px/s²: `9.81 * PPU`) y `default_gravity_vector` |
| `velocity` (u/s) | `linear_velocity` / `velocity` (px/s: × PPU, Y invertida) |

## Escenas, datos y persistencia

| Unity | Godot |
|---|---|
| `SceneManager.LoadScene("X")` | `get_tree().change_scene_to_file("res://.../X.tscn")` ⚠ diferido |
| `LoadSceneAsync` | `ResourceLoader.load_threaded_request` + `change_scene_to_packed` |
| `SceneManager.GetActiveScene().name` | `get_tree().current_scene.scene_file_path.get_file().get_basename()` |
| `sceneLoaded` | señal `get_tree().tree_changed` o un autoload que avisa tras cambiar |
| `Resources.Load<TextAsset>("a").text` | `FileAccess.get_file_as_string("res://.../a.txt")` ⚠ `.csv` |
| `Resources.Load<Sprite/GameObject>` | `load("res://...")` / `preload` |
| `Application.persistentDataPath` | `"user://"` (ruta real: `OS.get_user_data_dir()`) |
| `PlayerPrefs.SetInt/GetInt/...` | `ConfigFile` en `user://` (`set_value/get_value/save/load`), envuelto en un autoload |
| `File.ReadAllText/WriteAllText`, `File.Exists`, `File.Move` | `FileAccess`, `FileAccess.file_exists`, `DirAccess.rename_absolute` |
| `JsonUtility.ToJson/FromJson` | `JSON.stringify` / `JSON.parse_string` + conversión manual a la clase ⚠ |
| `BinaryFormatter` | No existe. Lee el formato a mano solo si hay que migrar partidas. |
| `Application.Quit()` | `get_tree().quit()` |
| `Application.platform`, `#if UNITY_STANDALONE` | `OS.get_name()`, `OS.has_feature("pc")` |
| `#if SIMBOLO` (define propio) | `OS.has_feature("simbolo")` con *feature tag* en el preset de exportación ⚠ evaluación en runtime |
| `Debug.isDebugBuild` | `OS.is_debug_build()` |
| `Debug.Log/LogWarning/LogError` | `print` / `push_warning` / `push_error` |
| `Application.systemLanguage` | `OS.get_locale_language()` |
| `Screen.width/height`, `SetResolution` | `get_viewport().get_visible_rect().size`, `DisplayServer.window_set_size` / `window_set_mode` |
| `Screen.fullScreen` | `DisplayServer.window_get_mode() == WINDOW_MODE_FULLSCREEN` |
| `Cursor.visible` | `Input.mouse_mode = Input.MOUSE_MODE_HIDDEN/VISIBLE` |

## Audio

| Unity | Godot |
|---|---|
| `AudioSource` (clip, loop, volume, pitch) | `AudioStreamPlayer` (2D: `AudioStreamPlayer2D`); loop en el import (`loop`) o en el stream |
| `PlayOneShot(clip)` | `AudioStreamPlayer` con `max_polyphony > 1` y `stream` cambiado, o un player temporal |
| `volume` (0..1) | `volume_db = linear_to_db(v)` |
| `AudioMixer` grupos | Buses (`default_bus_layout.tres`); `SetFloat("Vol", dB)` -> `AudioServer.set_bus_volume_db(idx, dB)` |
| `audio.time` | `get_playback_position()` / `play(from)` |

## Animación

| Unity | Godot |
|---|---|
| `Animator` + controller | `AnimationPlayer` (+ `AnimationLibrary` generada) y la máquina de estados en código, o `AnimationTree` |
| `animator.SetTrigger/SetBool/SetFloat` | variables en el script + función que decide el estado y llama `play()` |
| Transiciones del controller (sin exit time, duración 0) | tabla constante `{estado: [[destino, condiciones], ...]}` en el orden del controller; evaluar una vez por fotograma tras el código que pone los parámetros: primero `AnyState`, luego el estado actual; como mucho una transición por fotograma; el trigger lo consume la transición que lo usa |
| `AnyState` con `CanTransitionToSelf` | se evalúa antes que el estado actual; si el destino es el mismo estado, `stop()` + `play()` para reiniciar el clip |
| Reinicio del Animator al reactivar el objeto | en `NOTIFICATION_ENABLED`, volver al estado por defecto con los parámetros por defecto |
| `animator.Play("S")` | `anim_player.play("S")` |
| `animator.speed` | `speed_scale` |
| Eventos de animación | pista de métodos (la genera `convert_anims.py`) |
| `GetCurrentAnimatorStateInfo(0).IsName/normalizedTime` | `current_animation` / `current_animation_position / current_animation_length` |

## UI y texto

| Unity | Godot |
|---|---|
| `Canvas` (Screen Space Overlay) | `CanvasLayer` + `Control` a pantalla completa |
| `Canvas` World Space | `Control`/`Node2D` en el mundo |
| `CanvasScaler` | modo stretch del proyecto (`canvas_items`) y resolución base |
| `RectTransform` | anclas/offsets de `Control` (ver `asset-conversion.md`) |
| `Text` / `TextMeshPro` / `TextMesh` | `Label` (+ `LabelSettings`: fuente, tamaño, contorno, sombra) o `RichTextLabel` |
| `Image` / `RawImage` | `TextureRect` (`NinePatchRect` si es 9-slice) |
| `Button.onClick` | señal `pressed` |
| `CanvasGroup.alpha` | `modulate.a` del Control padre |
| `EventSystem` + navegación | foco de Godot (`focus_neighbor_*`, `grab_focus()`) |

## Lenguaje C# -> GDScript

| C# | GDScript |
|---|---|
| `enum E { A, B }` | `enum E { A, B }` (mismos valores; ⚠ si se guardan como int no reordenes) |
| `static` campos/métodos | `static var` / `static func` en un script con `class_name`, o autoload |
| `class DTO { ... }` (serializable) | `class_name DTO extends RefCounted` (o `Resource` si se guarda en `.tres`) |
| `struct` | ⚠ clase de valor -> en GDScript es referencia: copia explícita (`duplicate()`/constructor) donde el C# copiaba |
| `List<T>` / `Dictionary<K,V>` | `Array[T]` / `Dictionary[K, V]` (tipado en 4.4+) |
| `foreach (var x in xs)` | `for x in xs:` |
| `switch` | `match` |
| `x ? a : b` | `a if x else b` |
| `string.Format("{0}", a)` / `$"..."` | `"%s" % a` / `"{0}".format([a])` |
| `int.Parse` / `float.Parse` | `"12".to_int()` / `to_float()` ⚠ no lanza excepción, devuelve 0 |
| `try/catch` | no hay: comprueba códigos de error (`FileAccess.get_open_error()`) |
| `delegate`/`event`/`UnityEvent` | `signal` + `connect` / `emit` |
| `interface` | duck typing (`has_method`) o clase base |
| `abstract class` / `abstract` / `virtual` / `override` | clase base con `class_name` y métodos vacíos que la subclase redefine (no hay `abstract` ni `override`: basta con declarar la misma función). `base.Metodo()` es `super()` dentro del método o `super.Metodo()` |
| `protected virtual void Update()` en una jerarquía | la base implementa `_process` (señales comunes, como la de las corrutinas) y llama a un `Update()` que las subclases redefinen y que llama a `super()`: un `_process`/`_ready` redefinido en la subclase sustituye al de la base si no llama a `super()` |
| `protected set` | `var` pública; el "setter protegido" es convención documentada |
| `GetComponent<Base>()` sobre una jerarquía | `nodo is Base` / `nodo.has_method("Metodo")` |
| `const` / `readonly` | `const` / `var` |
| `Mathf.Clamp/Lerp/Abs/Floor` | `clamp/lerp/abs/floor` (`clampi`, `floori`... para int) |
| `Mathf.RoundToInt` | ⚠ no es `roundi`: redondeo bancario |
| `Random.Range(a, b)` | ⚠ int: `randi_range(a, b - 1)`; float: `randf_range(a, b)` |
| `Mathf.Approximately` | `is_equal_approx` |
| `(int)x` | `int(x)` (trunca hacia 0, igual que C#) |
| `a / b` con int | igual (división entera); ⚠ `%` con negativos: igual que C# (`fposmod` es otra cosa) |
| propiedades `get; set;` | `var x: set = _set_x, get = _get_x` |
| `?.` | `if obj: obj.f()` / `is_instance_valid(obj)` |
