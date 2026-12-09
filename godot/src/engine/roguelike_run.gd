class_name RoguelikeRun
extends RefCounted
## Estado y reglas de una run: 3 antes × 3 mesas (la 3.ª es un jefe), hall con
## tienda, mazo y comodines, economía de fichas y tiempo arrastrado.
##
## Flujo: hall -> start_board() -> (la escena juega la mesa) -> finish_board()
## -> elegir comodín (mesa normal) o mejora (jefe) -> [evento] -> hall ...
## -> won / lost. Tras la 1.ª mesa de cada ante hay un evento.

const ANTES := 3
const BOARDS_PER_ANTE := 3
const START_TIME := 50.0
const START_CHIPS := 4
const TIME_PER_PAIR := 2.0
const ANTE_BONUS := [10.0, 6.0, 3.0]
const MISS_COST := [1.0, 2.0, 3.0]
const BOARD_POINTS := 5000
const BASE_SLOTS := 5
const BASE_INTEREST_CAP := 5
const MIN_DECK := 12
const MAX_DISCOUNT := 0.5
const MAX_ASCENSION := 8
## Jefes con modificador propio: los únicos que sirven de "segundo efecto".
const EXTRA_BOSSES := ["broken_clock", "mirror", "poltergeist", "shuffler", "taxman"]

enum Phase { HALL, BOARD, PICK_JOKER, PICK_BUFF, EVENT, WON, LOST }

var seed_value: int
var deck_id := "classic"
## Nivel de Ascensión 0..8: cada nivel suma una penalización (Catalog.ASCENSION).
var ascension := 0
## Fecha de la run diaria ("" si no lo es).
var daily := ""
## Modo infinito: tras ganar, los antes siguen hasta perder.
var endless := false
## Antes para ganar: 3, o 2 en la demo.
var max_antes := ANTES
## Segundo efecto de cada jefe (Ascensión 5 y antes infinitos desde el 5), o "".
var boss_extras: Array[String] = []
## Registro de decisiones para repetir la run y validar la puntuación (Replay).
var actions: Array = []
var rng: SeededRng
var phase := Phase.HALL

var ante := 1           # 1..3
var board_in_ante := 1  # 1..3; el 3 es el jefe
var boards_won := 0
var chips := START_CHIPS
var carried_time := START_TIME
var score := 0

var deck: Array[CardData] = []
var jokers: Array[String] = []
var buffs: Array[String] = []
var bosses: Array[String] = []
var second_chance_used := false

# tienda del hall actual
var shop_jokers: Array[Dictionary] = []  # {id, price, sold, edition}
## Edición de cada comodín que tienes (holo, ghost, gold).
var joker_editions := {}
var shop_cards: Array[Dictionary] = []   # {kind: new|upgrade, card, special, price, sold}
var time_buys := 0
var rerolls := 0
var burns := 0
var bought_time := 0.0

# ofertas tras una mesa
var offer: Array[String] = []

# eventos
var event_id := ""
var event_pending := false
var event_result := ""
var events_seen: Array[String] = []

# última mesa
var last_breakdown: Array[Dictionary] = []
var engine: GameEngine

# estadísticas
var stats := {"pairs": 0, "attempts": 0, "misses": 0, "best_combo": 0, "boards": 0}


## Ids desbloqueados (comodines y cartas especiales). Por defecto, todo.
var unlocked: Array = []


func _init(p_seed: int = -1, p_unlocked: Variant = null, p_deck := "classic", p_ascension := 0) -> void:
	seed_value = p_seed if p_seed >= 0 else randi()
	ascension = clampi(p_ascension, 0, MAX_ASCENSION)
	unlocked = Catalog.UNLOCKS.keys() if p_unlocked == null else p_unlocked
	deck_id = p_deck if Catalog.DECKS.has(p_deck) and is_available(p_deck) else "classic"
	rng = SeededRng.new(seed_value)
	deck = CardData.suits_deck(["H", "S"])
	var all_bosses: Array = Catalog.BOSSES.keys()
	all_bosses.sort()
	for b in rng.shuffled(all_bosses).slice(0, ANTES):
		bosses.append(b)
	for b in bosses:
		boss_extras.append(_roll_extra(b) if asc(5) else "")
	if asc(1):
		chips -= 2
	if asc(8):
		carried_time = 40.0
	match deck_id:
		"miser":
			chips += 10
		"arcane":
			carried_time -= 10.0
			var specials := _special_pool()
			for c in rng.shuffled(deck).slice(0, 4):
				(c as CardData).special = rng.pick(specials)
	_roll_shop()


# --- Consultas -------------------------------------------------------------

func is_boss_next() -> bool:
	return board_in_ante == BOARDS_PER_ANTE


func current_boss() -> String:
	return bosses[ante - 1]


func current_boss_extra() -> String:
	return boss_extras[ante - 1]


## ¿Está activa la penalización de Ascensión n?
func asc(n: int) -> bool:
	return ascension >= n


func _roll_extra(boss: String) -> String:
	var pool := EXTRA_BOSSES.filter(func(b): return b != boss)
	return rng.pick(pool)


func ante_bonus(a: int) -> float:
	var b: float = ANTE_BONUS[a - 1] if a <= ANTES else 0.0
	return b / 2.0 if asc(4) else b


func time_per_pair() -> float:
	return 1.5 if asc(7) else TIME_PER_PAIR


func board_number() -> int:
	return (ante - 1) * BOARDS_PER_ANTE + board_in_ante


func slots() -> int:
	return BASE_SLOTS + buffs.count("extra_pocket")


func interest_cap() -> int:
	return BASE_INTEREST_CAP + (5 if jokers.has("piggy_bank") else 0) + 3 * buffs.count("compound_interest") - (2 if asc(6) else 0)


func discount() -> float:
	var d := 0.0
	if jokers.has("bargain_hunter"):
		d += 0.25
	d += 0.2 * buffs.count("shopaholic")
	return minf(d, MAX_DISCOUNT)


func price(base: int) -> int:
	var mult := 1.2 if asc(2) else 1.0
	return maxi(1, int(round(base * mult * (1.0 - discount()))))


func preview_time() -> float:
	if deck_id == "blind":
		return 0.0
	if is_boss_next() and Catalog.boss_rules(current_boss()).has("preview"):
		return Catalog.boss_rules(current_boss())["preview"]
	var t := 1.0 + 1.0 * buffs.count("sharp_eye")
	if jokers.has("eagle_eye"):
		t += 1.0
	if has_set("vista"):
		t += 1.0
	return t


func has_set(tag: String) -> bool:
	return Catalog.active_sets(jokers).has(tag)


func has_legendary() -> bool:
	for j in jokers:
		if Catalog.is_legendary(j):
			return true
	return false


func miss_show_time() -> float:
	if is_boss_next():
		return Catalog.boss_rules(current_boss()).get("miss_show", 0.6)
	return 0.6


func miss_cost() -> float:
	if jokers.has("calm_mind"):
		return 0.0
	var guard := 1.0 if has_set("guardia") else 0.0
	var base: float = MISS_COST[mini(ante, ANTES) - 1] + maxi(0, ante - ANTES) + (1.0 if asc(3) else 0.0)
	return maxf(0.0, base - buffs.count("thick_skin") - guard)


func time_price() -> int:
	return price(3 + 2 * time_buys)


func reroll_price() -> int:
	return price(2 + rerolls)


func burn_price() -> int:
	return price(3 + burns)


func can_burn() -> bool:
	return deck.size() > MIN_DECK and chips >= burn_price()


# --- Mesa --------------------------------------------------------------------

## Crea el motor de la siguiente mesa. La escena llama a engine.start() tras
## repartir y la vista previa.
func start_board() -> GameEngine:
	phase = Phase.BOARD
	var mods: Array[GameModifier] = [Catalog.SpecialCards.new(2 if jokers.has("the_twins") else 1)]
	if deck_id == "blind":
		var bm := Catalog.ComboMult.new(1.5)
		bm.id = "deck_blind"
		mods.append(bm)
	for t in Catalog.active_sets(jokers):
		var sm := Catalog.set_modifier(t)
		if sm:
			mods.append(sm)
	for j in jokers:
		var m := Catalog.joker_modifier(j, self)
		if m:
			mods.append(m)
		if joker_editions.has(j):
			var em := Catalog.joker_edition_modifier(joker_editions[j])
			if em:
				mods.append(em)
	for b in buffs:
		var m := Catalog.buff_modifier(b)
		if m:
			mods.append(m)
	var options := {
		"seed": rng.next_seed(),
		"deck": deck,
		"time": carried_time + bought_time,
		"time_per_pair": time_per_pair(),
		"miss_cost": miss_cost(),
	}
	if is_boss_next():
		var boss := current_boss()
		var bm := Catalog.boss_modifier(boss)
		if bm:
			mods.append(bm)
		var extra := current_boss_extra()
		if extra != "":
			mods.append(Catalog.boss_modifier(extra))
		options.merge(Catalog.boss_rules(boss), true)
	options["modifiers"] = mods
	bought_time = 0.0
	engine = GameEngine.new(options)
	return engine


## Cierra la mesa jugada. Devuelve la fase siguiente.
func finish_board() -> Phase:
	var e := engine
	_log(["board", e.inputs.duplicate()])
	stats["pairs"] += e.pairs
	stats["attempts"] += e.attempts
	stats["misses"] += e.misses
	stats["best_combo"] = maxi(stats["best_combo"], e.best_combo)
	score += e.combo_score()
	for c in e.broken_cards:
		deck.erase(c)
	if e.status != GameEngine.Status.WON:
		phase = Phase.LOST
		return phase

	boards_won += 1
	stats["boards"] += 1
	score += BOARD_POINTS
	var boss := is_boss_next()
	last_breakdown.clear()
	_earn(4, "Mesa superada")
	if boss:
		_earn(6, "Jefe derrotado")
		if jokers.has("boss_hunter"):
			_earn(8, "Boss Hunter")
	_earn(mini(int(e.time_left) / 10, 5), "Tiempo sobrante")
	var combo_chips := 0
	for b in e.banked:
		combo_chips += b["level"] - 2
	_earn(combo_chips, "Combos")
	var extra := {}
	for entry in e.chip_log:
		extra[entry["source"]] = extra.get(entry["source"], 0) + entry["chips"]
	for src in extra:
		_earn(extra[src], _source_name(src))
	if buffs.has("golden_touch"):
		_earn(3 * buffs.count("golden_touch"), "Golden Touch")
	if has_set("oro"):
		_earn(3, "Set Oro")
	var golds := 0
	for j in jokers:
		if joker_editions.get(j, "") == "gold":
			golds += 1
	_earn(2 * golds, "Comodín dorado")
	_earn(mini(chips / 5, interest_cap()), "Interés")

	carried_time = e.time_left
	event_pending = board_in_ante == 1
	if board_in_ante < BOARDS_PER_ANTE:
		board_in_ante += 1
	else:
		board_in_ante = 1
		ante += 1
	if ante > max_antes and not endless:
		score += int(floor(e.time_left)) * 1000
		ante = max_antes
		board_in_ante = BOARDS_PER_ANTE
		phase = Phase.WON
		return phase
	_ensure_boss()
	carried_time += ante_bonus(ante)
	time_buys = 0
	rerolls = 0
	_roll_shop()
	if boss:
		_offer_buffs()
		phase = Phase.PICK_BUFF
	else:
		_offer_jokers()
		phase = Phase.PICK_JOKER
	return phase


## Tras ganar: sigue jugando antes infinitos. Empieza eligiendo la mejora del jefe.
func go_endless() -> bool:
	if phase != Phase.WON or endless or max_antes < ANTES:
		return false
	endless = true
	_log(["endless"])
	ante = ANTES + 1
	board_in_ante = 1
	_ensure_boss()
	time_buys = 0
	rerolls = 0
	_roll_shop()
	_offer_buffs()
	phase = Phase.PICK_BUFF
	return true


## En el modo infinito cada ante nuevo sortea jefe (y segundo efecto desde el 5).
func _ensure_boss() -> void:
	while bosses.size() < ante:
		var keys: Array = Catalog.BOSSES.keys()
		keys.sort()
		var b: String = rng.pick(keys)
		bosses.append(b)
		boss_extras.append(_roll_extra(b) if asc(5) or bosses.size() >= 5 else "")


func _earn(n: int, label: String) -> void:
	if n <= 0:
		return
	chips += n
	last_breakdown.append({"label": label, "chips": n})


func _source_name(src: String) -> String:
	if Catalog.JOKERS.has(src):
		return Catalog.JOKERS[src]["name"]
	if Catalog.BUFFS.has(src):
		return Catalog.BUFFS[src]["name"]
	return src


# --- Recompensas ---------------------------------------------------------------

func _offer_jokers() -> void:
	offer.clear()
	var pool := _available_jokers()
	for i in 3:
		if pool.is_empty():
			break
		var j := _weighted_joker(pool)
		offer.append(j)
		pool.erase(j)


func _offer_buffs() -> void:
	offer.clear()
	var keys: Array = Catalog.BUFFS.keys()
	keys.sort()
	for b in rng.shuffled(keys).slice(0, 3):
		offer.append(b)


func pick_joker(id: String) -> bool:
	if phase != Phase.PICK_JOKER or not offer.has(id) or jokers.size() >= slots():
		return false
	jokers.append(id)
	offer.clear()
	_log(["pick_joker", id])
	_after_pick()
	return true


func skip_joker() -> void:
	if phase != Phase.PICK_JOKER:
		return
	chips += 2
	offer.clear()
	_log(["skip"])
	_after_pick()


func _after_pick() -> void:
	phase = Phase.HALL
	if event_pending:
		event_pending = false
		_start_event()


# --- Eventos ---------------------------------------------------------------------

func _start_event() -> void:
	var pool: Array = []
	for k in Catalog.EVENTS:
		if not events_seen.has(k):
			pool.append(k)
	pool.sort()
	if pool.is_empty():
		return
	event_id = rng.pick(pool)
	events_seen.append(event_id)
	event_result = ""
	phase = Phase.EVENT


## ¿Se puede elegir la opción i del evento actual?
func event_option_ok(i: int) -> bool:
	if i == 0:
		match event_id:
			"merchant":
				return carried_time > 8.0 and jokers.size() < slots() and not _jokers_of("rare").is_empty()
			"altar":
				return chips >= 4 and not _cards_without_edition().is_empty()
			"fountain":
				return chips >= 3 and not _cards_without_edition().is_empty()
			"thief":
				return chips >= 5
			"spirit":
				return not _cards_without_edition().is_empty()
			"gambler":
				return chips > 0
	return true


## Resuelve el evento con la opción i. Deja el resultado en event_result.
func resolve_event(i: int) -> bool:
	if phase != Phase.EVENT or not event_option_ok(i):
		return false
	_log(["event", i])
	var r := tr("No pasa nada.")
	match [event_id, i]:
		["merchant", 0]:
			carried_time -= 8.0
			var j: String = rng.pick(_jokers_of("rare"))
			jokers.append(j)
			r = tr("Te llevas %s.") % Catalog.JOKERS[j]["name"]
		["chest", 0]:
			if rng.next_int(2) == 0:
				chips += 10
				r = tr("¡Fichas! +10.")
			else:
				carried_time = maxf(1.0, carried_time - 8.0)
				r = tr("¡Era una bomba! −8 s.")
		["altar", 0]:
			chips -= 4
			r = _give_edition("holo")
		["altar", 1]:
			carried_time += 5.0
			r = tr("+5 s.")
		["fountain", 0]:
			chips -= 3
			r = _give_edition("marked")
		["fountain", 1]:
			carried_time += 6.0
			r = tr("+6 s.")
		["thief", 0]:
			chips -= 5
			r = tr("Se va silbando con tus 5 fichas.")
		["thief", 1]:
			if jokers.is_empty():
				r = tr("No tienes comodines. Se va con las manos vacías.")
			else:
				var j: String = rng.pick(jokers)
				jokers.erase(j)
				r = tr("Se lleva %s.") % Catalog.JOKERS[j]["name"]
		["spirit", 0]:
			carried_time = maxf(1.0, carried_time - 4.0)
			r = _give_edition("ghost")
		["spirit", 1]:
			chips += 2
			r = tr("+2 fichas.")
		["gambler", 0]:
			if rng.next_int(2) == 0:
				r = tr("¡Doble! +%d fichas.") % chips
				chips *= 2
			else:
				r = tr("Pierdes %d fichas.") % (chips - chips / 2)
				chips /= 2
	event_result = r
	phase = Phase.HALL
	return true


func _give_edition(edition: String) -> String:
	var c: CardData = rng.pick(_cards_without_edition())
	c.edition = edition
	return tr("%s ahora es %s.") % [c.pretty(), Catalog.EDITIONS[edition]["name"]]


func _cards_without_edition() -> Array:
	var out := []
	for c in deck:
		if c.edition == "":
			out.append(c)
	return out


func _jokers_of(rarity: String) -> Array:
	var out := []
	for k in _available_jokers():
		if Catalog.JOKERS[k]["rarity"] == rarity:
			out.append(k)
	return out


func pick_buff(id: String) -> bool:
	if phase != Phase.PICK_BUFF or not offer.has(id):
		return false
	buffs.append(id)
	offer.clear()
	phase = Phase.HALL
	_log(["pick_buff", id])
	return true


# --- Tienda --------------------------------------------------------------------

func _available_jokers() -> Array:
	var pool := []
	var keys: Array = Catalog.JOKERS.keys()
	keys.sort()
	var legend := has_legendary()
	for k in keys:
		if not jokers.has(k) and is_available(k) and not (legend and Catalog.is_legendary(k)):
			pool.append(k)
	return pool


func is_available(id: String) -> bool:
	return not Catalog.is_locked_by_default(id) or unlocked.has(id)


func _weighted_joker(pool: Array) -> String:
	var weights := []
	for k in pool:
		weights.append(Catalog.RARITY_WEIGHT[Catalog.JOKERS[k]["rarity"]])
	return rng.weighted(pool, weights)


func _roll_shop() -> void:
	shop_jokers.clear()
	var pool := _available_jokers()
	for i in 2:
		if pool.is_empty():
			break
		var j := _weighted_joker(pool)
		pool.erase(j)
		var item := {"id": j, "price": Catalog.RARITY_PRICE[Catalog.JOKERS[j]["rarity"]], "sold": false, "edition": _joker_edition_roll(j)}
		if item["edition"] != "":
			item["price"] += Catalog.JOKER_EDITIONS[item["edition"]]["price"]
		shop_jokers.append(item)
	shop_cards.clear()
	var missing := _missing_cards()
	var normals := []
	for c in deck:
		if c.special == "":
			normals.append(c)
	var specials := _special_pool()
	var weights := []
	for s in specials:
		weights.append(Catalog.SPECIAL_CARDS[s]["weight"])
	for i in (2 if deck_id == "miser" else 3):
		var sp: String = rng.weighted(specials, weights)
		var base: int = Catalog.SPECIAL_CARDS[sp]["price"]
		if not missing.is_empty():
			var c: CardData = rng.pick(missing)
			missing.erase(c)
			shop_cards.append({"kind": "new", "card": CardData.new(c.suit, c.value, sp), "special": sp, "price": base, "sold": false})
		elif not normals.is_empty():
			var c: CardData = rng.pick(normals)
			normals.erase(c)
			shop_cards.append({"kind": "upgrade", "card": c, "special": sp, "price": base, "sold": false})
	# una edición por tienda, sobre una carta del mazo
	var plain := _cards_without_edition()
	if not plain.is_empty():
		var ed: String = rng.pick(["holo", "ghost", "marked"])
		var c: CardData = rng.pick(plain)
		shop_cards.append({"kind": "edition", "card": c, "special": c.special, "edition": ed,
			"price": Catalog.EDITIONS[ed]["price"], "sold": false})


## Edición de un comodín de la tienda. Sale de un hash de la semilla y la
## mesa (no gasta números del RNG, así las semillas de antes no cambian).
func _joker_edition_roll(id: String) -> String:
	var h := hash([seed_value, ante, board_in_ante, endless, id])
	if posmod(h, 100) >= Catalog.JOKER_EDITION_CHANCE:
		return ""
	return Catalog.JOKER_EDITIONS.keys()[posmod(h / 100, Catalog.JOKER_EDITIONS.size())]


func _special_pool() -> Array:
	var specials: Array = []
	for k in Catalog.SPECIAL_CARDS.keys():
		if is_available(k):
			specials.append(k)
	specials.sort()
	return specials


## Cartas de ♦ y ♣ que aún no están en el mazo.
func _missing_cards() -> Array:
	var have := {}
	for c in deck:
		have[c.key()] = true
	var out := []
	for s in ["D", "C"]:
		for v in CardData.VALUES:
			if not have.has(v + s):
				out.append(CardData.new(s, v))
	return out


func buy_joker(i: int) -> bool:
	if i < 0 or i >= shop_jokers.size():
		return false
	var item := shop_jokers[i]
	var cost := price(item["price"])
	if item["sold"] or chips < cost or jokers.size() >= slots():
		return false
	chips -= cost
	item["sold"] = true
	jokers.append(item["id"])
	if item.get("edition", "") != "":
		joker_editions[item["id"]] = item["edition"]
	_log(["buy_joker", i])
	return true


func buy_card(i: int) -> bool:
	if i < 0 or i >= shop_cards.size():
		return false
	var item := shop_cards[i]
	var cost := card_price(item)
	if item["sold"] or chips < cost:
		return false
	chips -= cost
	item["sold"] = true
	if item["kind"] == "new":
		deck.append(item["card"])
	elif item["kind"] == "edition":
		if not deck.has(item["card"]):
			chips += cost
			item["sold"] = false
			return false
		(item["card"] as CardData).edition = item["edition"]
	else:
		(item["card"] as CardData).special = item["special"]
	_log(["buy_card", i])
	return true


func card_price(item: Dictionary) -> int:
	var base: int = item["price"]
	if jokers.has("alchemist"):
		base = int(ceil(base / 2.0))
	return price(base)


func buy_time() -> bool:
	var cost := time_price()
	if chips < cost:
		return false
	chips -= cost
	time_buys += 1
	bought_time += 10.0
	_log(["time"])
	return true


func reroll() -> bool:
	var cost := reroll_price()
	if chips < cost:
		return false
	chips -= cost
	rerolls += 1
	_roll_shop()
	_log(["reroll"])
	return true


func burn(card: CardData) -> bool:
	if not can_burn() or not deck.has(card):
		return false
	_log(["burn", deck.find(card)])
	chips -= burn_price()
	burns += 1
	deck.erase(card)
	return true


func sell_joker(id: String) -> bool:
	if not jokers.has(id):
		return false
	var gain := sell_price(id)
	jokers.erase(id)
	joker_editions.erase(id)
	chips += gain
	_log(["sell", id])
	return true


func _log(a: Array) -> void:
	actions.append(a)


## Cabecera para repetir la run: todo lo que fija su estado inicial.
func header() -> Dictionary:
	return {"seed": seed_value, "unlocked": unlocked.duplicate(), "deck": deck_id, "ascension": ascension,
		"max_antes": max_antes, "daily": daily}


func sell_price(id: String) -> int:
	var full: int = Catalog.RARITY_PRICE[Catalog.JOKERS[id]["rarity"]]
	# con Pawn Shop (aunque sea el que se vende) se recupera el precio entero
	var bonus := 3 if joker_editions.get(id, "") == "gold" else 0
	return (full if jokers.has("pawn_shop") else full / 2) + bonus


func accuracy() -> float:
	return float(stats["pairs"]) / stats["attempts"] if stats["attempts"] > 0 else 0.0
