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


## Cambia las palabras de comodín por las de boost en la modalidad ilustrada.
## Se aplica sobre el texto ya traducido.
static func words(text: String, sq := square()) -> String:
	if not sq:
		return text
	for pair in [["CURINGAS", "BOOSTS"], ["CURINGA", "BOOST"], ["Curingas", "Boosts"],
			["Curinga", "Boost"], ["curingas", "boosts"], ["curinga", "boost"],
			["JOLLY", "BOOST"], ["Jolly", "Boost"], ["jolly", "boost"], ["COMODÍN", "BOOST"],
			["COMODINES", "BOOSTS"], ["COMODIN", "BOOST"], ["Comodines", "Boosts"], ["Comodín", "Boost"],
			["comodines", "boosts"], ["comodín", "boost"], ["comodin", "boost"], ["JOKERS", "BOOSTS"],
			["JOKER", "BOOST"], ["Jokers", "Boosts"], ["Joker", "Boost"], ["jokers", "boosts"], ["joker", "boost"]]:
		text = text.replace(pair[0], pair[1])
	return text
