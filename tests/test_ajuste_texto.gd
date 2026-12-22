## Ajuste de línea e interlineado del texto de las intros frente al original (tarea 6.2 de menus).
## Las líneas esperadas salen del TextGenerator de Unity (MCP, solo Play) con el rectángulo de cada StoryText y la
## escala de una pantalla de 1920x1080 (scaleFactor 1.2); el ajuste es el mismo de 1 a 2.4.
## Uso: godot --headless --path . --script res://tests/test_ajuste_texto.gd
extends SceneTree

const ESPERADO := {
	"es": {
		"Intro10": [
			"Muerte se va de juerga a Ciudad de México",
			"el Día de los Muertos, pensando que por",
			"echar unas risas en un día tan especial no va",
			"a pasar nada. Pero se lía y con la ilusión se",
			"deja las puertas del purgatorio abiertas."
		],
		"Intro20": [
			"Con las puertas abiertas, tanto demonios como",
			"santos han llegado al purgatorio. Dios se da",
			"cuenta y le echa una bronca a Muerte por su",
			"dejación de funciones, amenazándola con",
			"privatizar la gestión de los decesos si sigue así."
		],
		"Intro30": [
			"¡Ayuda a Muerte con la limpieza",
			"del purgatorio!"
		]
	},
	"en": {
		"Intro10": [
			"Death goes partying in Mexico City on the",
			"Day of the Dead, thinking that having a few",
			"laughs on such a special day won't do any",
			"harm. But things get out of hand and, in all",
			"the excitement, she leaves the gates of",
			"purgatory open."
		],
		"Intro20": [
			"With the gates open, both demons and saints",
			"have made their way into purgatory. God",
			"notices and gives Death a telling-off for",
			"neglecting her duties, threatening to",
			"privatize the management of deaths if she",
			"keeps this up."
		],
		"Intro30": [
			"Help Death clean up purgatory!"
		]
	},
	"fr": {
		"Intro10": [
			"La Mort part faire la fête à Mexico pour le",
			"Jour des Morts, pensant que s'amuser un peu",
			"en un jour si spécial ne posera aucun",
			"problème. Mais elle se laisse emporter et,",
			"dans l'euphorie, laisse les portes du",
			"purgatoire ouvertes."
		],
		"Intro20": [
			"Les portes étant ouvertes, démons et saints",
			"ont débarqué au purgatoire. Dieu s'en aperçoit",
			"et passe un savon à la Mort pour avoir négligé",
			"ses fonctions, menaçant de privatiser la",
			"gestion des décès si elle continue ainsi."
		],
		"Intro30": [
			"Aide la Mort à nettoyer le",
			"purgatoire !"
		]
	},
	"it": {
		"Intro10": [
			"La Morte va a fare baldoria a Città del",
			"Messico nel Giorno dei Morti, pensando che",
			"divertirsi un po' in un giorno così speciale non",
			"farà alcun danno. Ma le cose le sfuggono di",
			"mano e, presa dall'entusiasmo, lascia aperte",
			"le porte del purgatorio."
		],
		"Intro20": [
			"Con le porte aperte, sia i demoni che i santi",
			"sono arrivati in purgatorio. Dio se ne accorge e",
			"rimprovera la Morte per aver trascurato i suoi",
			"doveri, minacciando di privatizzare la",
			"gestione dei decessi se continua così."
		],
		"Intro30": [
			"Aiuta la Morte a ripulire il",
			"purgatorio!"
		]
	},
	"pt": {
		"Intro10": [
			"A Morte vai para a farra na Cidade do",
			"México no Dia dos Mortos, a pensar que dar",
			"umas gargalhadas num dia tão especial não",
			"fará mal nenhum. Mas entusiasma-se e, com",
			"a euforia, deixa as portas do purgatório",
			"abertas."
		],
		"Intro20": [
			"Com as portas abertas, tanto demónios como",
			"santos chegaram ao purgatório. Deus",
			"apercebe-se e dá um raspanete à Morte por",
			"descurar as suas funções, ameaçando",
			"privatizar a gestão das mortes se ela",
			"continuar assim."
		],
		"Intro30": [
			"Ajuda a Morte a limpar o",
			"purgatório!"
		]
	}
}

var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	AyudaPruebas.carpetaDeDatos("ajuste_texto")
	PlayerPrefs.Recargar("user://tests/ajuste_texto/PlayerPrefs.cfg")
	PlayerPrefs.DeleteKey("Language")
	for idioma in ESPERADO:
		I18n.idiomaDelSistemaForzado = idioma
		I18n.LoadLanguage()
		for intro in ESPERADO[idioma]:
			var escena: Node = load("res://scenes/%s.tscn" % intro).instantiate()
			var l := escena.find_child("StoryText", true, false) as Label
			var texto: String = I18n.Fields["%s.IntroInputCanvas.StoryText.text" % intro]
			_igual(_lineas(l, texto), ESPERADO[idioma][intro], "líneas de %s en %s" % [intro, idioma])
			escena.free()
	_interlineado()
	print("test_ajuste_texto: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos else 0)


## Líneas en que el Label parte el texto con su fuente, tamaño, anchura y modo de ajuste
func _lineas(l: Label, texto: String) -> Array:
	var p := TextParagraph.new()
	p.add_string(texto, l.get_theme_font("font"), l.get_theme_font_size("font_size"))
	p.width = l.size.x
	p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE \
			| TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
	_igual(l.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART, "modo de ajuste de StoryText")
	var r := []
	for i in p.get_line_count():
		var rango := p.get_line_range(i)
		r.append(texto.substr(rango.x, rango.y - rango.x).strip_edges())
	return r


## En Unity cada línea avanza el tamaño de fuente (lineHeight / fontSize = 1 en ELRIOTT2): 60 en las intros, 40 en
## el aviso de borrar progreso
func _interlineado() -> void:
	var intro: Node = load("res://scenes/Intro10.tscn").instantiate()
	var l := intro.find_child("StoryText", true, false) as Label
	var tam := l.get_theme_font_size("font_size")
	_igual(l.get_theme_font("font").get_height(tam) + l.get_theme_constant("line_spacing"), float(tam), "avance de línea de la intro")
	intro.free()
	var borrar: Node = load("res://scenes/DeleteProgress.tscn").instantiate()
	var ls := (borrar.find_child("WarningMessage", true, false).find_child("Label", true, false) as Label).label_settings
	_igual(ls.font.get_height(ls.font_size) + ls.line_spacing, float(ls.font_size), "avance de línea del aviso")
	borrar.free()


func _igual(valor: Variant, esperado: Variant, texto: String) -> void:
	if valor != esperado:
		_fallos += 1
		printerr("FALLO %s:\n  %s\n  esperado %s" % [texto, valor, esperado])
