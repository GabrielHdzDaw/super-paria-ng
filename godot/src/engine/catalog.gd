class_name Catalog
extends RefCounted
## Comodines, mejoras, jefes y cartas especiales del modo Run.
## Los datos (nombre, rareza, texto) y su comportamiento (GameModifier) viven aquí.

const JOKERS := {
	"burning_heart": {"name": "Burning Heart", "rarity": "common", "desc": "Parejas de ♥: +3 s"},
	"royal_court": {"name": "Royal Court", "rarity": "common", "desc": "Parejas J/Q/K: +3 s"},
	"small_change": {"name": "Small Change", "rarity": "common", "desc": "Parejas A–5: +2 s"},
	"gold_rush": {"name": "Gold Rush", "rarity": "common", "desc": "Parejas de ♦: +1 ficha"},
	"momentum": {"name": "Momentum", "rarity": "common", "desc": "+1 s por pareja con combo ≥ 3"},
	"hourglass": {"name": "Hourglass", "rarity": "uncommon", "desc": "+10 s al empezar cada mesa"},
	"calm_mind": {"name": "Calm Mind", "rarity": "uncommon", "desc": "Los fallos no restan tiempo"},
	"pickpocket": {"name": "Pickpocket", "rarity": "uncommon", "desc": "+1 ficha por combo cerrado"},
	"elephant_memory": {"name": "Elephant Memory", "rarity": "uncommon", "desc": "El primer fallo de cada mesa no rompe el combo"},
	"clairvoyant": {"name": "Clairvoyant", "rarity": "uncommon", "desc": "Cada 3 parejas enseña dos cartas tapadas"},
	"greed": {"name": "Greed", "rarity": "rare", "desc": "Combos ×1,5, pero cada mesa empieza con −8 s"},
	"piggy_bank": {"name": "Piggy Bank", "rarity": "rare", "desc": "Tope de interés +5"},
	"bargain_hunter": {"name": "Bargain Hunter", "rarity": "rare", "desc": "Tienda un 25 % más barata"},
	"second_chance": {"name": "Second Chance", "rarity": "rare", "desc": "Una vez por run, al agotarse el tiempo, +15 s"},
	"four_leaf_clover": {"name": "Four-Leaf Clover", "rarity": "rare", "desc": "Parejas de ♣: +2 s y +1 ficha"},
}

const BUFFS := {
	"extra_pocket": {"name": "Extra Pocket", "desc": "+1 hueco de comodín"},
	"second_wind": {"name": "Second Wind", "desc": "Cada mesa empieza con +8 s"},
	"sharp_eye": {"name": "Sharp Eye", "desc": "La vista previa dura 1 s más"},
	"thick_skin": {"name": "Thick Skin", "desc": "Los fallos cuestan 1 s menos"},
	"golden_touch": {"name": "Golden Touch", "desc": "+3 fichas por mesa"},
	"shopaholic": {"name": "Shopaholic", "desc": "Tienda un 20 % más barata"},
	"compound_interest": {"name": "Compound Interest", "desc": "Tope de interés +3"},
	"combo_master": {"name": "Combo Master", "desc": "+1 ficha por combo cerrado"},
}

const BOSSES := {
	"shuffler": {"name": "The Shuffler", "desc": "Cada 8 s intercambia dos cartas tapadas"},
	"broken_clock": {"name": "Broken Clock", "desc": "El tiempo corre 1,5×"},
	"fog": {"name": "The Fog", "desc": "Sin vista previa; los fallos se ven solo 300 ms"},
	"two_faced": {"name": "Two-Faced", "desc": "Pareja = mismo valor y color opuesto (7♥ + 7♠)"},
	"mirror": {"name": "The Mirror", "desc": "Tras cada fallo el tablero se refleja"},
}

const SPECIAL_CARDS := {
	"gold": {"name": "Gold", "desc": "+3 fichas al emparejarla", "price": 5, "weight": 2},
	"glass": {"name": "Glass", "desc": "+8 s; después se rompe y sale del mazo", "price": 3, "weight": 3},
	"clock": {"name": "Clock", "desc": "+4 s cada vez", "price": 4, "weight": 3},
	"bomb": {"name": "Bomb", "desc": "Enseña un momento las cartas tapadas vecinas", "price": 4, "weight": 2},
}

const RARITY_PRICE := {"common": 5, "uncommon": 7, "rare": 9}
const RARITY_WEIGHT := {"common": 6, "uncommon": 3, "rare": 1}


## Modificador de un comodín para una mesa, o null si es pasivo (efecto en la tienda/run).
static func joker_modifier(id: String, run: RefCounted) -> GameModifier:
	var m: GameModifier
	match id:
		"burning_heart":
			m = SuitTime.new(["H"], 3.0)
		"royal_court":
			m = CardTime.new(func(c: CardData): return c.is_face(), 3.0)
		"small_change":
			m = CardTime.new(func(c: CardData): return c.is_low(), 2.0)
		"gold_rush":
			m = SuitChips.new(["D"], 1, 0.0)
		"four_leaf_clover":
			m = SuitChips.new(["C"], 1, 2.0)
		"momentum":
			m = Momentum.new()
		"hourglass":
			m = StartTime.new(10.0)
		"greed":
			m = Greed.new()
		"pickpocket":
			m = ComboChips.new(1)
		"elephant_memory":
			m = ElephantMemory.new()
		"clairvoyant":
			m = Clairvoyant.new()
		"second_chance":
			m = SecondChance.new(run)
		_:
			return null
	m.id = id
	return m


static func buff_modifier(id: String) -> GameModifier:
	var m: GameModifier
	match id:
		"second_wind":
			m = StartTime.new(8.0)
		"combo_master":
			m = ComboChips.new(1)
		_:
			return null
	m.id = id
	return m


static func boss_modifier(id: String) -> GameModifier:
	var m: GameModifier
	match id:
		"shuffler":
			m = Shuffler.new()
		"broken_clock":
			m = BrokenClock.new()
		"mirror":
			m = Mirror.new()
		_:
			return null
	m.id = id
	return m


## Reglas del jefe que cambian el reparto o la presentación.
static func boss_rules(id: String) -> Dictionary:
	match id:
		"two_faced":
			return {"pair_mode": "two_faced"}
		"fog":
			return {"preview": 0.0, "miss_show": 0.3}
	return {}


# --- Modificadores -----------------------------------------------------------

## Efecto de las cartas especiales; siempre activo en el modo Run.
class SpecialCards extends GameModifier:
	func on_match(e: GameEngine, a: int, b: int) -> void:
		var c := e.cards[a]
		match c.special:
			"gold":
				e.award_chips(3, "Gold")
			"glass":
				e.add_time(8.0, "Glass")
				if not e.broken_cards.has(c):
					e.broken_cards.append(c)
			"clock":
				e.add_time(4.0, "Clock")
			"bomb":
				var hidden := e.hidden_indices()
				var show: Array[int] = []
				for i in e.neighbors(a) + e.neighbors(b):
					if hidden.has(i) and not show.has(i):
						show.append(i)
				e.peek(show, "Bomb")
		# en Two-Faced las dos cartas son distintas: la segunda también cuenta
		if e.cards[b] != c and e.cards[b].special != "":
			var c2 := e.cards[b]
			match c2.special:
				"gold":
					e.award_chips(3, "Gold")
				"glass":
					e.add_time(8.0, "Glass")
					if not e.broken_cards.has(c2):
						e.broken_cards.append(c2)
				"clock":
					e.add_time(4.0, "Clock")


static func _either(e: GameEngine, a: int, b: int, pred: Callable) -> bool:
	return pred.call(e.cards[a]) or pred.call(e.cards[b])


class SuitTime extends GameModifier:
	var suits: Array
	var seconds: float

	func _init(p_suits: Array, p_seconds: float) -> void:
		suits = p_suits
		seconds = p_seconds

	func on_match(e: GameEngine, a: int, b: int) -> void:
		if Catalog._either(e, a, b, func(c: CardData): return suits.has(c.suit)):
			e.add_time(seconds, id)


class CardTime extends GameModifier:
	var pred: Callable
	var seconds: float

	func _init(p_pred: Callable, p_seconds: float) -> void:
		pred = p_pred
		seconds = p_seconds

	func on_match(e: GameEngine, a: int, b: int) -> void:
		if Catalog._either(e, a, b, pred):
			e.add_time(seconds, id)


class SuitChips extends GameModifier:
	var suits: Array
	var chips: int
	var seconds: float

	func _init(p_suits: Array, p_chips: int, p_seconds: float) -> void:
		suits = p_suits
		chips = p_chips
		seconds = p_seconds

	func on_match(e: GameEngine, a: int, b: int) -> void:
		if Catalog._either(e, a, b, func(c: CardData): return suits.has(c.suit)):
			if seconds > 0.0:
				e.add_time(seconds, id)
			e.award_chips(chips, id)


class Momentum extends GameModifier:
	func on_match(e: GameEngine, _a: int, _b: int) -> void:
		if e.combo >= 3:
			e.add_time(1.0, id)


class StartTime extends GameModifier:
	var seconds: float

	func _init(p_seconds: float) -> void:
		seconds = p_seconds

	func on_start(e: GameEngine) -> void:
		e.add_time(seconds, id)


class Greed extends GameModifier:
	func on_start(e: GameEngine) -> void:
		e.add_time(-8.0, id)

	func combo_multiplier() -> float:
		return 1.5


class ComboChips extends GameModifier:
	var chips: int

	func _init(p_chips: int) -> void:
		chips = p_chips

	func on_combo_banked(e: GameEngine, _level: int) -> void:
		e.award_chips(chips, id)


class ElephantMemory extends GameModifier:
	var used := false

	func protect_combo(e: GameEngine) -> bool:
		if used or e.combo < 1:
			return false
		used = true
		return true


class Clairvoyant extends GameModifier:
	func on_match(e: GameEngine, _a: int, _b: int) -> void:
		if e.pairs % 3 != 0:
			return
		var hidden := e.hidden_indices()
		var show: Array[int] = []
		for i in e.rng.shuffled(hidden).slice(0, 2):
			show.append(i)
		e.peek(show, id)


class SecondChance extends GameModifier:
	var run: RefCounted

	func _init(p_run: RefCounted) -> void:
		run = p_run

	func on_time_up(e: GameEngine) -> bool:
		if run == null or run.second_chance_used:
			return false
		run.second_chance_used = true
		e.status = GameEngine.Status.PLAYING
		e.add_time(15.0, id)
		return true


class Shuffler extends GameModifier:
	func on_tick(e: GameEngine) -> void:
		if e.ticks % 8 != 0:
			return
		var hidden := e.hidden_indices()
		if hidden.size() < 2:
			return
		var pick := e.rng.shuffled(hidden)
		e.swap(pick[0], pick[1])


class BrokenClock extends GameModifier:
	func on_start(e: GameEngine) -> void:
		e.time_scale = 1.5


class Mirror extends GameModifier:
	func on_miss_hidden(e: GameEngine) -> void:
		var perm: Array[int] = []
		for i in e.cards.size():
			var r := i / GameEngine.COLS
			var c := i % GameEngine.COLS
			perm.append(r * GameEngine.COLS + (GameEngine.COLS - 1 - c))
		e.rearrange(perm)
