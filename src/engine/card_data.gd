class_name CardData
extends RefCounted
## Una carta del mazo. `special` es su efecto (ver Catalog.SPECIAL_CARDS) y
## `edition` un acabado que se suma al efecto (ver Catalog.EDITIONS).

const SUITS := ["H", "D", "S", "C"]
const VALUES := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SPECIALS := ["gold", "glass", "clock", "bomb"]

var suit: String
var value: String
var special := ""
var edition := ""


func _init(p_suit := "H", p_value := "A", p_special := "", p_edition := "") -> void:
	suit = p_suit
	value = p_value
	special = p_special
	edition = p_edition


func key() -> String:
	return value + suit


## Valor y símbolo del palo, para textos: "5♠".
const MOTIFS := ["Estrella", "Cerezas", "Seta", "Llave", "Pez", "Luna", "Herradura", "Ojo", "Gema", "Calavera", "Gato", "Fantasma", "Corona"]
const FAMILIES := {"H": "Rojo", "D": "Naranja", "S": "Azul", "C": "Turquesa"}


func pretty(illustrated := false) -> String:
	if illustrated:
		return "%s · %s" % [tr(MOTIFS[VALUES.find(value)]), tr(FAMILIES[suit])]
	return value + {"H": "♥", "D": "♦", "S": "♠", "C": "♣"}[suit]


func is_red() -> bool:
	return suit == "H" or suit == "D"


func is_face() -> bool:
	return value == "J" or value == "Q" or value == "K"


func is_low() -> bool:
	return value in ["A", "2", "3", "4", "5"]


func _to_string() -> String:
	return key() + ("[%s]" % special if special != "" else "") + ("{%s}" % edition if edition != "" else "")


static func full_deck() -> Array[CardData]:
	var out: Array[CardData] = []
	for s in SUITS:
		for v in VALUES:
			out.append(CardData.new(s, v))
	return out


static func suits_deck(suits: Array) -> Array[CardData]:
	var out: Array[CardData] = []
	for s in suits:
		for v in VALUES:
			out.append(CardData.new(s, v))
	return out
