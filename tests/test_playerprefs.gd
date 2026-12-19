## PlayerPrefs (spec progress-persistence: Preferencias, design D5).
## Uso: godot --headless --path . --script res://tests/test_playerprefs.gd
extends SceneTree

const RUTA_TEST := "user://test_PlayerPrefs.cfg"
var _fallos := 0


func _init() -> void:
	DirAccess.remove_absolute(RUTA_TEST)
	PlayerPrefs.Recargar(RUTA_TEST)
	_igual(PlayerPrefs.HasKey("Language"), false, "sin clave al empezar")
	_igual(PlayerPrefs.GetInt("CurrentUserLevel", 1), 1, "GetInt con defecto sin clave")
	_igual(PlayerPrefs.GetString("Language"), "", "GetString sin clave")
	PlayerPrefs.SetString("Language", "it")
	PlayerPrefs.SetInt("CurrentUserLevel", 7)
	PlayerPrefs.SetInt("ResolutionScaleIndex", 2)
	# Simula reiniciar el juego: se vuelve a leer el fichero
	PlayerPrefs.Recargar(RUTA_TEST)
	_igual(PlayerPrefs.GetString("Language"), "it", "idioma recordado")
	_igual(PlayerPrefs.GetInt("CurrentUserLevel", 1), 7, "nivel de usuario recordado")
	_igual(PlayerPrefs.GetInt("ResolutionScaleIndex", 0), 2, "escala recordada")
	_igual(PlayerPrefs.GetString("CurrentUserLevel", "x"), "x", "tipo distinto devuelve el defecto")
	PlayerPrefs.DeleteKey("Language")
	PlayerPrefs.Recargar(RUTA_TEST)
	_igual(PlayerPrefs.HasKey("Language"), false, "DeleteKey persiste")
	DirAccess.remove_absolute(RUTA_TEST)
	PlayerPrefs.Recargar("user://PlayerPrefs.cfg")
	print("test_playerprefs: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


func _igual(valor: Variant, esperado: Variant, texto: String) -> void:
	if valor != esperado:
		_fallos += 1
		printerr("FALLO %s: %s (esperado %s)" % [texto, valor, esperado])
