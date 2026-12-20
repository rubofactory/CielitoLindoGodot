## ParticulasUnity y los efectos generados (elementos-de-nivel 3.1): ritmo de emisión, vida, velocidades dentro
## del cono, gravedad, tamaño a lo largo de la vida y borrado al morir la última partícula.
## Se avanza llamando a _process a mano con un paso fijo para que los resultados no dependan del reloj.
extends SceneTree

const DT := 0.02
var _fallos := 0


func _initialize() -> void:
	_explosion()
	_salpicon("res://scenes/prefabs/FX/SalpiconLava.tscn", 100.0, 8.0)
	_salpicon("res://scenes/prefabs/FX/SalpiconLava2.tscn", 40.0, 6.0)
	_semilla()
	if _fallos:
		print("test_particulas: %d FALLOS" % _fallos)
		quit(1)
	else:
		print("test_particulas: OK")
		quit()


func _comprueba(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("  FALLO: " + msg)


func _instancia(ruta: String, semilla: int = 1234) -> ParticulasUnity:
	var p: ParticulasUnity = load(ruta).instantiate()
	p.semilla = semilla
	root.add_child(p)
	p.set_process(false)
	return p


## Avanza n pasos de DT
func _avanza(p: ParticulasUnity, n: int) -> void:
	for i in n:
		p._process(DT)


func _explosion() -> void:
	var p := _instancia("res://scenes/prefabs/FX/TerrainExplosion2.tscn")
	# Ritmo: 150/s → 3 partículas por paso de 0,02 s
	_avanza(p, 1)
	_comprueba(p.particulas.size() == 3, "explosión: 3 partículas en el primer paso (%d)" % p.particulas.size())
	_avanza(p, 9)
	_comprueba(p.particulas.size() == 30, "explosión: 30 partículas en 0,2 s (%d)" % p.particulas.size())
	# Cono de 28,91° hacia +Z: proyectado en el plano, la velocidad va de 0 a 8·sen(28,91°) en cualquier dirección
	var maxima := 8.0 * sin(deg_to_rad(28.91))
	var mayor := 0.0
	var cuadrantes := {}
	for q in p.particulas:
		var v: Vector2 = q["vel"]
		mayor = maxf(mayor, v.length())
		cuadrantes[Vector2i(signi(int(signf(v.x))), signi(int(signf(v.y))))] = true
		_comprueba(v.length() <= maxima + 1e-4, "explosión: velocidad %s fuera del cono" % v)
		_comprueba((q["pos"] as Vector2).length() < 0.01 + v.length() * 0.2, "explosión: nace en el centro")
	_comprueba(mayor > maxima * 0.8, "explosión: hay partículas cerca del borde del cono (%f)" % mayor)
	_comprueba(cuadrantes.size() == 4, "explosión: sale en todas las direcciones")
	# Sin gravedad: la velocidad no cambia y la posición avanza en línea recta
	var q0: Dictionary = p.particulas[0]
	var v0: Vector2 = q0["vel"]
	var pos0: Vector2 = q0["pos"]
	_avanza(p, 1)
	_comprueba((q0["vel"] as Vector2).is_equal_approx(v0), "explosión: sin gravedad")
	_comprueba((q0["pos"] as Vector2).is_equal_approx(pos0 + v0 * DT), "explosión: avanza vel·dt")
	# Tamaño a lo largo de la vida: 0,1 · 3,2551 · t/vida (curva lineal de 0 a 1)
	var edad: float = q0["edad"]
	_comprueba(absf(p.tamanoDe(q0) - 0.1 * 3.2551 * edad / 0.6) < 1e-4, "explosión: tamaño a lo largo de la vida")
	_comprueba(absf(p.tamanoDe({"edad": 0.0})) < 1e-6, "explosión: tamaño 0 al nacer")
	_comprueba(absf(p.tamanoDe({"edad": 0.3}) - 0.1 * 3.2551 * 0.5) < 1e-4, "explosión: tamaño a media vida")
	# Vida 0,6 s: la primera tanda nace con edad 0 en el paso 1 y tiene 0,58 s en el paso 30
	_avanza(p, 19) # paso 30
	_comprueba(q0 in p.particulas, "explosión: viva a los 0,58 s")
	_avanza(p, 1)
	_comprueba(not q0 in p.particulas, "explosión: muerta a los 0,6 s")
	# Emisión de 1 s: 150 en total, se borra cuando muere la última (nacida al final del segundo)
	_avanza(p, 19) # paso 50: 1 s
	_comprueba(p._emitidas == 150, "explosión: 150 emitidas en 1 s (%d)" % p._emitidas)
	_avanza(p, 1)
	_comprueba(p._emitidas == 150, "explosión: deja de emitir a 1 s")
	_avanza(p, 28)
	_comprueba(not p.is_queued_for_deletion() and p.particulas.size() > 0, "explosión: sigue mientras quedan partículas")
	_avanza(p, 3)
	_comprueba(p.particulas.is_empty() and p.is_queued_for_deletion(), "explosión: se borra al morir la última")
	_comprueba(p.light_mask == 0 and p.z_index == 900, "explosión: sin luces y en la capa Default")


func _salpicon(ruta: String, ritmo: float, angulo: float) -> void:
	var nombre := ruta.get_file()
	var p := _instancia(ruta)
	_avanza(p, 1)
	_comprueba(p.particulas.size() == int(ritmo * DT), "%s: %d partículas en el primer paso (%d)" % [nombre, int(ritmo * DT), p.particulas.size()])
	_avanza(p, 9)
	# Rotación -90° en X: el cono apunta hacia arriba, abierto como mucho el ángulo del cono
	for q in p.particulas:
		var v: Vector2 = q["vel"] + Vector2(0, 9.81 * q["edad"]) # la velocidad con la que nació
		var desvio := rad_to_deg(absf(atan2(v.x, v.y)))
		_comprueba(v.y > 0 and desvio <= angulo + 1e-3, "%s: velocidad %s fuera del cono" % [nombre, v])
		_comprueba(v.length() <= 10.0 + 1e-3 and v.length() >= 10.0 * cos(deg_to_rad(angulo)) - 0.2, "%s: módulo de la velocidad" % nombre)
	# Base del cono de radio 1 tumbada: las partículas nacen repartidas en X entre -1 y 1
	var anchura := 0.0
	for q in p.particulas:
		anchura = maxf(anchura, absf((q["pos"] as Vector2).x))
	_comprueba(anchura > 0.6 and anchura <= 1.0 + 10.0 * sin(deg_to_rad(angulo)) * 0.2, "%s: base del cono de radio 1 (%f)" % [nombre, anchura])
	# Gravedad 9,81 · 1: la velocidad vertical baja 9,81·dt por paso
	var q0: Dictionary = p.particulas[0]
	var v0: Vector2 = q0["vel"]
	_avanza(p, 1)
	var v1: Vector2 = q0["vel"]
	_comprueba(absf(v1.y - (v0.y - 9.81 * DT)) < 1e-4 and absf(v1.x - v0.x) < 1e-6, "%s: gravedad" % nombre)
	_comprueba(absf(p.tamanoDe(q0) - 0.2) < 1e-6, "%s: tamaño constante" % nombre)
	# Emisión de 0,5 s y vida de 2 s: se borra a los 2,5 s
	_avanza(p, 14) # 0,5 s
	_comprueba(p._emitidas == int(ritmo * 0.5), "%s: %d emitidas (%d)" % [nombre, int(ritmo * 0.5), p._emitidas])
	_avanza(p, 98) # 2,46 s
	_comprueba(not p.is_queued_for_deletion(), "%s: vivo a los 2,46 s" % nombre)
	_avanza(p, 3)
	_comprueba(p.is_queued_for_deletion(), "%s: borrado a los 2,52 s" % nombre)


## Con la misma semilla el efecto se repite; con otra, cambia
func _semilla() -> void:
	var a := _instancia("res://scenes/prefabs/FX/SalpiconLava.tscn", 7)
	var b := _instancia("res://scenes/prefabs/FX/SalpiconLava.tscn", 7)
	var c := _instancia("res://scenes/prefabs/FX/SalpiconLava.tscn", 8)
	_avanza(a, 3)
	_avanza(b, 3)
	_avanza(c, 3)
	_comprueba(a.particulas == b.particulas, "semilla: misma semilla, mismas partículas")
	_comprueba(a.particulas != c.particulas, "semilla: otra semilla, otras partículas")
