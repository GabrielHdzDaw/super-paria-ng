class_name CardStyle
extends RefCounted
## Modalidad de cartas: "classic" (baraja francesa 48 x 64 y comodines) o
## "square" (ILUSTRADA: cartas cuadradas con dibujos y, en Run, boosts en vez
## de comodines). La elige el menú principal; la run guarda la suya.

const CLASSIC := "classic"
const SQUARE := "square"
const ALL := [CLASSIC, SQUARE]
const NAMES := {CLASSIC: "CLASICA", SQUARE: "ILUSTRADA"}


## true si lo que se está enseñando usa la modalidad ilustrada.
static func square() -> bool:
	if Engine.is_editor_hint():
		return false
	var loop := Engine.get_main_loop()
	if not (loop is SceneTree):
		return false
	var s: Node = (loop as SceneTree).root.get_node_or_null("/root/Session")
	return s != null and s.active_style == SQUARE


## Las reglas conservan los mismos identificadores internos en ambas barajas.
const ILLUSTRATED_TEXT := {
	"♠ DAÑO": "AZUL: DAÑO",
	"♥ CURA": "ROJO: CURA",
	"♣ ESCUDO": "TURQUESA: ESCUDO",
	"♦ FUEGO": "NARANJA: FUEGO",
	"Con racha de 3 o más, cada ♠ hace 3 de daño extra.": "Con racha de 3 o más, cada pareja azul hace 3 de daño extra.",
	"Cada ♦ prende 2 de fuego extra.": "Cada pareja naranja prende 2 de fuego extra.",
	"Cada ♥ también hiere al enemigo con lo que vale la cura.": "Cada pareja roja también hiere al enemigo con lo que vale la cura.",
	"Cada golpe de ♠ te devuelve 2 de daño.": "Cada golpe azul te devuelve 2 de daño.",
	"LEVANTA DOS CARTAS. SI SON IGUALES (MISMO VALOR Y PALO) ES PAREJA. AL EMPEZAR LAS VERAS UN MOMENTO: MEMORIZA TODO LO QUE PUEDAS.": "BUSCA DOS DIBUJOS IGUALES DEL MISMO COLOR. FIJATE EN LA MARCA DE LA ESQUINA PARA DISTINGUIR LOS COLORES.",
	"Pareja = mismo valor y color opuesto (7♥ + 7♠)": "Mismo dibujo. Combina rojo o naranja con azul o turquesa.",
	"Sin palos: solo ves el valor": "Sin colores. Solo ves el dibujo.",
	"Su dorso enseña el valor: siempre sabes dónde está": "El dorso muestra el dibujo.",
	"Parejas J/Q/K: +3 s": "Gato, fantasma o corona: +3 s",
	"Parejas A–5: +2 s": "De estrella a pez: +2 s",
	"Parejas de 7: 1 de cada 2 veces, +7 s": "Herradura: 50 % de ganar 7 s",
	"+2500 puntos por cada pareja de su palo hecha en la mesa": "+2500 puntos por pareja de su color en la mesa",
	"+6000 puntos por cada pareja de figuras (J, Q, K) hecha en la mesa": "+6000 por pareja de gatos, fantasmas o coronas",
	"+4000 puntos por cada pareja de A–5 hecha en la mesa": "+4000 por pareja de estrella, cerezas, seta, llave o pez",
	"+2000 puntos por su valor (A = 1, J = 11, Q = 12, K = 13)": "+2000 por posición del dibujo, de estrella (1) a corona (13)",
}
static var _locale := ""
static var _rules := {}


## Cambia las palabras de comodín por las de boost en la modalidad ilustrada.
## Se aplica sobre el texto ya traducido.
static func words(text: String, sq := square()) -> String:
	if not sq:
		return text
	if _locale != TranslationServer.get_locale():
		_locale = TranslationServer.get_locale()
		_rules.clear()
		for key in ILLUSTRATED_TEXT:
			_rules[String(TranslationServer.translate(key))] = String(TranslationServer.translate(ILLUSTRATED_TEXT[key]))
		var symbols := {"♥": "Rojo", "♦": "Naranja", "♠": "Azul", "♣": "Turquesa"}
		for symbol in symbols:
			_rules[symbol] = String(TranslationServer.translate(symbols[symbol]))
	for key in _rules:
		text = text.replace(key, _rules[key])
	for pair in [["CURINGAS", "BOOSTS"], ["CURINGA", "BOOST"], ["Curingas", "Boosts"],
			["Curinga", "Boost"], ["curingas", "boosts"], ["curinga", "boost"],
			["JOLLY", "BOOST"], ["Jolly", "Boost"], ["jolly", "boost"], ["COMODÍN", "BOOST"],
			["COMODINES", "BOOSTS"], ["COMODIN", "BOOST"], ["Comodines", "Boosts"], ["Comodín", "Boost"],
			["comodines", "boosts"], ["comodín", "boost"], ["comodin", "boost"], ["JOKERS", "BOOSTS"],
			["JOKER", "BOOST"], ["Jokers", "Boosts"], ["Joker", "Boost"], ["jokers", "boosts"], ["joker", "boost"]]:
		text = text.replace(pair[0], pair[1])
	return text
