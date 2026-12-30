class_name GameEngine
extends RefCounted
## Motor de una mesa de parejas. Sin temporizadores ni nodos: el host llama a
## tick() cada segundo y a hide_miss() tras un fallo, así que es determinista
## y se prueba sin esperas. Todo cambio se anuncia con la señal `event`.
##
## Eventos: start, flip, match, miss, miss_hidden, combo_banked, combo_protected,
## tick, time_changed, swap, peek, rearrange, chips, bonus, freeze, combo_boost,
## called, won, lost.

signal event(type: String, data: Dictionary)

const COLS := 4  # columnas por defecto
## Combo máximo (GODLIKE): al llegar se cobra y se empieza otro.
const COMBO_CAP := 8
const COMBOS := {
	2: {"name": "GREAT", "score": 2000},
	3: {"name": "COOL", "score": 3250},
	4: {"name": "CRAZY", "score": 5500},
	5: {"name": "MANIAC", "score": 7750},
	6: {"name": "INSANE", "score": 9000},
	7: {"name": "SEER", "score": 12500},
	8: {"name": "GODLIKE", "score": 16000},
}

enum Status { READY, PLAYING, WON, LOST }

var tools: Array[String] = []
var owned: Array[String] = []
var wallet := 0
var ranks := {}
var contributions := {}
var shield := false
var double_next := false
var rewind_level := 0
var rewind_credit := 0
var _restored_level := 0
var blocked_id := ""
var _blocked: GameModifier

func use_tool(index: int) -> bool:
	if status != Status.PLAYING or locked or index < 0 or index >= tools.size():
		return false
	var id := tools[index]
	var partner := -1
	if id == "magnet" and first != -1:
		for i in hidden_indices():
			if is_pair(cards[first], cards[i]):
				partner = i
				break
	if (id == "magnet" and partner < 0) or (id == "shield" and shield) or (id == "bolt" and double_next) or (id == "rewind" and (combo != 0 or rewind_level == 0)):
		return false
	inputs.append("use%d" % index)
	tools.remove_at(index)
	match id:
		"eye": peek(hidden_indices(), id)
		"ice": freeze(5, id)
		"shield": shield = true
		"magnet": peek([partner], id)
		"bolt": double_next = true
		"rewind":
			rewind_credit = int(banked.back().score) if rewind_level >= 2 else 250
			_restored_level = rewind_level
			boost_combo(rewind_level, id)
			rewind_level = 0
	_emit("used", {"id": id})
	return true

func block_next() -> void:
	if _blocked:
		modifiers.append(_blocked)
		_blocked = null
	blocked_id = ""
	var candidates := modifiers.filter(func(m): return owned.has(m.id))
	if candidates.is_empty():
		return
	_blocked = candidates[0]
	blocked_id = _blocked.id
	modifiers.erase(_blocked)
	_emit("blocked", {"id": blocked_id})

var cards: Array[CardData] = []
var face_up: Array[bool] = []
var matched: Array[bool] = []
## Cartas que ya se han levantado alguna vez (comodín Photographic Memory).
var seen: Array[bool] = []
var first := -1
var second := -1
var locked := true
var status := Status.READY

var combo := 0
var fever := false
var fever_guard := false
var fever_saved := false
# Solo se duplica el incremento ganado después de alcanzar GODLIKE.
var _fever_points := 0
var _pair_fever := false
var _fever_base := 0
var best_combo := 0
var banked: Array[Dictionary] = []
var pairs := 0
var attempts := 0
var misses := 0
## Fallos en la mesa actual (se reinicia con cada mesa nueva de un combate).
var board_misses := 0
## Parejas que se ha llevado el rival de la mesa (Rival).
var rival_pairs := 0

var timed := true
var time_left := 0.0
var time_scale := 1.0
var time_per_pair := 0.0
var miss_cost := 0.0
var ticks := 0
## Segundos de reloj congelado que quedan (carta Frozen).
var freeze_ticks := 0

## Sin tope de combo (comodín Infinity): por encima de 8 cada pareja vale ×1,25.
var uncapped := false
## Solo presentación: el jefe The Thief tapa los palos.
var hide_suits := false
## Puntos extra fuera de los combos (edición Holo).
var bonus_score := 0
var singles_score := 0

var chips_earned := 0
var chip_log: Array[Dictionary] = []
var broken_cards: Array[CardData] = []

var pair_mode := "same"
## Mesas múltiples: al limpiar una sale otra, hasta `waves`. El reloj y el
## combo siguen de una a otra. Cada mesa puede traer efectos propios (fases de
## un jefe): `phase_mods[i]` y `phase_rules[i]` para la mesa i + 1.
var wave := 1
var waves := 1
## Tamaño del tablero. Si las cartas son impares, una se queda sin pareja.
var cols := COLS
var rows := 4
var phase_mods: Array = []
var phase_rules: Array = []
## Regla del Sabueso: la mesa levanta una carta y el jugador busca su pareja de
## un solo toque. La carta sigue levantada hasta que la encuentra.
var called := false
## Lado de cada mesita cuando el tablero son varias (la esfera del jefe final):
## cada fila del tablero es una mesita de panel x panel. 0 = una sola mesa.
var panel := 0
## Cuántas veces sale cada pareja distinta (2 = cuatro cartas iguales).
var copies := 1
## Reglas de la mesa actual (las de su fase) para que el host las presente.
var stage_rules := {}
## Efectos que solo duran la mesa actual (fases con "solo").
var _stage_mods: Array = []
var board_pairs := 0
## Parejas que hay en la mesa actual (sin contar la carta suelta).
var built_pairs := 8
var _deck: Array = []
var _n_pairs := 8
var _base_per_pair := 0.0
var _mode := "same"
## Entradas del host en orden ("s" start, "f" flip, "t" tick, "h" hide_miss,
## "w" seguir con la mesa siguiente):
## con la misma semilla reproducen la mesa exacta (ver Replay).
var inputs: Array = []
var modifiers: Array[GameModifier] = []
var rng: SeededRng


## options: seed, deck (Array[CardData]), pairs (8), pair_mode ("same" |
## "two_faced"), timed, time, time_per_pair, miss_cost, modifiers.
func _init(options: Dictionary = {}) -> void:
	rng = SeededRng.new(options.get("seed", randi()))
	timed = options.get("timed", true)
	time_left = float(options.get("time", 90.0))
	time_per_pair = float(options.get("time_per_pair", 0.0))
	_base_per_pair = float(options.get("base_time_per_pair", time_per_pair))
	miss_cost = float(options.get("miss_cost", 0.0))
	hide_suits = options.get("hide_suits", false)
	for m in options.get("modifiers", []):
		modifiers.append(m)
	_deck = options.get("deck", CardData.full_deck())
	cols = int(options.get("cols", COLS))
	rows = int(options.get("rows", 4))
	_n_pairs = int(options.get("pairs", (cols * rows) / 2))
	_mode = options.get("pair_mode", "same")
	waves = maxi(1, int(options.get("waves", 1)))
	phase_mods = options.get("phase_mods", [])
	phase_rules = options.get("phase_rules", [])
	stage_rules = options.get("stage_rules", {})
	called = options.get("called", false)
	panel = int(options.get("panel", 0))
	copies = maxi(1, int(options.get("copies", 1)))
	for m in options.get("stage_mods", []):
		modifiers.append(m)
		_stage_mods.append(m)
	_build_board(_deck, _n_pairs, _mode)


func _build_board(deck: Array, n_pairs: int, mode: String) -> void:
	cards.clear()
	if mode == "two_faced":
		var by_value := {}
		for c: CardData in deck:
			if not by_value.has(c.value):
				by_value[c.value] = {"red": [], "black": []}
			by_value[c.value]["red" if c.is_red() else "black"].append(c)
		var ok_values := []
		for v in CardData.VALUES:
			if by_value.has(v) and by_value[v]["red"].size() > 0 and by_value[v]["black"].size() > 0:
				ok_values.append(v)
		if ok_values.size() >= n_pairs:
			pair_mode = "two_faced"
			for v in rng.shuffled(ok_values).slice(0, n_pairs):
				cards.append(rng.pick(by_value[v]["red"]))
				cards.append(rng.pick(by_value[v]["black"]))
	var lone: CardData = null
	if cards.is_empty():
		pair_mode = "same"
		var pool := rng.shuffled(deck)
		var distinct := ceili(float(n_pairs) / copies)
		var picked: Array = pool.slice(0, distinct)
		if copies > 1:
			pool = picked.duplicate()
		while picked.size() < n_pairs:  # mazo corto: se repiten cartas
			picked.append(pool[picked.size() % pool.size()])
		for c in picked:
			cards.append(c)
			cards.append(c)
		if pool.size() > n_pairs:
			lone = pool[n_pairs]
	built_pairs = cards.size() / 2
	if cols * rows > cards.size():  # tablero impar: una carta sin pareja
		if lone == null:
			lone = deck[0]
			for c: CardData in deck:
				var used := false
				for x in cards:
					used = used or is_pair(x, c)
				if not used:
					lone = c
					break
		cards.append(lone)
	var shuffled := rng.shuffled(cards)
	cards.assign(shuffled)
	face_up.resize(cards.size())
	face_up.fill(false)
	matched.resize(cards.size())
	matched.fill(false)
	seen.resize(cards.size())
	seen.fill(false)


## Vista previa de base según el tamaño de la mesa: 1 s para 16 cartas
## (4x4) y proporcional a partir de ahí (6x5, 30 cartas: 1,9 s).
static func base_preview(n_cards: int) -> float:
	return snappedf(maxf(1.0, n_cards / 16.0), 0.05)


func is_pair(a: CardData, b: CardData) -> bool:
	if pair_mode == "two_faced":
		return a.value == b.value and a.is_red() != b.is_red()
	return a.suit == b.suit and a.value == b.value


func start() -> void:
	inputs.append("s")
	status = Status.PLAYING
	locked = false
	if modifiers.any(func(m): return m.id == "collector"):
		block_next()
	_emit("start", {})
	for m in modifiers:
		m.on_start(self)
	_call_card()


func can_flip(i: int) -> bool:
	return status == Status.PLAYING and not locked and i >= 0 and i < cards.size() \
		and not matched[i] and not face_up[i]


## Voltea la carta i. Devuelve false si no se puede.
func flip(i: int) -> bool:
	if not can_flip(i):
		return false
	inputs.append(i)
	face_up[i] = true
	seen[i] = true
	_emit("flip", {"index": i})
	if first == -1:
		first = i
		return true
	second = i
	attempts += 1
	var a := first
	var b := second
	if is_pair(cards[a], cards[b]):
		_on_match(a, b)
	else:
		_on_miss()
	return true


# Se evalúa al terminar los modificadores para incluir cambios como Megáfono.
func _settle_fever() -> void:
	if _pair_fever:
		var current := _raw_pending()
		_fever_points += maxi(0, current - _fever_base)
		_fever_base = current


func _advance_combo(n: int) -> void:
	var previous := combo
	combo += n
	best_combo = maxi(best_combo, combo)
	if not fever and previous < COMBO_CAP and combo >= COMBO_CAP:
		fever = true
		fever_saved = false
		_emit("fever", {"active": true})


func live_score() -> int:
	return combo_score() + (pending_score() if status == Status.PLAYING else 0)


func _on_match(a: int, b: int) -> void:
	var outer := _pair_fever
	_settle_fever()  # una pareja automática puede interrumpir a otra
	_pair_fever = fever
	_fever_base = _raw_pending()
	rewind_level = 0
	_restored_level = 0
	matched[a] = true
	matched[b] = true
	pairs += 1
	board_pairs += 1
	_advance_combo(1)
	first = -1
	second = -1
	_emit("match", {"fever": _pair_fever, "left": built_pairs - board_pairs, "a": a, "b": b, "combo": combo, "card": cards[a]})
	if time_per_pair != 0.0:
		add_time(time_per_pair, "pair")
	for m in modifiers:
		if status != Status.PLAYING:
			break
		m.on_match(self, a, b)
	# GODLIKE es el tope: el combo se cobra y la cadena vuelve a empezar, así
	# que jugar perfecto en tableros grandes sigue sumando (salvo con Infinity,
	# que no tiene tope)
	for id in ranks:
		if ranks[id] == 3 and id != blocked_id and combo == 3:
			if id == "lucky_seven":
				add_score(rng.pick([700, 1400, 3500]), id)
				continue
			if id == "greed" and time_left <= 10.0:
				add_score(3000, id)
				continue
			if id == "elephant_memory" and board_misses == 0:
				add_score(1500, id)
			match Catalog.JOKERS[id].tag:
				"tiempo": add_time(3, id)
				"oro": award_chips(GameUnits.BONUS, id)
				"vista": peek(hidden_indices().slice(0, 2), id)
				"guardia": shield = true
				_: add_score(750, id)
	_settle_fever()
	if status == Status.PLAYING and not uncapped and combo >= COMBO_CAP:
		_bank_combo()
		combo = 0
		_emit("combo_capped", {})
	if status == Status.PLAYING and board_pairs >= built_pairs and wave < waves:
		_next_wave()
	elif status == Status.PLAYING and board_pairs >= built_pairs:
		_bank_combo()
		status = Status.WON
		locked = true
		_emit("won", {})
	_pair_fever = outer
	_fever_base = _raw_pending()
	_call_card()


## Regla del Sabueso: levanta una carta al azar que tenga pareja tapada.
func _call_card() -> void:
	if not called or status != Status.PLAYING or locked or first != -1:
		return
	var hidden := hidden_indices()
	for i: int in rng.shuffled(hidden):
		for j in hidden:
			if j != i and is_pair(cards[i], cards[j]):
				first = i
				face_up[i] = true
				seen[i] = true
				_emit("flip", {"index": i})
				_emit("called", {"index": i, "card": cards[i]})
				return


## Mesa limpia pero quedan más: se reparte la siguiente (el combo sigue vivo).
## El host la presenta y llama a resume_wave() para seguir jugando.
func _next_wave() -> void:
	locked = true
	first = -1
	second = -1
	wave += 1
	board_pairs = 0
	board_misses = 0
	var i := wave - 2
	var mode := _mode
	var rules: Dictionary = phase_rules[i] if i < phase_rules.size() else {}
	stage_rules = rules
	if rules.get("solo", false):
		_drop_stage()
	if not rules.is_empty():
		called = rules.get("called", called)
		cols = int(rules.get("cols", cols))
		rows = int(rules.get("rows", rows))
		panel = int(rules.get("panel", panel))
		copies = int(rules.get("copies", copies))
		_n_pairs = int(rules.get("pairs", _n_pairs))
		mode = rules.get("pair_mode", mode)
		hide_suits = rules.get("hide_suits", hide_suits)
		if rules.has("time_per_pair"):
			time_per_pair = float(rules["time_per_pair"])
	_build_board(_deck, _n_pairs, mode)
	var fresh: Array = []
	if i < phase_mods.size():
		for m in phase_mods[i]:
			modifiers.append(m)
			fresh.append(m)
			if rules.get("solo", false):
				_stage_mods.append(m)
	if modifiers.any(func(m): return m.id == "collector"):
		block_next()
	_emit("wave", {"wave": wave, "waves": waves})
	for m in fresh:
		m.on_start(self)
	if rules.has("time_bonus"):
		add_time(float(rules["time_bonus"]), "phase")


## Fase con reglas propias: se van los efectos de la mesa anterior.
func _drop_stage() -> void:
	if _blocked:
		modifiers.append(_blocked)
		_blocked = null
		blocked_id = ""
		_emit("blocked", {"id": ""})
	for m in _stage_mods:
		modifiers.erase(m)
	_stage_mods.clear()
	time_per_pair = _base_per_pair
	time_scale = 1.5 if modifiers.any(func(m): return m.id == "broken_clock") else 1.0


func resume_wave() -> void:
	inputs.append("w")
	if modifiers.any(func(m): return m.id == "looking_glass"):
		var order: Array[int] = []
		for i in cards.size():
			order.append(cards.size() - i - 1)
		rearrange(order)
	locked = false
	_call_card()


func _on_miss() -> void:
	if fever:
		if fever_guard and not fever_saved:
			fever_saved = true
			_emit("fever_saved", {})
		else:
			fever = false
			_emit("fever", {"active": false})
	misses += 1
	board_misses += 1
	locked = true
	var protected := shield and combo > 0
	if protected:
		shield = false
	for m in modifiers:
		if protected:
			break
		if m.protect_combo(self):
			protected = true
			break
	if protected:
		_emit("combo_protected", {"combo": combo})
	else:
		_bank_combo()
		var broken := combo
		rewind_level = combo
		combo = 0
		_emit("miss", {"a": first, "b": second, "broken": broken})
	if protected:
		_emit("miss", {"a": first, "b": second, "broken": 0})
	if miss_cost != 0.0:
		var factor := 1.0
		for m in modifiers:
			factor *= m.miss_cost_factor(self)
		if factor > 0.0:
			add_time(-miss_cost * factor, "miss")
	for m in modifiers:
		m.on_miss(self)


## El host la llama cuando termina de enseñar el fallo.
func hide_miss() -> void:
	if first == -1 or second == -1:
		return
	inputs.append("h")
	var a := first
	var b := second
	# la carta que enseña el Sabueso se queda levantada
	face_up[a] = called
	face_up[b] = false
	first = a if called else -1
	second = -1
	if status == Status.PLAYING:
		locked = false
	_emit("miss_hidden", {"a": a, "b": b, "keep": called})
	for m in modifiers:
		if status != Status.PLAYING:
			break
		m.on_miss_hidden(self)


## El host la llama una vez por segundo de juego.
func next_clock_rate() -> float:
	if freeze_ticks > 0:
		return 0.0
	for m in modifiers:
		if m.id == "watchmaker":
			return 2.0 if ticks % 10 < 5 else 0.0
	return time_scale


func tick(seconds := 1.0) -> void:
	if status != Status.PLAYING:
		return
	inputs.append("t")
	ticks += 1
	for m in modifiers:
		m.on_tick(self)
	if timed and freeze_ticks > 0:
		freeze_ticks -= 1
		_emit("tick", {"time": time_left, "frozen": freeze_ticks})
	elif timed:
		time_left = maxf(0.0, time_left - seconds * time_scale)
		_emit("tick", {"time": time_left})
		_check_time_up()
	else:
		_emit("tick", {"time": 0.0})


func add_time(delta: float, source := "") -> void:
	if not timed or status != Status.PLAYING:
		return
	time_left = maxf(0.0, time_left + delta)
	_emit("time_changed", {"delta": delta, "source": source, "time": time_left})
	_check_time_up()


func _check_time_up() -> void:
	if time_left > 0.0 or status != Status.PLAYING:
		return
	for m in modifiers:
		if m.on_time_up(self) and time_left > 0.0:
			return
	_bank_combo()
	status = Status.LOST
	locked = true
	_emit("lost", {})


func award_chips(n: int, source: String) -> void:
	chips_earned += n
	chip_log.append({"source": source, "chips": n})
	_emit("chips", {"chips": n, "source": source})


func pending_score() -> int:
	return _raw_pending() + _fever_points


func _raw_pending() -> int:
	if combo == 1 and _restored_level != 1:
		return 250 * (2 if double_next else 1)
	if combo < 2:
		return 0
	var level := combo if uncapped else mini(combo, 8)
	var mult := 1.0
	for m in modifiers:
		mult *= m.combo_multiplier()
	for id in ranks:
		if id != blocked_id:
			mult *= 1.1
	return maxi(0, roundi(combo_base_score(level) * mult) - rewind_credit) * (2 if double_next else 1)

func _bank_combo() -> void:
	_settle_fever()
	var points := pending_score()
	_fever_points = 0
	if combo < 2:
		if points > 0:
			singles_score += points
			double_next = false
			_emit("single", {"score": points})
		return
	var level := combo if uncapped else mini(combo, 8)
	if _restored_level == combo:
		rewind_credit = 0
		_restored_level = 0
		return
	for m in modifiers:
		var factor: float = m.combo_multiplier()
		if factor > 1 and owned.has(m.id):
			_track(m.id, roundi(points * (1.0 - 1.0 / factor)))
	for id in ranks:
		if id != blocked_id:
			_track(id, roundi(points / 11.0))
			_emit("trigger", {"source": id})
	rewind_credit = 0
	double_next = false
	var entry := {"level": level, "name": combo_name(level), "score": points}
	banked.append(entry)
	_emit("combo_banked", entry)
	for m in modifiers:
		m.on_combo_banked(self, level)


static func combo_name(level: int) -> String:
	if level > 8:
		return "GODLIKE+%d" % (level - 8)
	return COMBOS[level]["name"]


static func combo_base_score(level: int) -> float:
	if level > 8:
		return COMBOS[8]["score"] * pow(1.25, level - 8)
	return COMBOS[level]["score"]


## Puntos extra que no son de combo (edición Holo).
func _track(source: String, n: int) -> void:
	if source != "" and n > 0:
		contributions[source] = contributions.get(source, 0) + n

func add_score(n: int, source := "") -> void:
	if _pair_fever and n > 0:
		n *= 2
	_track(source, n)
	bonus_score += n
	_emit("bonus", {"score": n, "source": source})


func combo_score() -> int:
	var total := bonus_score + singles_score
	for b in banked:
		total += b["score"]
	return total


## Puntuación de Arcade: segundos restantes × 1000 + combos.
func arcade_score() -> int:
	return int(floor(time_left)) * 1000 + combo_score()


func accuracy() -> float:
	return float(pairs) / attempts if attempts > 0 else 0.0


func hidden_indices() -> Array[int]:
	var out: Array[int] = []
	for i in cards.size():
		if not matched[i] and not face_up[i]:
			out.append(i)
	return out


func neighbors(i: int) -> Array[int]:
	var out: Array[int] = []
	if panel > 0:
		var base := i - i % cols
		var at := Vector2i((i - base) % panel, (i - base) / panel)
		for j in range(base, mini(base + cols, cards.size())):
			var o := Vector2i((j - base) % panel, (j - base) / panel)
			if absi(o.x - at.x) + absi(o.y - at.y) == 1:
				out.append(j)
		return out
	var r := i / cols
	var c := i % cols
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nr: int = r + d.y
		var nc: int = c + d.x
		if nr >= 0 and nc >= 0 and nc < cols and nr * cols + nc < cards.size():
			out.append(nr * cols + nc)
	return out


## ¿Están en la misma fila o columna? (en la esfera, de la misma mesita).
func in_line(i: int, j: int) -> bool:
	if panel > 0:
		var a := i % cols
		var b := j % cols
		return i / cols == j / cols and (a / panel == b / panel or a % panel == b % panel)
	return i / cols == j / cols or i % cols == j % cols


## Empareja sola una pareja tapada al azar (carta Rayo). No lo hace si es la
## última de la mesa: esa la tiene que levantar el jugador.
func auto_match(source := "") -> bool:
	if status != Status.PLAYING or first != -1:
		return false
	var hidden := hidden_indices()
	var found: Array = []
	for i in hidden:
		for j in hidden:
			if j > i and is_pair(cards[i], cards[j]):
				found.append([i, j])
	if found.size() < 2:
		return false
	var p: Array = rng.pick(found)
	_emit("auto", {"a": p[0], "b": p[1], "source": source})
	for i in p:
		face_up[i] = true
		seen[i] = true
		_emit("flip", {"index": i})
	_on_match(p[0], p[1])
	return true


## El rival se lleva una pareja tapada: cuenta para limpiar la mesa, pero
## no da puntos, ni tiempo, ni combo al jugador.
func rival_take(a: int, b: int, who := "") -> bool:
	if status != Status.PLAYING or first != -1 or locked:
		return false
	if matched[a] or matched[b] or face_up[a] or face_up[b] or not is_pair(cards[a], cards[b]):
		return false
	matched[a] = true
	matched[b] = true
	seen[a] = true
	seen[b] = true
	board_pairs += 1
	rival_pairs += 1
	_emit("rival_match", {"a": a, "b": b, "who": who})
	if board_pairs >= built_pairs and wave < waves:
		_next_wave()
	elif board_pairs >= built_pairs:
		_bank_combo()
		status = Status.WON
		locked = true
		_emit("won", {})
	return true


## El rival levanta dos cartas que no son pareja: solo se enseñan.
func rival_show(a: int, b: int, who := "") -> void:
	seen[a] = true
	seen[b] = true
	_emit("rival_miss", {"a": a, "b": b, "who": who})


## Aviso sin efecto en las reglas (cartas que cambian el estado de la mesa).
func note(text: String, source := "") -> void:
	_emit("note", {"text": text, "source": source})


## Escudos que quedan (carta Escudo). Solo avisa al host.
func protect_charge(left: int, source := "") -> void:
	_emit("shield", {"left": left, "source": source})


## Congela el reloj unos segundos (carta Frozen).
func freeze(seconds: int, source := "") -> void:
	freeze_ticks += seconds
	_emit("freeze", {"seconds": seconds, "source": source})


## Sube el combo sin pareja nueva (carta Steel).
func boost_combo(n: int, source := "") -> void:
	_advance_combo(n)
	_emit("combo_boost", {"combo": combo, "source": source})


## Intercambia dos cartas tapadas (The Shuffler).
func swap(a: int, b: int) -> void:
	var t := cards[a]
	cards[a] = cards[b]
	cards[b] = t
	var s := seen[a]
	seen[a] = seen[b]
	seen[b] = s
	_emit("swap", {"a": a, "b": b})


## Enseña cartas tapadas un momento (Bomb, Clairvoyant). Solo presentación.
func peek(indices: Array[int], source: String) -> void:
	if indices.is_empty():
		return
	_emit("peek", {"indices": indices, "source": source})


## Reordena el tablero: perm[nuevo] = viejo (The Mirror).
func rearrange(perm: Array[int]) -> void:
	var nc: Array[CardData] = []
	var nf: Array[bool] = []
	var nm: Array[bool] = []
	var ns: Array[bool] = []
	for i in perm.size():
		nc.append(cards[perm[i]])
		nf.append(face_up[perm[i]])
		nm.append(matched[perm[i]])
		ns.append(seen[perm[i]])
	cards = nc
	face_up = nf
	matched = nm
	seen = ns
	if first != -1:
		first = perm.find(first)
	if second != -1:
		second = perm.find(second)
	_emit("rearrange", {"perm": perm})


func _emit(type: String, data: Dictionary) -> void:
	event.emit(type, data)
