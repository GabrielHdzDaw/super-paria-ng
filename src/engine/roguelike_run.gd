class_name RoguelikeRun
extends RefCounted
## Gestiona el mapa, las mesas, las compras y las recompensas de una run.
## La campaña completa recorre cinco barrios. La demo limita max_antes.
## start_board() crea la mesa y finish_board() procesa el resultado.
## La ruta del mapa determina los encuentros antes del jefe.

const ANTES := 5
const BOARDS_PER_ANTE := 3
const START_TIME := 44.0
## Apuesta del tahúr: ganas o pierdes esto, no el saldo entero.
const GAMBLE := 10 * GameUnits.BONUS
const START_GEMS := 2 * GameUnits.BONUS
const TIME_PER_PAIR := 2.0
const ANTE_BONUS := [10.0, 8.0, 6.0, 4.0, 3.0]
const MISS_COST := [1.0, 1.5, 2.0, 2.5, 3.0]
const BOARD_POINTS := 5000
## Mínimo de puntos por pareja en ambas modalidades (ver board_target).
const TARGET_PER_PAIR := 550
const TARGET_PER_PAIR_ANTE := 165
const BASE_SLOTS := 5
const BASE_INTEREST_CAP := 2
## Bonificaciones de gemas por mesa.
const BOARD_CHIPS := 2 * GameUnits.BONUS
const BOSS_CHIPS := 5 * GameUnits.BONUS
const TIME_CHIP_EVERY := 20  # un premio por cada 20 s sobrantes
const TIME_CHIP_CAP := 1
const COMBO_CHIP_CAP := 3
const INTEREST_EVERY := 15 * GameUnits.BONUS  # un premio por cada 15 que guardes
const MIN_DECK := 12
const MAX_DISCOUNT := 0.5
const MAX_ASCENSION := 8
## Jefes con modificador propio: los únicos que sirven de "segundo efecto".
const EXTRA_BOSSES := ["broken_clock", "mirror", "poltergeist", "shuffler", "taxman"]

## HALL = hay una mesa elegida lista para jugar. MAP = eligiendo destino en el
## mapa del ante. SHOP = dentro de una tienda del mapa.
enum Phase { HALL, BOARD, PICK_JOKER, PICK_BUFF, EVENT, WON, LOST, MAP, SHOP }

## Mapa: plantas de la torre entre la puerta y el jefe. Cada torre tiene una
## planta más que la anterior (3 en la primera), hasta MAX_MAP_ROWS.
const BASE_MAP_ROWS := 2
const MAX_MAP_ROWS := 9
const NODE_KINDS := ["board", "elite", "event", "shop", "joker", "card", "upgrade", "mystery"]
## Sin comodines gratis en el mapa: solo salen en la "?" (o se compran).
const NODE_WEIGHTS := [32, 10, 14, 10, 0, 8, 6, 14]
## Comodines a la venta en cada tienda (el primero, raro o mejor).
const SHOP_JOKERS := 3
## En qué puede convertirse la interrogación (los legendarios, poco probables).
const MYSTERY_KINDS := ["event", "elite", "joker", "legend_joker", "legend_buff"]
const MYSTERY_WEIGHTS := [46, 20, 22, 6, 6]
## Los comodines legendarios de la ? suelen venir con edición.
const LEGEND_EDITION_CHANCE := 75
const ELITE_CHIPS := 5 * GameUnits.BONUS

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

var ante := 1           # torre actual, 1..ANTES
var board_in_ante := 1  # mesas jugadas en este ante + 1 (para mostrar)
var boards_won := 0
var ranks := {}
var stock: Array[String] = []
var reserved := {}
var wager := -1
var highlights := {}
## La bolsa inicial no ayuda a llegar a la primera meta: la meta parte de ella.
var target_base := START_GEMS
var carried_time := START_TIME
var fever := false
var fever_saved := false
var score := START_GEMS
## Por qué terminó la run: "time" (sin tiempo) o "score" (sin los puntos mínimos).
var lost_reason := ""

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
var event_pending := false  # (de antes del mapa; ya no se usa)

# mapa del ante: map[fila] = [{kind, links: [columnas de la fila siguiente]}];
# la última fila es el jefe
var map: Array = []
var map_row := -1          # -1 = inicio del ante (aún no has elegido)
var map_col := 0
var map_path: Array = []   # [[fila, columna], ...] visitados en este ante
var node_kind := "board"   # mesa que toca: board | elite | boss
var elite_extra := ""      # efecto de jefe que lleva la mesa difícil
## Solo peleas de prueba de la galería dev: rival obligado y mesa del jefe
## final por la que se empieza.
var test_rival := ""
var test_stage := 0
var reveal := {}           # carta sorpresa recién conseguida (para la UI)
var mystery_result := ""   # en qué se convirtió la ? (para la UI)
var offer_editions := {}   # comodín ofrecido -> edición (legendarios de la ?)
var buff_double := false   # mejora legendaria: se aplica dos veces
var event_result := ""
var events_seen: Array[String] = []

# última mesa
var last_breakdown: Array[Dictionary] = []
var engine: GameEngine

# estadísticas
var stats := {"pairs": 0, "attempts": 0, "misses": 0, "best_combo": 0, "boards": 0}


## Ids desbloqueados (comodines y cartas especiales). Por defecto, todo.
var unlocked: Array = []


## Niveles de las mejoras permanentes (almas) con las que empezó esta run.
var meta := {}
## Modalidad de cartas (CardStyle): en "square" los comodines se ven como
## boosts y la tienda ofrece también las cartas de efecto ilustradas.
var style := "classic"


func _init(p_seed: int = -1, p_unlocked: Variant = null, p_deck := "classic", p_ascension := 0, p_meta := {}, p_style := "classic") -> void:
	meta = p_meta.duplicate()
	style = p_style if p_style in CardStyle.ALL else CardStyle.CLASSIC
	seed_value = p_seed if p_seed >= 0 else randi()
	ascension = clampi(p_ascension, 0, MAX_ASCENSION)
	unlocked = Catalog.UNLOCKS.keys() if p_unlocked == null else p_unlocked
	deck_id = p_deck if Catalog.DECKS.has(p_deck) and is_available(p_deck) else "classic"
	rng = SeededRng.new(seed_value)
	deck = CardData.suits_deck(["H", "S"])
	var all_bosses: Array = Catalog.BOSSES.keys()
	all_bosses.erase(Catalog.FINAL_BOSS)
	all_bosses.sort()
	for b in rng.shuffled(all_bosses).slice(0, ANTES):
		bosses.append(b)
	bosses[ANTES - 1] = Catalog.FINAL_BOSS
	for b in bosses:
		boss_extras.append(_roll_extra(b) if asc(5) else "")
	score += 2 * GameUnits.BONUS * lvl("start_chips")
	carried_time += 4.0 * lvl("start_time")
	if asc(1):
		score -= 2 * GameUnits.BONUS
	if asc(8):
		carried_time = 40.0
	match deck_id:
		"miser":
			score += 10 * GameUnits.BONUS
		"arcane":
			carried_time -= 10.0
			var specials := _special_pool()
			for c in rng.shuffled(deck).slice(0, 4):
				(c as CardData).special = rng.pick(specials)
	if lvl("start_joker") > 0:
		var commons := _jokers_of("common")
		commons.sort()
		if not commons.is_empty():
			var ar := SeededRng.new(posmod(hash([seed_value, "amulet"]), 2147483647))
			jokers.append(ar.pick(commons))
	_roll_shop()
	_gen_map()


## Run suelta con una sola mesa lista para jugar (galería dev): el rival o el
## jefe que se pida, con el tablero y la dificultad de ese barrio.
static func for_fight(kind: String, id: String, p_ante: int, stage := 0, p_style := "classic") -> RoguelikeRun:
	var r := RoguelikeRun.new(-1, null, "classic", 0, {}, p_style)
	r.ante = clampi(p_ante, 1, ANTES)
	r.phase = Phase.HALL
	r.carried_time = 90.0
	r.score = START_GEMS
	if kind == "boss":
		r.node_kind = "boss"
		r.bosses[r.ante - 1] = id
		r.test_stage = stage
	else:
		r.test_rival = id
	return r


# --- Consultas -------------------------------------------------------------

func is_boss_next() -> bool:
	return node_kind == "boss"


## Cuántas mesas seguidas tiene el próximo combate. Más cuanto más alta la torre;
## las difíciles, una más; los jefes, una por fase.
func board_waves(kind := node_kind) -> int:
	if kind == "boss":
		return 1 + Catalog.BOSS_PHASES.get(current_boss(), []).size() - (test_stage if is_final_next(kind) else 0)
	var n := 1 + (ante - 1) / 2
	if kind == "elite":
		n += 1
	return n


## Meta acumulada al limpiar la mesa (combos y cartas, sin contar el
## premio por superarla), en las dos modalidades. Si no llegas, la run termina
## igual que cuando se acaba el tiempo. Va por pareja jugada, así que crece con
## el tamaño del tablero y las fases.
func board_target() -> int:
	return _target_for(node_kind, current_rival())


## Primera mesa alcanzable por cada ruta, sin resolver eventos ni consumir azar.
func next_targets() -> Array[int]:
	var targets: Array[int] = []
	var columns := choices().duplicate()
	for row in range(next_row(), map.size()):
		var following := {}
		for col in columns:
			var node: Dictionary = map[row][col]
			var kind: String = node.kind
			if kind in ["board", "elite", "boss", "mystery"]:
				var target := _target_for("elite" if kind == "mystery" else kind, rival_at(row, col))
				if target not in targets:
					targets.append(target)
			if kind not in ["board", "elite", "boss"]:
				for link in node.links:
					following[link] = true
		columns = following.keys()
		if columns.is_empty():
			break
	if targets.is_empty():
		targets.append(board_target())
	targets.sort()
	return targets


func _target_for(kind: String, rival: String) -> int:
	var dims := board_dims(kind)
	var pairs := (dims.x * dims.y) / 2 * board_waves(kind)
	if is_final_next(kind):
		pairs = (dims.x * dims.y) / 2 * (board_waves(kind) - 1) + Catalog.sphere_pairs()
	var t := float(pairs * (TARGET_PER_PAIR + TARGET_PER_PAIR_ANTE * (ante - 1)))
	if is_final_next(kind):
		t *= 0.6  # reglas nuevas en cada mesa: cuesta mantener los combos
	elif kind == "boss":
		t *= 0.9 if current_boss() == "hound" else 1.1  # no eliges qué pareja buscar
	elif kind == "elite":
		t *= 1.05
	elif rival != "":
		t *= float(Rival.ROSTER[rival]["target"])
	return target_base + int(round(t / 500.0)) * 500


## Rival de la mesa que toca: solo en las mesas normales del mapa (no en la
## primera de la run) de los barrios que tienen rivales. Fijo para cada sitio.
func current_rival() -> String:
	if test_rival != "" and node_kind == "board":
		return test_rival
	if node_kind != "board" or map_row < 0 or phase == Phase.MAP:
		return ""
	return rival_at(map_row, map_col)


## Rival que espera en un destino del mapa (o "" si no hay).
func rival_at(r: int, c: int) -> String:
	if r < 0 or r >= map.size() or map[r][c]["kind"] != "board":
		return ""
	var pool := Rival.for_district(Districts.of(ante)["id"])
	if pool.is_empty():
		return ""
	pool.sort()
	return pool[posmod(hash([seed_value, ante, r, c]), pool.size())]


## Contra quién se juega la mesa que toca: {"kind", "id"}. kind es "boss",
## "elite" (un jefe que presta su efecto a la mesa difícil), "rival" o
## "dealer" (la primera mesa de la run, sin rival). El aspecto está en Cast.
func table_enemy() -> Dictionary:
	if is_boss_next():
		return {"kind": "boss", "id": current_boss()}
	if is_elite_next() and elite_extra != "":
		return {"kind": "elite", "id": elite_extra}
	if current_rival() != "":
		return {"kind": "rival", "id": current_rival()}
	return {"kind": "dealer", "id": ""}


## Reglas de la mesa que toca, para enseñarlas antes de jugar: lista de
## {"kind", "name", "text"} ya traducida. Salen de donde se definen (jefes,
## fases, rivales y barrios), así que un jefe nuevo aparece sin tocar esto.
func table_rules() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var add := func(kind: String, title: String, text: String): out.append({"kind": kind, "name": title, "text": text})
	var enemy := table_enemy()
	match enemy["kind"]:
		"boss":
			var boss: String = enemy["id"]
			add.call("boss", tr(Catalog.BOSSES[boss]["name"]).to_upper(), tr(Catalog.BOSSES[boss]["desc"]))
			var phases: Array = Catalog.BOSS_PHASES.get(boss, [])
			for i in phases.size():
				var effect := _phase_effect(phases[i])
				if effect != "":
					add.call("phase", tr("DESDE LA MESA %d") % (i + 2), tr(Catalog.BOSSES[effect]["desc"]))
			if boss == Catalog.FINAL_BOSS:
				for i in range(test_stage, Catalog.FINAL_STAGES.size()):
					add.call("phase", tr("MESA %d") % (i + 1), ". ".join(Catalog.final_lines(i).map(func(l): return tr(l[1]))))
			var extra := current_boss_extra()
			if extra != "":
				add.call("extra", tr("Y ADEMAS: ").strip_edges().trim_suffix(":"), tr(Catalog.BOSSES[extra]["desc"]))
		"elite":
			add.call("boss", tr(Catalog.BOSSES[enemy["id"]]["name"]).to_upper(), tr(Catalog.BOSSES[enemy["id"]]["desc"]))
		"rival":
			var r: Dictionary = Rival.ROSTER[enemy["id"]]
			add.call("rival", tr("RIVAL"), tr("LEVANTA DOS CARTAS CADA %d S. SI SON PAREJA, SE LA LLEVA.") % int(r["every"]))
	var rule := Districts.rule_of(ante)
	add.call("district", tr(rule[0]), tr(rule[1]))
	return out


## Jefe que describe lo que añade una fase ({"mod"} o {"rules"}), o "".
func _phase_effect(ph: Dictionary) -> String:
	if ph.has("mod"):
		return ph["mod"]
	if ph.has("rules"):
		for id in Catalog.BOSSES:
			if Catalog.boss_rules(id) == ph["rules"]:
				return id
	return ""


func meets_target(e: GameEngine) -> bool:
	return e.wallet + e.combo_score() + e.chips_earned >= board_target()


## Columnas × filas del tablero: crece en las torres altas.
func board_dims(kind := node_kind) -> Vector2i:
	if is_final_next(kind):
		return Vector2i(4, 4)  # muchas mesas seguidas: pequeñas y rápidas
	match mini(ante, 5):
		3:
			return Vector2i(5, 4)
		4:
			return Vector2i(6, 4)
		5:
			return Vector2i(6, 5)
	return Vector2i(4, 4)


func is_final_next(kind := node_kind) -> bool:
	return kind == "boss" and current_boss() == Catalog.FINAL_BOSS


func is_elite_next() -> bool:
	return node_kind == "elite"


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


## Plantas de la torre actual (sin contar la azotea del jefe).
func map_rows() -> int:
	return mini(BASE_MAP_ROWS + ante, MAX_MAP_ROWS)


func ante_bonus(a: int) -> float:
	var b: float = ANTE_BONUS[a - 1] if a <= ANTES else 0.0
	return b / 2.0 if asc(4) else b


## Almas que deja una run: más cuanto más lejos llegues.
static func souls_for(boards_won: int, bosses: int, won: bool, p_ascension: int) -> int:
	var s := boards_won + 4 * bosses + (15 if won else 0)
	return int(round(s * (1.0 + 0.15 * p_ascension)))


func lvl(id: String) -> int:
	return int(meta.get(id, 0))


func time_per_pair() -> float:
	return (1.5 if asc(7) else TIME_PER_PAIR) + 0.25 * lvl("pair_time")


func board_number() -> int:
	return boards_won + 1


func slots() -> int:
	return BASE_SLOTS + buffs.count("extra_pocket") + lvl("joker_slot")


func interest_cap() -> int:
	return maxi(0, BASE_INTEREST_CAP + lvl("interest") + (3 if jokers.has("piggy_bank") else 0) + 2 * buffs.count("compound_interest") - (1 if asc(6) else 0))


func discount() -> float:
	var d := 0.0
	if jokers.has("bargain_hunter"):
		d += 0.25
	d += 0.2 * buffs.count("shopaholic")
	return minf(d, MAX_DISCOUNT)


func price(base: int) -> int:
	var mult := (1.2 if asc(2) else 1.0) * (1.0 - 0.05 * lvl("shop_discount"))
	return maxi(1, int(round(base * mult * (1.0 - discount()))))


func preview_time() -> float:
	if deck_id == "blind" or (is_boss_next() and current_boss() == "fog"):
		return 0.5 if board_waves() > 1 else 0.0
	var dims := board_dims()
	var t := GameEngine.base_preview(dims.x * dims.y) + 1.0 * buffs.count("sharp_eye")
	if jokers.has("eagle_eye"):
		t += 1.0
	if has_set("vista"):
		t += 1.0
	if Districts.of(ante)["id"] == "casco":
		t *= 0.75  # Callejones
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
	var guard := 1.0 if has_set("guardia") else 0.0
	var base: float = MISS_COST[mini(ante, ANTES) - 1] + maxi(0, ante - ANTES) + (1.0 if asc(3) else 0.0)
	return maxf(0.0, base - buffs.count("thick_skin") - guard) * (1.0 - 0.1 * lvl("miss_guard"))


func available_time() -> float:
	return carried_time + bought_time


func can_pay(cost: int) -> bool:
	return available_time() > cost


func _spend_time(cost: int) -> void:
	var purchased := minf(bought_time, cost)
	bought_time -= purchased
	carried_time -= cost - purchased


func time_price() -> int:
	return 1000 * price(4 + 2 * time_buys)


func reroll_price() -> int:
	return price(2 + rerolls)


func burn_price() -> int:
	return price(4 + burns)


func can_burn() -> bool:
	return deck.size() > MIN_DECK and can_pay(burn_price())


# --- Mesa --------------------------------------------------------------------

## Crea el motor de la siguiente mesa. La escena llama a engine.start() tras
## repartir y la vista previa.
const TOOLS := {"eye": 4, "ice": 4, "shield": 5, "magnet": 4, "bolt": 7, "rewind": 6}
const PRIZES := [3 * GameUnits.BONUS, 5 * GameUnits.BONUS, 8 * GameUnits.BONUS, 0]

func buy_tool(id: String) -> bool:
	if phase != Phase.SHOP or not TOOLS.has(id) or stock.size() >= 2 or not can_pay(price(TOOLS[id])):
		return false
	_spend_time(price(TOOLS[id]))
	stock.append(id)
	_log(["tool", id])
	return true

func bet_label(index := wager) -> String:
	return ["×5  +%d" % GameUnits.amount(PRIZES[0]), tr("≤2 fallos") + "  +%d" % GameUnits.amount(PRIZES[1]), "GODLIKE  +%d" % GameUnits.amount(PRIZES[2]), tr("0 fallos") + "  + " + tr("Thick Skin")][index] if index >= 0 else ""

func bet_met(e: GameEngine) -> bool:
	return wager >= 0 and [e.best_combo >= 5, e.misses <= 2, e.best_combo >= 8, e.misses == 0][wager]

func bet(index: int) -> bool:
	if phase not in [Phase.MAP, Phase.HALL] or index < -1 or index >= PRIZES.size() or (index >= 0 and not can_pay(2)):
		return false
	wager = index
	_log(["bet", index])
	return true

func reserve_card(index: int) -> bool:
	if phase != Phase.SHOP or index < 0 or index >= shop_cards.size() or shop_cards[index].sold:
		return false
	var item := shop_cards[index]
	if is_held(item):
		reserved = {}
	else:
		reserved = item.duplicate()
		reserved.card = item.card.key()
	_log(["hold_card", index])
	return true

func is_held(item: Dictionary) -> bool:
	if item.has("id"):
		return reserved.get("id") == item.id
	return reserved.get("card") == item.card.key() and reserved.kind == item.kind and reserved.special == item.special and reserved.get("edition") == item.get("edition")

func _restore_card() -> void:
	var item := reserved.duplicate()
	var pool := _missing_cards() if item.kind == "new" else deck
	for card in pool:
		if card.key() != item.card:
			continue
		if item.kind == "new":
			item.card = CardData.new(card.suit, card.value, item.special)
		elif item.kind == "upgrade" and card.special == "" or item.kind == "edition" and card.edition == "":
			item.card = card
		else:
			return
		shop_cards = shop_cards.filter(func(other): return other.kind != item.kind or other.card.key() != card.key())
		shop_cards.push_front(item)
		return

func reserve(index: int) -> bool:
	if phase != Phase.SHOP or index < 0 or index >= shop_jokers.size() or shop_jokers[index].sold:
		return false
	var item := shop_jokers[index]
	reserved = {} if reserved.get("id") == item.id else item.duplicate()
	_log(["reserve", index])
	return true

func rank_of(id: String) -> int:
	return ranks.get(id, 1)

func can_take(id: String) -> bool:
	if jokers.has(id):
		return rank_of(id) < 3
	return jokers.size() < slots() and not (Catalog.is_legendary(id) and has_legendary())

func start_board() -> GameEngine:
	if wager >= 0:
		if can_pay(2):
			_spend_time(2)
		else:
			wager = -1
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
		if is_final_next():
			options["stage_rules"] = Catalog.final_rules(test_stage)
			options["stage_mods"] = Catalog.final_mods(test_stage, extra)
			options.merge(options["stage_rules"], true)
			options["base_time_per_pair"] = time_per_pair()
	elif current_rival() != "":
		mods.append(Rival.new(current_rival()))
	elif is_elite_next() and elite_extra != "":
		# mesa difícil: lleva uno de los efectos de jefe
		var em := Catalog.boss_modifier(elite_extra)
		if em:
			mods.append(em)
	var rule := Districts.rule_modifier(ante)
	if rule:
		mods.append(rule)
	options["modifiers"] = mods
	options["waves"] = board_waves()
	var dims := board_dims()
	if not options.has("cols"):
		options["cols"] = dims.x
		options["rows"] = dims.y
	if is_boss_next():
		var pm: Array = []
		var pr: Array = []
		for ph in Catalog.BOSS_PHASES.get(current_boss(), []):
			var list: Array = []
			if ph.has("mod"):
				list.append(Catalog.boss_modifier(ph["mod"]))
			pm.append(list)
			pr.append(ph.get("rules", {}))
		if is_final_next():
			pm = []
			pr = []
			for i in range(test_stage + 1, Catalog.FINAL_STAGES.size()):
				pm.append(Catalog.final_mods(i, current_boss_extra()))
				pr.append(Catalog.final_rules(i))
		options["phase_mods"] = pm
		options["phase_rules"] = pr
	bought_time = 0.0
	engine = GameEngine.new(options)
	engine.fever_guard = buffs.has("fever_guard")
	engine.fever = fever
	engine.fever_saved = fever_saved
	engine.tools.assign(stock)
	engine.wallet = score
	engine.ranks = ranks.duplicate()
	engine.owned.assign(jokers)
	return engine


## Cierra la mesa jugada. Devuelve la fase siguiente.
func finish_board() -> Phase:
	var e := engine
	fever = e.fever
	fever_saved = e.fever_saved
	_log(["board", e.inputs.duplicate()])
	stats["pairs"] += e.pairs
	stats["attempts"] += e.attempts
	stats["misses"] += e.misses
	stats["best_combo"] = maxi(stats["best_combo"], e.best_combo)
	var short := e.status == GameEngine.Status.WON and not meets_target(e)
	score = e.wallet + e.combo_score()
	stock.assign(e.tools)
	for key in e.contributions:
		highlights[key] = highlights.get(key, 0) + e.contributions[key]
	for c in e.broken_cards:
		deck.erase(c)
	if e.status != GameEngine.Status.WON or short:
		score += e.chips_earned
		lost_reason = "score" if short else "time"
		phase = Phase.LOST
		return phase

	target_base = board_target() + BOARD_POINTS
	boards_won += 1
	stats["boards"] += 1
	score += BOARD_POINTS
	var boss := is_boss_next()
	last_breakdown.clear()
	if wager >= 0:
		if bet_met(e):
			e.time_left += 2.0
			_earn(PRIZES[wager], "Apuesta")
			if wager == 3:
				buffs.append("thick_skin")
				last_breakdown.append({"label": "Thick Skin", "chips": 0})
		wager = -1
	_earn(BOARD_CHIPS, "Mesa superada")
	if node_kind == "elite":
		_earn(ELITE_CHIPS, "Mesa difícil")
	if boss:
		_earn(BOSS_CHIPS, "Jefe derrotado")
		if jokers.has("boss_hunter"):
			_earn(8 * GameUnits.BONUS, "Boss Hunter")
	_earn(GameUnits.BONUS * mini(int(e.time_left) / TIME_CHIP_EVERY, TIME_CHIP_CAP), "Tiempo sobrante")
	var combo_chips := 0
	# solo los combos grandes (x5 o más) dan gemas
	for b in e.banked:
		combo_chips += maxi(0, b["level"] - 4)
	_earn(GameUnits.BONUS * mini(combo_chips, COMBO_CHIP_CAP), "Combos")
	var extra := {}
	for entry in e.chip_log:
		extra[entry["source"]] = extra.get(entry["source"], 0) + entry["chips"]
	for src in extra:
		_earn(extra[src], _source_name(src))
	if buffs.has("golden_touch"):
		_earn(3 * GameUnits.BONUS * buffs.count("golden_touch"), "Golden Touch")
	if has_set("oro"):
		_earn(3 * GameUnits.BONUS, "Set Oro")
	var golds := 0
	for j in jokers:
		if joker_editions.get(j, "") == "gold":
			golds += 1
	_earn(2 * GameUnits.BONUS * golds, "Comodín dorado")
	_earn(GameUnits.BONUS * mini(score / INTEREST_EVERY, interest_cap()), "Interés")

	carried_time = minf(60.0, e.time_left) + maxf(0.0, e.time_left - 60.0) * 0.7
	var kind := node_kind
	node_kind = "board"
	board_in_ante += 1
	if boss:
		board_in_ante = 1
		ante += 1
	if ante > max_antes and not endless:
		score += int(floor(e.time_left)) * 1000
		ante = max_antes
		phase = Phase.WON
		return phase
	_ensure_boss()
	carried_time += ante_bonus(ante)
	if boss:
		_gen_map()
		_offer_buffs()
		phase = Phase.PICK_BUFF
	else:
		phase = Phase.MAP
	return phase


# --- Mapa ------------------------------------------------------------------------

## Genera el mapa del ante. Usa su propio RNG (hash de la semilla y el ante):
## así no gasta números del RNG de la run.
func _gen_map() -> void:
	var mr := SeededRng.new(posmod(hash([seed_value, ante, endless, "map"]), 2147483647))
	map = []
	# 1) la forma: filas de 2 o 3 destinos y el jefe arriba
	for r in map_rows():
		var row: Array = []
		var width := 2 + mr.next_int(2)
		for c in (2 if r == map_rows() - 1 else width):
			row.append({"kind": "", "links": []})
		map.append(row)
	map.append([{"kind": "boss", "links": []}])
	# 2) caminos: desde cada destino siempre hay dos a elegir (salvo hacia el jefe)
	for r in map.size() - 1:
		var a: Array = map[r]
		var b: Array = map[r + 1]
		for c in a.size():
			var t := float(c) / maxf(1.0, a.size() - 1) * (b.size() - 1)
			var links: Array = []
			if b.size() == 1:
				links = [0]
			elif t <= 0.0:
				links = [0, 1]
			elif t >= b.size() - 1:
				links = [b.size() - 2, b.size() - 1]
			elif is_equal_approx(t, roundf(t)):
				var k := int(roundf(t))
				links = [k, k + 1] if mr.next_int(2) == 0 else [k - 1, k]
			else:
				links = [int(floor(t)), int(ceil(t))]
			a[c]["links"] = links
		for d in b.size():
			var reached := false
			for n in a:
				reached = reached or (n["links"] as Array).has(d)
			if not reached:
				var src := clampi(roundi(float(d) / maxf(1.0, b.size() - 1) * (a.size() - 1)), 0, a.size() - 1)
				(a[src]["links"] as Array).append(d)
				(a[src]["links"] as Array).sort()
	# 3) qué hay en cada destino, con reglas para que cualquier camino tenga sentido
	_fights = []
	for r in map_rows():
		for d in map[r].size():
			map[r][d]["kind"] = _pick_kind(mr, r, d)
		# combates desde la última tienda, por el camino que menos lleve
		var row_f: Array = []
		for d in map[r].size():
			var k: String = map[r][d]["kind"]
			var f := _fights_before(r, d)
			row_f.append(0 if k == "shop" else f + (1 if k in ["board", "elite"] else 0))
		_fights.append(row_f)
	# desde cualquier destino siempre se puede ir a una mesa normal o difícil
	for r in map_rows() - 1:
		for n in map[r]:
			var kids: Array = []
			var fight := false
			for l in n["links"]:
				kids.append(map[r + 1][l])
				fight = fight or map[r + 1][l]["kind"] in ["board", "elite"]
			if fight:
				continue
			for kid in kids:
				if not "board" in _sibling_kinds(r + 1, map[r + 1].find(kid)):
					kid["kind"] = "board"
					break
			if not fight and not kids.any(func(k): return k["kind"] == "board"):
				kids[0]["kind"] = "board"
	map_row = -1
	map_col = 0
	map_path = []


## Al generar el mapa: combates seguros desde la última tienda en cada destino.
var _fights: Array = []
## Combates que hace falta ganar entre una tienda y la siguiente.
const FIGHTS_BEFORE_SHOP := 2


func _fights_before(r: int, d: int) -> int:
	if r == 0:
		return 0 if ante == 1 and not endless else 1  # el jefe recién vencido cuenta
	var best := 999
	for i in map[r - 1].size():
		if (map[r - 1][i]["links"] as Array).has(d):
			best = mini(best, _fights[r - 1][i])
	return best


## Padres de un destino (los de la fila anterior que llevan a él).
func _parents(r: int, d: int) -> Array:
	var out: Array = []
	if r <= 0:
		return out
	for n in map[r - 1]:
		if (n["links"] as Array).has(d):
			out.append(n)
	return out


## Lo que ya hay en los destinos que se eligen junto a este.
func _sibling_kinds(r: int, d: int) -> Array:
	var out: Array = []
	for p in _parents(r, d):
		for l in p["links"]:
			if l != d and map[r][l]["kind"] != "":
				out.append(map[r][l]["kind"])
	if r == 0:
		for i in map[0].size():
			if i != d and map[0][i]["kind"] != "":
				out.append(map[0][i]["kind"])
	return out


func _pick_kind(mr: SeededRng, r: int, d: int) -> String:
	var w := NODE_WEIGHTS.duplicate()
	if r == 0:
		w[NODE_KINDS.find("elite")] = 0
		w[NODE_KINDS.find("shop")] = 0  # la primera ruta empieza con una mesa
	if r == map_rows() - 1:
		return "shop" if d == 0 else "board"
	if r == map_rows() - 2:
		w[NODE_KINDS.find("shop")] = 0
	# nunca dos cosas iguales seguidas (salvo mesas normales), ni dos tiendas en
	# dos plantas seguidas aunque el camino dé la vuelta
	for p in _parents(r, d):
		var pk: String = p["kind"]
		if pk != "board":
			w[NODE_KINDS.find(pk)] = 0
		if pk == "shop":
			w[NODE_KINDS.find("shop")] = 0
	# a la tienda solo se llega habiendo peleado: así se pueden ganar gemas antes
	if _fights_before(r, d) < FIGHTS_BEFORE_SHOP:
		w[NODE_KINDS.find("shop")] = 0
	# entre los destinos que se ofrecen a la vez, nada repetido
	for k in _sibling_kinds(r, d):
		w[NODE_KINDS.find(k)] = 0
	var total := 0
	for x in w:
		total += x
	if total == 0:
		return "board"
	return mr.weighted(NODE_KINDS, w)


## Columnas de la fila siguiente a las que puedes ir.
func choices() -> Array:
	if map_row < 0:
		return range(map[0].size())
	if map_row >= map.size() - 1:
		return []
	return map[map_row][map_col]["links"]


func next_row() -> int:
	return map_row + 1


## Elige destino en el mapa.
func choose_node(col: int) -> bool:
	if phase != Phase.MAP or not choices().has(col):
		return false
	_log(["node", col])
	map_row += 1
	map_col = col
	map_path.append([map_row, col])
	reveal = {}
	mystery_result = ""
	_enter(map[map_row][col]["kind"])
	return true


func _enter(kind: String) -> void:
	match kind:
		"board", "boss":
			node_kind = kind
			phase = Phase.HALL
		"elite":
			node_kind = "elite"
			elite_extra = rng.pick(EXTRA_BOSSES)
			phase = Phase.HALL
		"event":
			phase = Phase.MAP
			_start_event()
		"shop":
			time_buys = 0
			rerolls = 0
			_roll_shop()
			phase = Phase.SHOP
		"joker":
			_offer_jokers()
			phase = Phase.PICK_JOKER
		"card":
			_surprise_card()
			phase = Phase.MAP
		"upgrade":
			_offer_buffs()
			phase = Phase.PICK_BUFF
		"mystery":
			var k: String = rng.weighted(MYSTERY_KINDS, MYSTERY_WEIGHTS)
			mystery_result = k
			match k:
				"legend_joker":
					_offer_legendary()
					phase = Phase.PICK_JOKER
				"legend_buff":
					buff_double = true
					_offer_buffs()
					phase = Phase.PICK_BUFF
				_:
					_enter(k)


## Sale de la tienda y vuelve al mapa.
func leave_shop() -> bool:
	if phase != Phase.SHOP:
		return false
	_log(["leave"])
	phase = Phase.MAP
	return true


## Carta sorpresa: una carta especial nueva para el mazo o una edición.
func _surprise_card() -> void:
	var plain := _cards_without_edition()
	if rng.next_int(2) == 0 or plain.is_empty():
		var specials := _special_pool()
		var weights := []
		for s in specials:
			weights.append(Catalog.SPECIAL_CARDS[s]["weight"])
		var sp: String = rng.weighted(specials, weights)
		var missing := _missing_cards()
		var base: CardData = rng.pick(missing) if not missing.is_empty() else rng.pick(deck)
		var c := CardData.new(base.suit, base.value, sp)
		deck.append(c)
		reveal = {"card": c, "kind": "new", "text": tr("CARTA NUEVA PARA EL MAZO: ") + tr(Catalog.SPECIAL_CARDS[sp]["name"]).to_upper()}
	else:
		var ed: String = rng.pick(["holo", "ghost", "marked"])
		var c: CardData = rng.pick(plain)
		c.edition = ed
		reveal = {"card": c, "kind": "edition", "text": tr("%s ahora es %s.") % [c.pretty(style == CardStyle.SQUARE), tr(Catalog.EDITIONS[ed]["name"])]}


## Comodines legendarios de la ?: casi siempre con edición. Si ya tienes uno
## (solo uno por run) o no quedan, salen raros.
func _offer_legendary() -> void:
	offer.clear()
	offer_editions.clear()
	var pool := _jokers_of("legendary")
	if pool.is_empty():
		pool = _jokers_of("rare")
	pool = rng.shuffled(pool)
	for j in pool.slice(0, 2):
		offer.append(j)
		if rng.next_int(100) < LEGEND_EDITION_CHANCE:
			offer_editions[j] = rng.pick(Catalog.JOKER_EDITIONS.keys())


## Tras ganar: sigue jugando antes infinitos. Empieza eligiendo la mejora del jefe.
func go_endless() -> bool:
	if phase != Phase.WON or endless or max_antes < ANTES:
		return false
	endless = true
	_log(["endless"])
	ante = ANTES + 1
	board_in_ante = 1
	node_kind = "board"
	_ensure_boss()
	_gen_map()
	_offer_buffs()
	phase = Phase.PICK_BUFF
	return true


## En el modo infinito cada ante nuevo sortea jefe (y segundo efecto desde el 5).
func _ensure_boss() -> void:
	while bosses.size() < ante:
		var keys: Array = Catalog.BOSSES.keys()
		keys.erase(Catalog.FINAL_BOSS)
		keys.sort()
		var b: String = rng.pick(keys)
		if (bosses.size() + 1) % ANTES == 0:
			b = Catalog.FINAL_BOSS
		bosses.append(b)
		boss_extras.append(_roll_extra(b) if asc(5) or bosses.size() > ANTES else "")


func _earn(n: int, label: String) -> void:
	if n <= 0:
		return
	score += n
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
	if buff_double or buffs.has("fever_guard"):
		keys.erase("fever_guard")
	keys.sort()
	for b in rng.shuffled(keys).slice(0, 3):
		offer.append(b)


func pick_joker(id: String) -> bool:
	if phase != Phase.PICK_JOKER or not offer.has(id) or jokers.size() >= slots():
		return false
	jokers.append(id)
	if offer_editions.has(id):
		joker_editions[id] = offer_editions[id]
	offer.clear()
	offer_editions.clear()
	_log(["pick_joker", id])
	_after_pick()
	return true


func skip_joker() -> void:
	if phase != Phase.PICK_JOKER:
		return
	score += GameUnits.BONUS
	offer.clear()
	offer_editions.clear()
	_log(["skip"])
	_after_pick()


func _after_pick() -> void:
	phase = Phase.MAP


# --- Eventos ---------------------------------------------------------------------

func _start_event() -> void:
	var pool: Array = []
	for k in Catalog.EVENTS:
		if not events_seen.has(k):
			pool.append(k)
	if pool.is_empty():
		# con el mapa hay más eventos que tipos: cuando se acaban, se repiten
		events_seen.clear()
		pool = Catalog.EVENTS.keys()
	pool.sort()
	event_id = rng.pick(pool)
	events_seen.append(event_id)
	event_result = ""
	phase = Phase.EVENT


## ¿Se puede elegir la opción i del evento actual?
func event_option_ok(i: int) -> bool:
	if i == 0:
		match event_id:
			"merchant":
				return can_pay(8) and jokers.size() < slots() and not _jokers_of("rare").is_empty()
			"altar":
				return can_pay(4) and not _cards_without_edition().is_empty()
			"fountain":
				return can_pay(3) and not _cards_without_edition().is_empty()
			"thief":
				return can_pay(5)
			"spirit":
				return not _cards_without_edition().is_empty()
			"gambler":
				return score >= GAMBLE
	return true


## Resuelve el evento con la opción i. Deja el resultado en event_result.
func resolve_event(i: int) -> bool:
	if phase != Phase.EVENT or not event_option_ok(i):
		return false
	_log(["event", i])
	var r := tr("No pasa nada.")
	match [event_id, i]:
		["merchant", 0]:
			_spend_time(8)
			var j: String = rng.pick(_jokers_of("rare"))
			jokers.append(j)
			r = tr("Te llevas %s.") % tr(Catalog.JOKERS[j]["name"])
		["chest", 0]:
			if rng.next_int(2) == 0:
				score += 6 * GameUnits.BONUS
				r = tr("¡Gemas! +30000.")
			else:
				carried_time = maxf(1.0, carried_time - 8.0)
				r = tr("¡Era una bomba! −8 s.")
		["altar", 0]:
			_spend_time(4)
			r = _give_edition("holo")
		["altar", 1]:
			carried_time += 5.0
			r = tr("+5 s.")
		["fountain", 0]:
			_spend_time(3)
			r = _give_edition("marked")
		["fountain", 1]:
			carried_time += 6.0
			r = tr("+6 s.")
		["thief", 0]:
			_spend_time(5)
			r = tr("Se va silbando con tus 5 s.")
		["thief", 1]:
			if jokers.is_empty():
				r = tr("No tienes comodines. Se va con las manos vacías.")
			else:
				var j: String = rng.pick(jokers)
				jokers.erase(j)
				r = tr("Se lleva %s.") % tr(Catalog.JOKERS[j]["name"])
		["spirit", 0]:
			carried_time = maxf(1.0, carried_time - 4.0)
			r = _give_edition("ghost")
		["spirit", 1]:
			score += 2 * GameUnits.BONUS
			r = tr("+10000 gemas.")
		["gambler", 0]:
			if rng.next_int(2) == 0:
				r = tr("¡Doble! +%d gemas.") % GameUnits.amount(GAMBLE)
				score += GAMBLE
			else:
				r = tr("Pierdes %d gemas.") % GameUnits.amount(GAMBLE)
				score -= GAMBLE
	event_result = r
	phase = Phase.MAP
	return true


func _give_edition(edition: String) -> String:
	var c: CardData = rng.pick(_cards_without_edition())
	c.edition = edition
	return tr("%s ahora es %s.") % [c.pretty(style == CardStyle.SQUARE), tr(Catalog.EDITIONS[edition]["name"])]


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
	if buff_double:
		buffs.append(id)  # mejora legendaria: doble
		buff_double = false
	offer.clear()
	phase = Phase.MAP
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


func _roll_shop(refresh := false) -> void:
	shop_jokers.clear()
	var pool := _available_jokers()
	for id in jokers:
		if rank_of(id) < 3:
			pool.append(id)
	if reserved.has("id"):
		if pool.has(reserved.id):
			shop_jokers.append(reserved.duplicate())
			pool.erase(reserved.id)
		if not refresh:
			reserved = {}
	for i in range(shop_jokers.size(), SHOP_JOKERS):
		if pool.is_empty():
			break
		# el primero de cada tienda es raro o legendario: lo bueno se compra aquí
		var good := pool.filter(func(k): return Catalog.JOKERS[k]["rarity"] in ["rare", "legendary"])
		var upgrades := pool.filter(func(k): return jokers.has(k))
		var j := _weighted_joker(upgrades if i == 1 and not upgrades.is_empty() else (good if i == 0 and not good.is_empty() else pool))
		pool.erase(j)
		var item := {"id": j, "price": Catalog.RARITY_PRICE[Catalog.JOKERS[j]["rarity"]], "sold": false, "edition": _joker_edition_roll(j)}
		if jokers.has(j):
			item.edition = ""
			item.price += 4 * rank_of(j)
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
	# la ilustrada ofrece una carta más: el mazo se construye en la tienda
	for i in (2 if deck_id == "miser" else 3) + (1 if style == CardStyle.SQUARE else 0):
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
	if reserved.has("card"):
		_restore_card()
		if not refresh or not shop_cards.any(is_held):
			reserved = {}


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
		if is_available(k) and Catalog.special_in_style(k, style):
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
	if item["sold"] or not can_pay(cost) or not can_take(item.id):
		return false
	_spend_time(cost)
	item["sold"] = true
	if reserved.get("id") == item.id:
		reserved = {}
	if jokers.has(item.id):
		ranks[item.id] = rank_of(item.id) + 1
	else:
		jokers.append(item.id)
	if item.get("edition", "") != "":
		joker_editions[item["id"]] = item["edition"]
	_log(["buy_joker", i])
	return true


func buy_card(i: int) -> bool:
	if i < 0 or i >= shop_cards.size():
		return false
	var item := shop_cards[i]
	if item.kind != "new" and not deck.has(item.card):
		return false
	var cost := card_price(item)
	if item["sold"] or not can_pay(cost):
		return false
	_spend_time(cost)
	item["sold"] = true
	if is_held(item):
		reserved = {}
	if item["kind"] == "new":
		deck.append(item["card"])
	elif item["kind"] == "edition":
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
	if score < cost:
		return false
	score -= cost
	time_buys += 1
	bought_time += 10.0
	_log(["time"])
	return true


func reroll() -> bool:
	var cost := reroll_price()
	if not can_pay(cost):
		return false
	_spend_time(cost)
	rerolls += 1
	_roll_shop(true)
	_log(["reroll"])
	return true


func burn(card: CardData) -> bool:
	if not can_burn() or not deck.has(card):
		return false
	_log(["burn", deck.find(card)])
	_spend_time(burn_price())
	burns += 1
	deck.erase(card)
	for item in shop_cards:
		if item.card == card:
			if is_held(item):
				reserved = {}
			item.sold = true
	return true


func sell_joker(id: String) -> bool:
	if not jokers.has(id):
		return false
	var gain := sell_price(id)
	jokers.erase(id)
	ranks.erase(id)
	joker_editions.erase(id)
	carried_time += gain
	_log(["sell", id])
	return true


func _log(a: Array) -> void:
	actions.append(a)


## Cabecera para repetir la run: todo lo que fija su estado inicial.
func header() -> Dictionary:
	return {"seed": seed_value, "unlocked": unlocked.duplicate(), "deck": deck_id, "ascension": ascension,
		"max_antes": max_antes, "daily": daily, "meta": meta.duplicate(), "style": style}


func sell_price(id: String) -> int:
	var full: int = Catalog.RARITY_PRICE[Catalog.JOKERS[id]["rarity"]]
	# con Pawn Shop (aunque sea el que se vende) se recupera el precio entero
	var bonus := 3 if joker_editions.get(id, "") == "gold" else 0
	return (full if jokers.has("pawn_shop") else full / 2) + bonus


func accuracy() -> float:
	return float(stats["pairs"]) / stats["attempts"] if stats["attempts"] > 0 else 0.0
