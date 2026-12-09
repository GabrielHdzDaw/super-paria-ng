class_name CardData
extends RefCounted
## Una carta del mazo. `special` es "", "gold", "glass", "clock" o "bomb".

const SUITS := ["H", "D", "S", "C"]
const VALUES := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SPECIALS := ["gold", "glass", "clock", "bomb"]

var suit: String
var value: String
var special := ""


func _init(p_suit := "H", p_value := "A", p_special := "") -> void:
	suit = p_suit
	value = p_value
	special = p_special


func key() -> String:
	return value + suit


func is_red() -> bool:
	return suit == "H" or suit == "D"


func is_face() -> bool:
	return value == "J" or value == "Q" or value == "K"


func is_low() -> bool:
	return value in ["A", "2", "3", "4", "5"]


func _to_string() -> String:
	return key() + ("[%s]" % special if special != "" else "")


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
