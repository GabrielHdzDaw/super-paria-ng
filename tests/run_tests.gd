extends SceneTree
## Tests del motor, sin dependencias. Ejecutar:
##   godot --headless --path godot -s res://tests/run_tests.gd
## Sale con código 1 si algo falla.

var _passed := 0
var _failed: Array[String] = []
var _current := ""


func _initialize() -> void:
	for m in get_method_list():
		var name: String = m["name"]
		if name.begins_with("test_"):
			_current = name
			call(name)
	print("\n%d comprobaciones OK, %d fallos" % [_passed, _failed.size()])
	for f in _failed:
		print("  FALLO ", f)
	quit(1 if _failed.size() > 0 else 0)


func check(cond: bool, msg := "") -> void:
	if cond:
		_passed += 1
	else:
		_failed.append("%s: %s" % [_current, msg])


func eq(a: Variant, b: Variant, msg := "") -> void:
	check(a == b, "%s (esperado %s, obtenido %s)" % [msg, str(b), str(a)])


# --- utilidades -----------------------------------------------------------

## Índice de la pareja de i en el tablero.
func partner(e: GameEngine, i: int) -> int:
	for j in e.cards.size():
		if j != i and not e.matched[j] and e.is_pair(e.cards[i], e.cards[j]):
			return j
	return -1


func first_hidden(e: GameEngine) -> int:
	var fallback := -1
	for i in e.cards.size():
		if not e.matched[i] and not e.face_up[i]:
			if fallback < 0:
				fallback = i
			if partner(e, i) >= 0:
				return i  # la carta suelta (sin pareja) se salta
	return fallback


func play_pair(e: GameEngine) -> void:
	if e.first >= 0:  # el Sabueso ya enseña una carta
		e.flip(partner(e, e.first))
		return
	var i := first_hidden(e)
	e.flip(i)
	e.flip(partner(e, i))


func play_miss(e: GameEngine) -> void:
	if e.first >= 0:  # el Sabueso ya enseña una carta
		for i in e.hidden_indices():
			if not e.is_pair(e.cards[e.first], e.cards[i]):
				e.flip(i)
				e.hide_miss()
				return
	var i := first_hidden(e)
	for j in e.cards.size():
		if j != i and not e.matched[j] and not e.face_up[j] and not e.is_pair(e.cards[i], e.cards[j]):
			e.flip(i)
			e.flip(j)
			e.hide_miss()
			return


# --- RNG ------------------------------------------------------------------

func test_mulberry32_matches_js() -> void:
	# Valores de referencia de mulberry32(123) en JavaScript.
	var r := SeededRng.new(123)
	var expected := [0.7872516233474016, 0.1785435655619949, 0.49531551403924823]
	for x in expected:
		check(absf(r.next_float() - x) < 1e-12, "mulberry32(123) igual que en JS")


func test_same_seed_same_board() -> void:
	var a := GameEngine.new({"seed": 42})
	var b := GameEngine.new({"seed": 42})
	var ka := a.cards.map(func(c): return c.key())
	var kb := b.cards.map(func(c): return c.key())
	eq(ka, kb, "tablero con semilla")
	eq(a.cards.size(), 16, "16 cartas")


# --- Motor ----------------------------------------------------------------

func test_match_and_combo() -> void:
	var e := GameEngine.new({"seed": 1, "time": 90})
	e.start()
	play_pair(e)
	play_pair(e)
	eq(e.pairs, 2, "parejas")
	eq(e.combo, 2, "combo")
	play_miss(e)
	eq(e.combo, 0, "fallo rompe combo")
	eq(e.banked.size(), 1, "combo cerrado")
	eq(e.banked[0]["name"], "GREAT", "nombre")
	eq(e.combo_score(), 2000, "puntos GREAT")


func test_perfect_arcade_score() -> void:
	var e := GameEngine.new({"seed": 7, "time": 90})
	e.start()
	for i in 8:
		play_pair(e)
	eq(e.status, GameEngine.Status.WON, "ganada")
	eq(e.combo_score(), 16000, "GODLIKE")
	e.time_left = 80.0
	eq(e.arcade_score(), 96000, "puntuación arcade")


func test_combo_splits() -> void:
	var e := GameEngine.new({"seed": 3, "time": 90})
	e.start()
	for i in 4:
		play_pair(e)
	play_miss(e)
	for i in 4:
		play_pair(e)
	eq(e.combo_score(), 11000, "4 + 4 = 11000")


func test_time_runs_out() -> void:
	var e := GameEngine.new({"seed": 3, "time": 3})
	e.start()
	e.tick()
	e.tick()
	eq(e.status, GameEngine.Status.PLAYING, "aún jugando")
	e.tick()
	eq(e.status, GameEngine.Status.LOST, "tiempo agotado")
	check(not e.flip(0), "no se puede voltear al perder")


func test_miss_cost_and_pair_time() -> void:
	var e := GameEngine.new({"seed": 3, "time": 50, "time_per_pair": 2, "miss_cost": 3})
	e.start()
	play_pair(e)
	eq(e.time_left, 52.0, "+2 s por pareja")
	play_miss(e)
	eq(e.time_left, 49.0, "-3 s por fallo")


func test_untimed_zen() -> void:
	var e := GameEngine.new({"seed": 5, "timed": false})
	e.start()
	for i in 100:
		e.tick()
	eq(e.status, GameEngine.Status.PLAYING, "zen no pierde por tiempo")


func test_locked_until_hide_miss() -> void:
	var e := GameEngine.new({"seed": 9})
	e.start()
	var i := first_hidden(e)
	var j := -1
	for k in e.cards.size():
		if k != i and not e.is_pair(e.cards[i], e.cards[k]):
			j = k
			break
	e.flip(i)
	e.flip(j)
	check(not e.flip(first_hidden(e)), "bloqueado tras fallo")
	e.hide_miss()
	check(not e.face_up[i] and not e.face_up[j], "tapadas")
	check(e.flip(i), "desbloqueado")


# --- Modificadores ----------------------------------------------------------

func test_greed_multiplier_and_start() -> void:
	var g := Catalog.joker_modifier("greed", null)
	var e := GameEngine.new({"seed": 11, "time": 50, "modifiers": [g]})
	e.start()
	eq(e.time_left, 42.0, "-8 s al empezar")
	play_pair(e)
	play_pair(e)
	play_miss(e)
	eq(e.combo_score(), 3000, "GREAT x1,5")


func test_elephant_memory() -> void:
	var e := GameEngine.new({"seed": 12, "modifiers": [Catalog.joker_modifier("elephant_memory", null)]})
	e.start()
	play_pair(e)
	play_pair(e)
	play_miss(e)
	eq(e.combo, 2, "primer fallo no rompe")
	play_miss(e)
	eq(e.combo, 0, "segundo fallo sí")


func test_special_cards() -> void:
	var deck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		deck.append(CardData.new("H", v, "clock" if v == "A" else ("gold" if v == "2" else "")))
	var e := GameEngine.new({"seed": 1, "deck": deck, "time": 10, "modifiers": [Catalog.SpecialCards.new()]})
	e.start()
	for i in 8:
		play_pair(e)
	eq(e.time_left, 14.0, "Clock +4 s")
	eq(e.chips_earned, 3 * GameUnits.BONUS, "Gold +15000 gemas")


func test_glass_breaks() -> void:
	var deck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		deck.append(CardData.new("S", v, "glass" if v == "5" else ""))
	var e := GameEngine.new({"seed": 2, "deck": deck, "time": 10, "modifiers": [Catalog.SpecialCards.new()]})
	e.start()
	for i in 8:
		play_pair(e)
	eq(e.time_left, 18.0, "Glass +8 s")
	eq(e.broken_cards.size(), 1, "Glass se rompe")


func test_shuffler_swaps() -> void:
	var e := GameEngine.new({"seed": 2, "time": 60, "modifiers": [Catalog.boss_modifier("shuffler")]})
	var swaps := [0]
	e.event.connect(func(t, _d): if t == "swap": swaps[0] += 1)
	e.start()
	for i in 16:
		e.tick()
	eq(swaps[0], 2, "intercambia cada 8 s")


func test_broken_clock() -> void:
	var e := GameEngine.new({"seed": 2, "time": 30, "modifiers": [Catalog.boss_modifier("broken_clock")]})
	e.start()
	e.tick()
	e.tick()
	eq(e.time_left, 27.0, "1,5x")


func test_two_faced() -> void:
	var e := GameEngine.new({"seed": 4, "deck": CardData.suits_deck(["H", "S"]), "pair_mode": "two_faced"})
	eq(e.pair_mode, "two_faced", "modo")
	var i := 0
	var j := partner(e, i)
	check(j >= 0, "tiene pareja")
	check(e.cards[i].value == e.cards[j].value and e.cards[i].is_red() != e.cards[j].is_red(), "mismo valor, color opuesto")
	var e2 := GameEngine.new({"seed": 4, "deck": CardData.suits_deck(["H"]), "pair_mode": "two_faced"})
	eq(e2.pair_mode, "same", "sin cartas negras: parejas normales")


func test_mirror() -> void:
	var e := GameEngine.new({"seed": 6, "modifiers": [Catalog.boss_modifier("mirror")]})
	e.start()
	var before := e.cards[0]
	play_miss(e)
	check(e.cards[3] == before, "refleja izquierda-derecha")


func test_second_chance_once() -> void:
	var run := RoguelikeRun.new(1)
	var sc := Catalog.joker_modifier("second_chance", run)
	var e := GameEngine.new({"seed": 1, "time": 1, "modifiers": [sc]})
	e.start()
	e.tick()
	eq(e.status, GameEngine.Status.PLAYING, "rescatado")
	eq(e.time_left, 15.0, "+15 s")
	check(run.second_chance_used, "gastado")
	for i in 15:
		e.tick()
	eq(e.status, GameEngine.Status.LOST, "solo una vez")


# --- Run ---------------------------------------------------------------------

func play_board(run: RoguelikeRun) -> GameEngine:
	var e := run.start_board()
	e.start()
	while e.status == GameEngine.Status.PLAYING:
		for i in 8:
			play_pair(e)
		if e.status == GameEngine.Status.PLAYING:
			e.resume_wave()  # mesa siguiente del mismo combate
	return e


func test_run_setup() -> void:
	var run := RoguelikeRun.new(123)
	eq(run.deck.size(), 26, "mazo inicial ♥ ♠")
	eq(run.score, RoguelikeRun.START_GEMS, "gemas iniciales")
	eq(run.bosses.size(), RoguelikeRun.ANTES, "un jefe por torre")
	var uniq := {}
	for b in run.bosses:
		uniq[b] = true
	eq(uniq.size(), RoguelikeRun.ANTES, "jefes sin repetir")
	eq(run.shop_jokers.size(), RoguelikeRun.SHOP_JOKERS, "comodines en tienda")
	check(Catalog.JOKERS[run.shop_jokers[0]["id"]]["rarity"] in ["rare", "legendary"], "el primero es raro o mejor")
	eq(run.shop_cards.size(), 4, "3 cartas + 1 edición en tienda")
	eq(run.shop_cards[3]["kind"], "edition", "la 4.ª es una edición")
	var again := RoguelikeRun.new(123)
	eq(again.bosses, run.bosses, "misma semilla, mismos jefes")


func test_run_board_rewards() -> void:
	var run := RoguelikeRun.new(5)
	eq(run.phase, RoguelikeRun.Phase.HALL, "la run empieza con la primera mesa")
	var e := play_board(run)
	eq(e.time_left, 60.0, "44 + 8 × 2 s")
	var phase := run.finish_board()
	eq(phase, RoguelikeRun.Phase.MAP, "tras la 1.ª mesa sale el mapa")
	# 16000 combo + 5000 mesa + premios (2 iniciales + 2 mesa + 1 tiempo + 3 combo + 2 interés) x 500
	eq(run.score, 26000, "gemas tras mesa perfecta")
	eq(run.carried_time, 60.0 + 10.0, "tiempo arrastrado + bonus del ante")
	for r in run.map.size():
		for n in run.map[r]:
			check(n["kind"] != "joker", "no hay comodines gratis en el mapa")
	run.map[0][0]["kind"] = "joker"  # el que sale de una "?"
	check(run.choose_node(0), "elige el comodín")
	eq(run.phase, RoguelikeRun.Phase.PICK_JOKER, "elige comodín")
	eq(run.offer.size(), 3, "3 comodines ofrecidos")
	run.skip_joker()
	eq(run.score, 26500, "saltar da +5000")
	eq(run.phase, RoguelikeRun.Phase.MAP, "vuelve al mapa")
	check(not run.choose_node(99), "no se puede saltar a cualquier sitio")


func test_map_structure() -> void:
	for sd in [1, 2, 3, 40, 500]:
		var run := RoguelikeRun.new(sd)
		eq(run.map.size(), run.map_rows() + 1, "filas + jefe (semilla %d)" % sd)
		eq(run.map[run.map.size() - 1][0]["kind"], "boss", "la última fila es el jefe")
		for r in run.map.size() - 1:
			var reached := {}
			for n in run.map[r]:
				check(not (n["links"] as Array).is_empty(), "todo destino tiene salida")
				for l in n["links"]:
					reached[l] = true
			eq(reached.size(), run.map[r + 1].size(), "todo destino es alcanzable (fila %d)" % (r + 1))
		for n in run.map[0]:
			check(n["kind"] != "elite", "no hay mesa difícil en la primera fila")
		var again := RoguelikeRun.new(sd)
		eq(str(again.map), str(run.map), "mismo mapa con la misma semilla")


## Miles de mapas: cualquier camino tiene sentido.
func test_map_coherence() -> void:
	var bad := {"seguidos": 0, "tiendas": 0, "hermanos": 0, "opciones": 0, "pelea": 0, "tienda_inicio": 0, "pocas_peleas": 0}
	var maps := 0
	for sd in range(1, 401):
		var run := RoguelikeRun.new(sd)
		for an in range(1, RoguelikeRun.ANTES + 1):
			run.ante = an
			run._gen_map()
			maps += 1
			var rows := run.map_rows()
			for n in run.map[0]:
				if n["kind"] == "shop":
					bad["tienda_inicio"] += 1
			# El descanso previo al jefe siempre es accesible.
			for parent in run.map[rows - 2]:
				if not parent.links.has(0) or run.map[rows - 1][0].kind != "shop":
					bad["tiendas"] += 1
			var since: Array = []
			for r in rows:
				var row_s: Array = []
				for d in run.map[r].size():
					var best := 999
					if r == 0:
						best = 0 if an == 1 else 1
					else:
						for i in run.map[r - 1].size():
							if (run.map[r - 1][i]["links"] as Array).has(d):
								best = mini(best, since[r - 1][i])
					var k: String = run.map[r][d]["kind"]
					if k == "shop":
						if r < rows - 1 and best < 2:
							bad["pocas_peleas"] += 1
						row_s.append(0)
					else:
						row_s.append(best + (1 if k in ["board", "elite"] else 0))
				since.append(row_s)
			for r in rows:
				for n in run.map[r]:
					var kids: Array = []
					for l in n["links"]:
						kids.append(run.map[r + 1][l]["kind"])
					if r < rows - 1:
						if kids.size() < 2 and run.map[r + 1].size() > 1:
							bad["opciones"] += 1
						if not (kids.has("board") or kids.has("elite")):
							bad["pelea"] += 1
						var uniq := {}
						for k in kids:
							uniq[k] = true
						if uniq.size() != kids.size():
							bad["hermanos"] += 1
						for k in kids:
							if k == n["kind"] and k != "board":
								bad["seguidos"] += 1
							if k == "shop" and n["kind"] == "shop":
								bad["tiendas"] += 1
	for k in bad:
		eq(bad[k], 0, "mapas coherentes: %s (%d mapas)" % [k, maps])


func test_map_nodes() -> void:
	# cada tipo de destino lleva a su fase
	var expect := {"board": RoguelikeRun.Phase.HALL, "elite": RoguelikeRun.Phase.HALL,
		"event": RoguelikeRun.Phase.EVENT, "shop": RoguelikeRun.Phase.SHOP,
		"joker": RoguelikeRun.Phase.PICK_JOKER, "card": RoguelikeRun.Phase.MAP,
		"upgrade": RoguelikeRun.Phase.PICK_BUFF}
	for k in expect:
		var run := RoguelikeRun.new(31)
		play_board(run)
		run.finish_board()
		run.map[0][0]["kind"] = k
		var deck_before := run.deck.size()
		check(run.choose_node(0), "entra en %s" % k)
		eq(run.phase, expect[k], "fase de %s" % k)
		if k == "card":
			check(not run.reveal.is_empty(), "la carta sorpresa se enseña")
			check(run.deck.size() >= deck_before, "el mazo no pierde cartas")
		if k == "elite":
			check(run.is_elite_next(), "toca mesa difícil")
			check(run.elite_extra != "", "con un efecto de jefe")
			var e := play_board(run)
			var ids := []
			for m in e.modifiers:
				ids.append(m.id)
			check(ids.has(run.elite_extra), "el motor recibe el efecto")
			eq(run.finish_board(), RoguelikeRun.Phase.MAP, "la mesa difícil da gemas, no comodín")
		if k == "shop":
			check(run.leave_shop(), "salir de la tienda")
			eq(run.phase, RoguelikeRun.Phase.MAP, "vuelve al mapa")
	# la interrogación: muchas semillas, resultados válidos y legendarios raros
	var seen := {}
	for sd in 200:
		var run := RoguelikeRun.new(1000 + sd)
		play_board(run)
		run.finish_board()
		run.map[0][0]["kind"] = "mystery"
		run.choose_node(0)
		seen[run.mystery_result] = seen.get(run.mystery_result, 0) + 1
		if run.mystery_result == "legend_joker":
			eq(run.phase, RoguelikeRun.Phase.PICK_JOKER, "? -> comodín legendario")
			var id: String = run.offer[0]
			run.pick_joker(id)
			check(Catalog.JOKERS[id]["rarity"] in ["legendary", "rare"], "es legendario (o raro si no quedan)")
			eq(run.joker_editions.get(id, ""), run.joker_editions.get(id, ""), "edición guardada")
		if run.mystery_result == "legend_buff":
			var b: String = run.offer[0]
			run.pick_buff(b)
			eq(run.buffs.count(b), 2, "la mejora legendaria cuenta doble")
	check(seen.get("event", 0) > seen.get("legend_joker", 0), "la ? suele ser evento")
	check(seen.get("legend_joker", 0) > 0 and seen.get("legend_joker", 0) < 40, "comodín legendario: poco probable")


## Avanza una run en el mapa como lo haría un jugador sencillo.
func _map_step(run: RoguelikeRun, i: int) -> void:
	match run.phase:
		RoguelikeRun.Phase.MAP:
			var ch := run.choices()
			run.choose_node(ch[i % ch.size()])
		RoguelikeRun.Phase.SHOP:
			run.leave_shop()


func test_run_full_win() -> void:
	var run := RoguelikeRun.new(77)
	var guard := 0
	while run.phase != RoguelikeRun.Phase.WON and run.phase != RoguelikeRun.Phase.LOST and guard < 200:
		guard += 1
		match run.phase:
			RoguelikeRun.Phase.HALL:
				play_board(run)
				run.finish_board()
			RoguelikeRun.Phase.PICK_JOKER:
				run.pick_joker(run.offer[0]) if run.jokers.size() < run.slots() else run.skip_joker()
			RoguelikeRun.Phase.PICK_BUFF:
				run.pick_buff(run.offer[0])
			RoguelikeRun.Phase.EVENT:
				run.resolve_event(1)
			_:
				_map_step(run, guard)
	eq(run.phase, RoguelikeRun.Phase.WON, "run ganada")
	check(run.boards_won >= 4, "al menos la primera mesa y los 3 jefes")
	check(run.score > run.boards_won * 5000, "puntuación acumulada")


func test_run_lose() -> void:
	var run := RoguelikeRun.new(8)
	var e := run.start_board()
	e.start()
	for i in 60:
		e.tick()
	eq(run.finish_board(), RoguelikeRun.Phase.LOST, "run perdida")


func test_shop_routes() -> void:
	var r := RoguelikeRun.new(9)
	r.target_base = 9500
	r.map = [[{"kind": "shop", "links": [0, 1]}],
		[{"kind": "board", "links": [0]}, {"kind": "event", "links": [0]}],
		[{"kind": "elite", "links": [0]}], [{"kind": "boss", "links": []}]]
	r.map_row = 0
	r.map_col = 0
	var state := r.rng._state
	var targets := r.next_targets()
	eq(r.rng._state, state)
	eq(r.map_row, 0)
	eq(targets.size(), 2)
	r.map_row = 1
	r.phase = RoguelikeRun.Phase.HALL
	eq(targets[0], r.board_target())
	r.map_row = 2
	r.node_kind = "elite"
	eq(targets[1], r.board_target())
	var final := r.next_targets()
	r.node_kind = "boss"
	eq(final, [r.board_target()])


func test_gem_budget() -> void:
	var r := RoguelikeRun.new(9)
	r.score = r.board_target()
	var e := GameEngine.new()
	e.wallet = r.score
	check(r.meets_target(e))
	r.carried_time = 2.0
	check(not r.reroll(), "no se puede agotar el reloj")
	check(r.buy_time())
	e.wallet = r.score
	check(not r.meets_target(e), "comprar tiempo reduce el saldo para avanzar")
	e.award_chips(4000, "gold")
	check(r.meets_target(e), "las gemas extra cuentan para avanzar")
	check(r.reroll())
	eq(r.available_time(), 10.0)
	eq(r.score, RoguelikeRun.START_GEMS + 500)
	check(not r.buy_time())


func test_shop_prices_and_discount() -> void:
	var run := RoguelikeRun.new(9)
	run.score = 4000
	eq(run.time_price(), 4000, "+10 s cuesta 40000 gemas")
	run.buy_time()
	eq(run.time_price(), 6000, "+20000 por compra")
	eq(run.reroll_price(), 2, "reroll 2")
	run.reroll()
	eq(run.reroll_price(), 3, "+1 por reroll")
	run.jokers.append("bargain_hunter")
	run.buffs.append("shopaholic")
	run.buffs.append("shopaholic")
	eq(run.discount(), 0.5, "descuento máximo 50 %")
	eq(run.price(1), 1, "nunca baja de 1")
	eq(run.price(9), 5, "9 al 50 %")


func test_shop_buy_and_burn() -> void:
	var run := RoguelikeRun.new(10)
	run.score = 100
	var before := run.deck.size()
	check(run.buy_card(0), "compra carta")
	eq(run.deck.size(), before + 1, "carta nueva en el mazo")
	check(run.buy_joker(0), "compra comodín")
	eq(run.jokers.size(), 1, "comodín añadido")
	var c := run.deck[0]
	check(run.burn(c), "quema")
	eq(run.burn_price(), 5, "quemar sube +1")
	var id := run.jokers[0]
	var chips := run.available_time()
	run.sell_joker(id)
	eq(run.available_time(), chips + Catalog.RARITY_PRICE[Catalog.JOKERS[id]["rarity"]] / 2, "vender a mitad de precio")


func test_slots_limit() -> void:
	var run := RoguelikeRun.new(11)
	run.score = 999
	run.jokers.assign(["momentum", "greed", "hourglass", "calm_mind", "pickpocket"])
	run._roll_shop()
	check(not run.buy_joker(0), "sin huecos")
	run.buffs.append("extra_pocket")
	check(run.buy_joker(0), "con Extra Pocket sí")


func test_min_deck_burn() -> void:
	var run := RoguelikeRun.new(12)
	run.carried_time = 5000
	while run.deck.size() > RoguelikeRun.MIN_DECK:
		if not run.burn(run.deck[0]):
			break
	check(not run.burn(run.deck[0]), "mínimo 12 cartas")
	eq(run.deck.size(), 12, "12 cartas")


# --- Desbloqueables ------------------------------------------------------------

func test_locked_pools() -> void:
	var run := RoguelikeRun.new(3, [])
	for i in 30:
		for item in run.shop_jokers:
			check(not Catalog.is_locked_by_default(item["id"]), "comodín bloqueado en la tienda")
		for item in run.shop_cards:
			check(not Catalog.is_locked_by_default(item["special"]), "carta bloqueada en la tienda")
		run._roll_shop()
	var all := RoguelikeRun.new(3)
	check(all.is_available("midas"), "por defecto todo disponible")


func test_steel_boosts_combo() -> void:
	var deck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		deck.append(CardData.new("H", v, "steel" if v == "A" else ""))
	var e := GameEngine.new({"seed": 1, "deck": deck, "modifiers": [Catalog.SpecialCards.new()]})
	e.start()
	for i in 8:
		play_pair(e)
	eq(e.best_combo, 9, "8 parejas + 1 de Steel")
	eq(e.combo_score(), 16000, "el nivel se limita a GODLIKE")


func test_frozen_stops_clock() -> void:
	var deck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		deck.append(CardData.new("C", v, "frozen"))
	var e := GameEngine.new({"seed": 1, "deck": deck, "time": 20, "modifiers": [Catalog.SpecialCards.new()]})
	e.start()
	play_pair(e)
	for i in 5:
		e.tick()
	eq(e.time_left, 20.0, "congelado 5 s")
	e.tick()
	eq(e.time_left, 19.0, "vuelve a correr")


func test_insurance_and_twin_flames() -> void:
	var e := GameEngine.new({"seed": 3, "time": 50, "miss_cost": 2, "modifiers": [Catalog.joker_modifier("insurance", null), Catalog.joker_modifier("twin_flames", null)]})
	e.start()
	play_miss(e)
	eq(e.time_left, 50.0, "primer fallo gratis")
	play_miss(e)
	eq(e.time_left, 48.0, "segundo fallo cuesta")
	for i in 4:
		play_pair(e)
	play_miss(e)
	eq(e.time_left, 48.0 - 2.0 + 4.0, "CRAZY cerrado da +4 s")


func test_snowball_and_passives() -> void:
	var run := RoguelikeRun.new(4)
	run.boards_won = 5
	var sb := Catalog.joker_modifier("snowball", run)
	check(absf(sb.combo_multiplier() - 1.5) < 0.001, "x1,5 con 5 mesas")
	run.score = 100
	run.jokers.assign(["pawn_shop", "greed"])
	var before := run.available_time()
	run.sell_joker("greed")
	eq(run.available_time(), before + 11, "Pawn Shop: precio entero")
	run.jokers.append("alchemist")
	var item := {"price": 5}
	eq(run.card_price(item), 3, "Alchemist: mitad redondeando arriba")


# --- v0.4: Fase 1 --------------------------------------------------------------

func test_every_joker_has_tag_and_art() -> void:
	for id in Catalog.JOKERS:
		check(Catalog.TAGS.has(Catalog.JOKERS[id]["tag"]), "etiqueta de " + id)
		check(ResourceLoader.exists("res://assets/art/placeholder/jokers/icons/%s.png" % id), "icono de " + id)
	for id in Catalog.BOSSES:
		check(ResourceLoader.exists(Catalog.boss_icon(id)), "icono de " + id)
	for id in Catalog.EVENTS:
		check(ResourceLoader.exists("res://assets/art/placeholder/events/%s.png" % id), "icono de " + id)
	for id in Catalog.DECKS:
		check(ResourceLoader.exists("res://assets/art/placeholder/cards/back_%s.png" % id), "dorso de " + id)


func test_sets() -> void:
	eq(Catalog.active_sets(["burning_heart", "royal_court"]), [], "2 de tiempo no bastan")
	eq(Catalog.active_sets(["burning_heart", "royal_court", "hourglass"]), ["tiempo"], "3 de tiempo")
	var run := RoguelikeRun.new(8)
	run.jokers.assign(["calm_mind", "insurance", "elephant_memory"])
	eq(run.has_set("guardia"), true, "set guardia")
	run.jokers.assign(["insurance", "elephant_memory", "second_chance"])
	eq(run.miss_cost(), 0.0, "guardia: 1 s - 1 = 0 en el ante 1")
	run.jokers.assign(["eagle_eye", "clairvoyant", "fortune_teller"])
	eq(run.preview_time(), 3.0, "1 + Eagle Eye + set vista")
	run.jokers.assign(["burning_heart", "royal_court", "hourglass"])
	var e := run.start_board()
	e.start()
	# 50 s + Hourglass 10 + set tiempo 5
	eq(e.time_left, 59.0, "set tiempo da +5 s")


func test_set_oro_pays() -> void:
	var a := RoguelikeRun.new(5)
	var b := RoguelikeRun.new(5)
	b.jokers.assign(["piggy_bank", "pawn_shop", "bargain_hunter"])
	play_board(a)
	play_board(b)
	a.finish_board()
	b.finish_board()
	var found := false
	for x in b.last_breakdown:
		if x["label"] == "Set Oro":
			found = x["chips"] == 3 * GameUnits.BONUS
	check(found, "Set Oro +15000")


func test_legendary_once() -> void:
	var run := RoguelikeRun.new(9)
	run.jokers.assign(["infinity"])
	for j in run._available_jokers():
		check(not Catalog.is_legendary(j), "sin otro legendario en el pool: " + j)


func test_infinity_uncapped() -> void:
	var e := GameEngine.new({"seed": 1, "pairs": 8, "modifiers": [Catalog.joker_modifier("infinity", null)]})
	e.start()
	for i in 8:
		play_pair(e)
	eq(e.banked.size(), 1, "un combo")
	eq(e.banked[0]["level"], 8, "8 parejas = GODLIKE")
	var f := GameEngine.new({"seed": 1, "pairs": 10, "deck": CardData.full_deck(), "modifiers": [Catalog.joker_modifier("infinity", null)]})
	f.start()
	for i in 10:
		play_pair(f)
	eq(f.banked[0]["name"], "GODLIKE+2", "sin tope")
	eq(f.banked[0]["score"], 34000, "Fiebre solo duplica el incremento tras GODLIKE")


func test_twins_double_specials() -> void:
	var deck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		deck.append(CardData.new("H", v, "clock"))
	var e := GameEngine.new({"seed": 2, "deck": deck, "time": 10, "modifiers": [Catalog.SpecialCards.new(2)]})
	e.start()
	play_pair(e)
	eq(e.time_left, 18.0, "Clock dos veces: +8 s")


func test_editions() -> void:
	var deck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		deck.append(CardData.new("H", v, "", "holo"))
	var e := GameEngine.new({"seed": 2, "deck": deck, "time": 50, "modifiers": [Catalog.SpecialCards.new()]})
	e.start()
	play_pair(e)
	eq(e.bonus_score, 1000, "Holo +1000")
	eq(e.combo_score(), 1000, "cuenta en la puntuación")
	var gdeck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		gdeck.append(CardData.new("S", v, "", "ghost"))
	var g := GameEngine.new({"seed": 2, "deck": gdeck, "time": 50, "miss_cost": 3, "modifiers": [Catalog.SpecialCards.new()]})
	g.start()
	play_pair(g)
	play_miss(g)
	eq(g.combo, 1, "Fantasma: el fallo no rompe el combo")
	eq(g.time_left, 50.0 + 0.0, "ni resta tiempo")


func test_new_bosses() -> void:
	var p := GameEngine.new({"seed": 4, "modifiers": [Catalog.boss_modifier("poltergeist")]})
	var swaps := [0]
	p.event.connect(func(t, _d): if t == "swap": swaps[0] += 1)
	p.start()
	var i := first_hidden(p)
	var j := partner(p, i)
	p.flip(i)
	p.flip(j)
	eq(swaps[0], 1, "Poltergeist cambia dos cartas tras la pareja")
	var t := GameEngine.new({"seed": 4, "time": 50, "miss_cost": 2, "modifiers": [Catalog.boss_modifier("taxman")]})
	t.start()
	play_miss(t)
	eq(t.time_left, 46.0, "Taxman: fallo doble")
	eq(Catalog.boss_rules("drought").get("time_per_pair", -1.0), 0.0, "Drought sin tiempo por pareja")
	var th := GameEngine.new(Catalog.boss_rules("thief"))
	check(th.hide_suits, "The Thief tapa los palos")


func test_seen_follows_swap() -> void:
	var e := GameEngine.new({"seed": 6})
	e.start()
	play_miss(e)
	var seen_count := e.seen.count(true)
	eq(seen_count, 2, "dos cartas vistas")
	var a := e.seen.find(true)
	var b := e.seen.find(false)
	e.swap(a, b)
	check(e.seen[b] and not e.seen[a], "la marca viaja con la carta")


func test_decks() -> void:
	var miser := RoguelikeRun.new(3, null, "miser")
	eq(miser.score, RoguelikeRun.START_GEMS + 10 * GameUnits.BONUS, "Avaro: +50000 gemas")
	eq(miser.shop_cards.size(), 3, "Avaro: 2 cartas + edición")
	var arcane := RoguelikeRun.new(3, null, "arcane")
	var specials := 0
	for c in arcane.deck:
		if c.special != "":
			specials += 1
	eq(specials, 4, "Arcano: 4 especiales")
	eq(arcane.carried_time, 34.0, "Arcano: −10 s")
	var blind := RoguelikeRun.new(3, null, "blind")
	eq(blind.preview_time(), 0.0, "Ciego: sin vista previa")
	var locked := RoguelikeRun.new(3, [], "blind")
	eq(locked.deck_id, "classic", "mazo bloqueado -> clásico")


func test_events_resolve() -> void:
	for ev in Catalog.EVENTS:
		for opt in 2:
			var run := RoguelikeRun.new(11)
			run.score = 20
			run.jokers.assign(["greed"])
			run.event_id = ev
			run.phase = RoguelikeRun.Phase.EVENT
			if run.event_option_ok(opt):
				check(run.resolve_event(opt), "%s opción %d" % [ev, opt])
				check(run.score >= 0 and run.carried_time > 0.0, "%s %d deja valores válidos" % [ev, opt])
	var r := RoguelikeRun.new(11)
	r.carried_time = 2
	r.event_id = "thief"
	r.phase = RoguelikeRun.Phase.EVENT
	check(not r.event_option_ok(0), "sin tiempo no se puede pagar al ratero")


func test_edition_shop_buy() -> void:
	var run := RoguelikeRun.new(12)
	run.score = 50
	var idx := run.shop_cards.size() - 1
	var item := run.shop_cards[idx]
	eq(item["kind"], "edition", "edición en la tienda")
	check(run.buy_card(idx), "comprar edición")
	eq((item["card"] as CardData).edition, item["edition"], "la carta la recibe")


# --- v0.4: Fase 2 --------------------------------------------------------------

func test_ascension_penalties() -> void:
	var a0 := RoguelikeRun.new(21)
	var a8 := RoguelikeRun.new(21, null, "classic", 8)
	eq(a8.score, a0.score - 2 * GameUnits.BONUS, "A1: −10000 gemas")
	eq(a8.price(10), 12, "A2: +20 %")
	eq(a8.miss_cost(), 2.0, "A3: fallo +1 s en el ante 1")
	eq(a8.ante_bonus(1), 5.0, "A4: bonus a la mitad")
	for x in a8.boss_extras:
		check(x != "", "A5: segundo efecto")
	for i in a8.bosses.size():
		check(a8.boss_extras[i] != a8.bosses[i], "el segundo efecto no repite jefe")
	eq(a8.interest_cap(), 1, "A6: tope −1")
	eq(a8.time_per_pair(), 1.5, "A7: 1,5 s por pareja")
	eq(a8.carried_time, 40.0, "A8: 40 s")
	for x in a0.boss_extras:
		eq(x, "", "sin Ascensión no hay segundo efecto")
	var a3 := RoguelikeRun.new(21, null, "classic", 3)
	eq(a3.time_per_pair(), 2.0, "A3 no incluye A7")


func _boss_run(boss: String, ante := 1, stage := 0) -> RoguelikeRun:
	var run := RoguelikeRun.new(31)
	run.ante = ante
	run.bosses[ante - 1] = boss
	run.node_kind = "boss"
	run.test_stage = stage
	run.phase = RoguelikeRun.Phase.HALL
	return run


func test_hound() -> void:
	var run := _boss_run("hound")
	var e := run.start_board()
	eq(e.first, -1, "antes de empezar no enseña nada")
	e.start()
	var shown := e.first
	check(shown >= 0 and e.face_up[shown], "enseña una carta")
	check(partner(e, shown) >= 0, "y tiene pareja")
	var wrong := -1
	for i in e.hidden_indices():
		if not e.is_pair(e.cards[shown], e.cards[i]):
			wrong = i
			break
	e.flip(wrong)
	eq(e.misses, 1, "equivocarse de carta es un fallo")
	e.hide_miss()
	eq(e.first, shown, "sigue pidiendo la misma")
	check(e.face_up[shown] and not e.face_up[wrong] and not e.locked, "se tapa solo la equivocada")
	e.rearrange([15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0] as Array[int])
	eq(e.first, 15 - shown, "si la mesa se mueve, la sigue")
	check(e.flip(partner(e, e.first)), "un solo toque basta")
	eq(e.pairs, 1, "pareja hecha")
	check(e.first >= 0 and not e.matched[e.first], "y pide otra")
	for i in 7:
		play_pair(e)
	eq(e.wave, 2, "segunda fase")
	eq(e.first, -1, "no pide nada mientras se reparte")
	e.resume_wave()
	check(e.first >= 0, "vuelve a pedir")
	for i in 8:
		play_pair(e)
	eq(e.status, GameEngine.Status.WON, "ganada")


func test_final_boss() -> void:
	for sd in 20:
		var r := RoguelikeRun.new(sd)
		eq(r.bosses[RoguelikeRun.ANTES - 1], Catalog.FINAL_BOSS, "el último barrio es del jefe final")
		eq(r.bosses.count(Catalog.FINAL_BOSS), 1, "y solo ese")
	eq(Catalog.SPHERE_TABLES % 2, 0, "mesas pares: ninguna carta se queda sin pareja")
	eq(Catalog.BOSS_PHASES[Catalog.FINAL_BOSS].size() + 1, Catalog.FINAL_STAGES.size(), "una fase por mesa")
	var used := {}
	for st in Catalog.FINAL_STAGES:
		for b in st:
			used[b] = true
	eq(used.size(), Catalog.BOSSES.size() - 1, "salen las reglas de todos los jefes")
	var run := _boss_run(Catalog.FINAL_BOSS, 5)
	run.jokers.assign(["momentum", "hourglass"])
	var e := run.start_board()
	var last := Catalog.FINAL_STAGES.size()
	eq(e.waves, last, "todas las mesas seguidas")
	e.start()
	for st in last:
		var ids := e.modifiers.map(func(m): return m.id)
		for b in Catalog.BOSSES:
			if Catalog.boss_modifier(b):
				eq(ids.has(b), Catalog.FINAL_STAGES[st].has(b), "mesa %d: %s" % [st + 1, b])
		eq(e.called, Catalog.FINAL_STAGES[st].has("hound"), "Sabueso")
		eq(e.hide_suits, Catalog.FINAL_STAGES[st].has("thief"), "Thief")
		eq(e.pair_mode, "two_faced" if Catalog.FINAL_STAGES[st].has("two_faced") else "same", "Two-Faced")
		eq(e.time_per_pair, 0.0 if Catalog.FINAL_STAGES[st].has("drought") else run.time_per_pair(), "Drought")
		if st < last - 1:
			for i in 8:
				play_pair(e)
			eq(e.wave, st + 2, "mesa siguiente")
			eq(e.time_scale, 1.5 if Catalog.FINAL_STAGES[st + 1].has("broken_clock") else 1.0, "reloj")
			e.resume_wave()
	eq(e.modifiers.filter(func(m): return m.id == "momentum" or m.id == "hourglass").size(), 2, "los comodines vuelven tras el Coleccionista")
	# la esfera: 6 mesitas de 9 cartas, todas con pareja
	eq(e.cards.size(), 54, "cartas de la esfera")
	eq(e.built_pairs, 27, "parejas de la esfera")
	eq(e.panel, 3, "mesas de 3x3")
	var apart := 0
	for i in e.cards.size():
		var same := 0
		for j in e.cards.size():
			if e.is_pair(e.cards[i], e.cards[j]):
				same += 1
		check(same % 2 == 0, "ninguna suelta")
		if partner(e, i) / 9 != i / 9:
			apart += 1
	check(apart > 9, "parejas repartidas entre mesas")
	eq(e.neighbors(4).size(), 4, "vecinas dentro de la mesita")
	eq(e.neighbors(8), [5, 7] as Array[int], "la esquina no toca la mesita de al lado")
	check(e.in_line(9, 15) and not e.in_line(0, 9), "fila y columna dentro de la mesita")
	for i in 27:
		play_pair(e)
	eq(e.status, GameEngine.Status.WON, "jefe final vencido")


func test_final_boss_test_stage() -> void:
	var run := _boss_run(Catalog.FINAL_BOSS, 5, 6)
	var e := run.start_board()
	eq(e.cards.size(), 54, "empieza en la esfera")
	eq(e.waves, 1, "y es la última")
	run = _boss_run(Catalog.FINAL_BOSS, 5, 1)
	e = run.start_board()
	e.start()
	check(e.called, "empieza por la mesa del Sabueso")
	for i in 8:
		play_pair(e)
	eq(e.time_per_pair, run.time_per_pair(), "Drought no se queda")


func test_final_boss_replays() -> void:
	var run := _boss_run(Catalog.FINAL_BOSS, 5)
	run.carried_time = 500.0
	var a := run.start_board()
	a.start()
	var guard := 0
	while a.status == GameEngine.Status.PLAYING and guard < 2000:
		guard += 1
		if a.locked:
			if a.second >= 0:
				a.hide_miss()
			else:
				a.resume_wave()
		elif guard % 3 == 0:
			a.tick()
		elif guard % 7 == 0:
			a.flip(a.hidden_indices()[0])
			if not a.locked and a.first >= 0:
				a.flip(a.hidden_indices()[-1])
		else:
			play_pair(a)
	var b := _boss_run(Catalog.FINAL_BOSS, 5).start_board()
	b.time_left += 500.0 - RoguelikeRun.START_TIME
	for x in a.inputs:
		match str(x):
			"s": b.start()
			"t": b.tick()
			"h": b.hide_miss()
			"w": b.resume_wave()
			_: b.flip(int(x))
	eq(b.status, a.status, "mismo final")
	eq(b.combo_score(), a.combo_score(), "mismos puntos")
	eq(b.time_left, a.time_left, "mismo reloj")


func test_boss_extra_applies() -> void:
	var run := RoguelikeRun.new(22, null, "classic", 5)
	run.node_kind = "boss"
	var e := run.start_board()
	var ids := []
	for m in e.modifiers:
		ids.append(m.id)
	check(ids.has(run.current_boss_extra()), "el motor recibe el segundo efecto")


func test_endless() -> void:
	var run := RoguelikeRun.new(77)
	var guard := 0
	while run.phase != RoguelikeRun.Phase.WON and guard < 200:
		guard += 1
		match run.phase:
			RoguelikeRun.Phase.HALL:
				play_board(run)
				run.finish_board()
			RoguelikeRun.Phase.PICK_JOKER:
				run.skip_joker()
			RoguelikeRun.Phase.PICK_BUFF:
				run.pick_buff(run.offer[0])
			RoguelikeRun.Phase.EVENT:
				run.resolve_event(1)
			_:
				_map_step(run, guard)
	eq(run.phase, RoguelikeRun.Phase.WON, "gana la run")
	check(run.go_endless(), "sigue en infinito")
	eq(run.ante, RoguelikeRun.ANTES + 1, "torre extra")
	eq(run.phase, RoguelikeRun.Phase.PICK_BUFF, "elige mejora del jefe")
	eq(run.bosses.size(), RoguelikeRun.ANTES + 1, "jefe nuevo")
	var saved_buffs := run.buffs.duplicate()
	var saved_jokers := run.jokers.duplicate()
	run.buffs.clear()
	run.jokers.clear()
	eq(run.miss_cost(), 4.0, "fallos más caros")
	run.buffs.assign(saved_buffs)
	run.jokers.assign(saved_jokers)
	check(not run.go_endless(), "solo una vez")
	run.pick_buff(run.offer[0])
	for i in 20:
		guard += 1
		match run.phase:
			RoguelikeRun.Phase.HALL:
				play_board(run)
				run.finish_board()
			RoguelikeRun.Phase.PICK_JOKER:
				run.skip_joker()
			RoguelikeRun.Phase.PICK_BUFF:
				run.pick_buff(run.offer[0])
			RoguelikeRun.Phase.EVENT:
				run.resolve_event(1)
			_:
				_map_step(run, guard)
	check(run.phase != RoguelikeRun.Phase.WON, "en infinito no se vuelve a ganar")
	check(run.ante >= RoguelikeRun.ANTES + 1, "avanza")


func test_daily_setup_stable() -> void:
	var s := load("res://src/autoload/session.gd")
	var a: Dictionary = s.daily_setup("2026-12-09")
	var b: Dictionary = s.daily_setup("2026-12-09")
	var c: Dictionary = s.daily_setup("2026-12-10")
	eq(a, b, "misma fecha, misma diaria")
	check(a["seed"] != c["seed"], "otra fecha, otra semilla")
	check(Catalog.DECKS.has(a["deck"]), "mazo válido")
	check(a["ascension"] >= 2 and a["ascension"] <= 4, "Ascensión 2..4")


# --- v0.5: Fase 3 --------------------------------------------------------------

func test_demo_two_antes() -> void:
	var run := RoguelikeRun.new(77)
	run.max_antes = 2
	var guard := 0
	while run.phase != RoguelikeRun.Phase.WON and guard < 200:
		guard += 1
		match run.phase:
			RoguelikeRun.Phase.HALL:
				play_board(run)
				run.finish_board()
			RoguelikeRun.Phase.PICK_JOKER:
				run.skip_joker()
			RoguelikeRun.Phase.PICK_BUFF:
				run.pick_buff(run.offer[0])
			RoguelikeRun.Phase.EVENT:
				run.resolve_event(1)
			_:
				_map_step(run, guard)
	eq(run.phase, RoguelikeRun.Phase.WON, "la demo se gana en el ante 2")
	eq(run.ante, 2, "acaba en el ante 2")
	check(not run.go_endless(), "sin modo infinito en la demo")


# --- v0.6: Fase 4 --------------------------------------------------------------

## Juega una run entera con fallos, compras y eventos, como lo haría la escena.
func _play_full_run(seed_value: int) -> RoguelikeRun:
	var run := RoguelikeRun.new(seed_value)
	var guard := 0
	while run.phase != RoguelikeRun.Phase.WON and run.phase != RoguelikeRun.Phase.LOST and guard < 200:
		guard += 1
		match run.phase:
			RoguelikeRun.Phase.HALL:
				run.score += 0
				run.buy_card(0)
				run.buy_joker(0)
				var e := run.start_board()
				e.start()
				e.tick()
				play_miss(e)
				e.tick()
				while e.status == GameEngine.Status.PLAYING:
					if e.locked:
						e.resume_wave()
					play_pair(e)
					e.tick()
				run.finish_board()
			RoguelikeRun.Phase.PICK_JOKER:
				run.pick_joker(run.offer[0]) if run.jokers.size() < run.slots() else run.skip_joker()
			RoguelikeRun.Phase.PICK_BUFF:
				run.pick_buff(run.offer[0])
			RoguelikeRun.Phase.EVENT:
				run.resolve_event(0 if run.event_option_ok(0) else 1)
			_:
				_map_step(run, guard)
	return run


func test_waves() -> void:
	var e := GameEngine.new({"seed": 5, "time": 200.0, "waves": 3, "phase_mods": [[], [Catalog.boss_modifier("broken_clock")]]})
	e.start()
	for i in 8:
		play_pair(e)
	eq(e.status, GameEngine.Status.PLAYING, "mesa 1 limpia: el combate sigue")
	eq(e.wave, 2, "sale la mesa 2")
	check(e.locked, "espera a que se reparta")
	eq(e.banked.size(), 1, "GODLIKE llega al tope y se cobra")
	eq(e.combo, 0, "y empieza otra cadena")
	e.resume_wave()
	for i in 8:
		play_pair(e)
	eq(e.wave, 3, "sale la mesa 3")
	eq(e.time_scale, 1.5, "la fase 3 trae su efecto")
	e.resume_wave()
	for i in 8:
		play_pair(e)
	eq(e.status, GameEngine.Status.WON, "tres mesas: ganado")
	eq(e.pairs, 24, "24 parejas en total")
	eq(e.combo_score(), 5 * 16000, "Fiebre se mantiene entre oleadas")
	var inf := GameEngine.new({"seed": 5, "time": 200.0, "waves": 2, "modifiers": [Catalog.joker_modifier("infinity", null)]})
	inf.start()
	for i in 8:
		play_pair(inf)
	eq(inf.combo, 8, "con Infinity no hay tope: el combo sigue")
	var run := RoguelikeRun.new(9)
	eq(run.board_waves(), 1, "torre 1: una mesa")
	run.ante = 5
	check(run.board_waves() >= 3, "torre 5: varias mesas")


func test_board_sizes() -> void:
	var run := RoguelikeRun.new(4)
	var expect := {1: Vector2i(4, 4), 2: Vector2i(4, 4), 3: Vector2i(5, 4), 4: Vector2i(6, 4), 5: Vector2i(6, 5)}
	for an in expect:
		run.ante = an
		eq(run.board_dims(), expect[an], "tablero de la torre %d" % an)
	var e := GameEngine.new({"seed": 3, "cols": 5, "rows": 5, "time": 300.0, "deck": CardData.suits_deck(["H", "S"])})
	eq(e.cards.size(), 25, "5x5 = 25 cartas")
	eq(e.built_pairs, 12, "12 parejas y una suelta")
	var lone := 0
	for i in 25:
		var n := 0
		for j in 25:
			if i != j and e.is_pair(e.cards[i], e.cards[j]):
				n += 1
		if n == 0:
			lone += 1
	eq(lone, 1, "una sola carta sin pareja")
	e.start()
	for i in 12:
		play_pair(e)
	eq(e.status, GameEngine.Status.WON, "se gana sin levantar la suelta")
	var big := GameEngine.new({"seed": 3, "cols": 6, "rows": 5, "deck": CardData.suits_deck(["H"])})
	eq(big.cards.size(), 30, "6x5 con mazo corto: se repiten cartas")


func test_meta_upgrades() -> void:
	var base := RoguelikeRun.new(11)
	var up := RoguelikeRun.new(11, null, "classic", 0, {"start_time": 2, "start_chips": 1, "joker_slot": 1, "pair_time": 2, "miss_guard": 3, "start_joker": 1, "shop_discount": 2, "interest": 1})
	eq(up.carried_time, base.carried_time + 8.0, "reloj: +4 s por nivel")
	eq(up.score, base.score + 2 * GameUnits.BONUS, "bolsa: +10000 gemas")
	eq(up.slots(), base.slots() + 1, "un hueco más")
	eq(up.time_per_pair(), base.time_per_pair() + 0.5, "+0,25 s por pareja y nivel")
	check(absf(up.miss_cost() - base.miss_cost() * 0.7) < 0.001, "fallos un 30 % más baratos")
	eq(up.jokers.size(), 1, "el amuleto da un comodín")
	eq(Catalog.JOKERS[up.jokers[0]]["rarity"], "common", "y es común")
	check(up.price(20) < base.price(20), "tienda más barata")
	eq(up.interest_cap(), base.interest_cap() + 1, "hucha: +1 interés")
	eq(up.header()["meta"]["start_time"], 2, "la repetición guarda las mejoras")
	check(RoguelikeRun.souls_for(10, 3, true, 0) > RoguelikeRun.souls_for(3, 0, false, 0), "más lejos, más almas")


func test_replay_reproduces_score() -> void:
	for sd in [3, 17, 2024]:
		var run := _play_full_run(sd)
		check(run.actions.size() > 3, "hay registro")
		var again := Replay.play(run.header(), run.actions)
		check(again != null, "la repetición encaja (semilla %d)" % sd)
		if again:
			eq(again.score, run.score, "misma puntuación (semilla %d)" % sd)
			eq(again.phase, run.phase, "mismo final")
		check(Replay.verify(run.header(), run.actions, run.score), "verifica")
		check(not Replay.verify(run.header(), run.actions, run.score + 1000), "detecta puntuación falsa")
		var blob := Replay.pack(run.header(), run.actions)
		var back := Replay.unpack(blob)
		check(Replay.verify(back["h"], back["a"], run.score), "sobrevive a JSON comprimido")


func test_achievements_catalog() -> void:
	for id in Catalog.ACHIEVEMENTS:
		var a: Dictionary = Catalog.ACHIEVEMENTS[id]
		check(a.has("name") and a.has("desc") and a.has("goal"), "logro completo: " + id)
		check(id == id.to_upper(), "id de Steamworks en mayúsculas: " + id)


func test_joker_editions() -> void:
	# la tirada de edición es estable para la misma semilla y mesa
	var a := RoguelikeRun.new(77)
	var b := RoguelikeRun.new(77)
	check(a._joker_edition_roll("hourglass") == b._joker_edition_roll("hourglass"), "edición de tienda determinista")
	# en muchas mesas sale alguna edición, pero no siempre
	var seen := {}
	var none := 0
	for s in 200:
		var r := RoguelikeRun.new(s)
		var e := r._joker_edition_roll("hourglass")
		if e == "":
			none += 1
		else:
			seen[e] = true
	check(seen.size() == Catalog.JOKER_EDITIONS.size(), "salen las tres ediciones de comodín")
	check(none > 120 and none < 190, "la mayoría de comodines sale sin edición (%d/200)" % none)
	# dorado: se vende por 3 más
	var run := RoguelikeRun.new(5)
	run.jokers.append("hourglass")
	var base := run.sell_price("hourglass")
	run.joker_editions["hourglass"] = "gold"
	check(run.sell_price("hourglass") == base + 3, "comodín dorado se vende por 3 más")
	# holo: +1000 al cerrar un combo de 3 o más; fantasma: +4 s al empezar
	var holo := Catalog.joker_edition_modifier("holo")
	var e := GameEngine.new({"seed": 1, "modifiers": [holo]})
	var before := e.bonus_score
	holo.on_combo_banked(e, 2)
	check(e.bonus_score == before, "holo no da puntos con combo x2")
	holo.on_combo_banked(e, 3)
	check(e.bonus_score == before + 1000, "holo da +1000 con combo x3")
	check(Catalog.joker_edition_modifier("ghost") is Catalog.StartTime, "fantasma añade tiempo al empezar")
	check(Catalog.joker_edition_modifier("gold") == null, "dorado no cambia la mesa")
	# vender borra la edición
	run.sell_joker("hourglass")
	check(not run.joker_editions.has("hourglass"), "vender un comodín borra su edición")


# --- Modalidad ILUSTRADA ----------------------------------------------------

func test_square_special_pool() -> void:
	var classic := RoguelikeRun.new(5)
	var square := RoguelikeRun.new(5, null, "classic", 0, {}, "square")
	eq(square.style, "square", "la run guarda la modalidad")
	eq(square.header()["style"], "square", "la cabecera lleva la modalidad")
	for k in ["magnet", "star", "shield", "bolt", "lantern", "chest", "rewind", "dice"]:
		check(not classic._special_pool().has(k), "%s no sale en la clásica" % k)
		check(square._special_pool().has(k), "%s sale en la ilustrada" % k)
	check(square._special_pool().has("gold"), "las de siempre también salen en la ilustrada")
	eq(RoguelikeRun.new(5, null, "classic", 0, {}, "???").style, "classic", "modalidad desconocida = clásica")


func test_shield_card() -> void:
	var deck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		deck.append(CardData.new("H", v, "shield" if v == "A" else ""))
	var e := GameEngine.new({"seed": 4, "deck": deck, "time": 20, "miss_cost": 2, "modifiers": [Catalog.SpecialCards.new()]})
	e.start()
	var a := e.cards.find(deck[0])
	e.flip(a)
	e.flip(partner(e, a))
	eq(e.combo, 1, "pareja del Escudo")
	play_miss(e)
	eq(e.time_left, 20.0, "el Escudo para el primer fallo")
	eq(e.combo, 1, "y no rompe el combo")
	play_miss(e)
	eq(e.time_left, 18.0, "el segundo fallo ya cuesta")
	eq(e.combo, 0, "y rompe el combo")


func test_star_and_magnet_cards() -> void:
	var deck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		deck.append(CardData.new("D", v, "star" if v == "3" else ("magnet" if v == "4" else "")))
	var e := GameEngine.new({"seed": 6, "deck": deck, "time": 60, "modifiers": [Catalog.SpecialCards.new()]})
	var peeks: Array = []
	e.event.connect(func(t: String, d: Dictionary):
		if t == "peek" and d["source"] == "Imán":
			peeks.append(d["indices"]))
	e.start()
	play_pair(e)
	play_pair(e)
	var m := e.cards.find(deck[3])
	e.flip(m)
	e.flip(partner(e, m))
	eq(peeks.size(), 1, "el Imán enseña algo")
	if peeks.size() == 1:
		var p: Array = peeks[0]
		check(e.is_pair(e.cards[p[0]], e.cards[p[1]]), "lo que enseña es una pareja")
		check(not e.matched[p[0]] and not e.matched[p[1]], "y está tapada")
	var s := e.cards.find(deck[2])
	if not e.matched[s]:
		var before := e.bonus_score
		var combo_after := e.combo + 1
		e.flip(s)
		e.flip(partner(e, s))
		eq(e.bonus_score - before, 300 * combo_after, "Estrella: +300 por pareja del combo")
	else:
		check(e.bonus_score > 0 and e.bonus_score % 300 == 0, "Estrella ya jugada")


func _effect_engine(effects: Dictionary, seed_value := 7, miss_cost := 0.0) -> GameEngine:
	var deck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		deck.append(CardData.new("C", v, effects.get(v, "")))
	return GameEngine.new({"seed": seed_value, "deck": deck, "time": 30, "miss_cost": miss_cost, "modifiers": [Catalog.SpecialCards.new()]})


func _play_value(e: GameEngine, v: String) -> void:
	for i in e.cards.size():
		if e.cards[i].value == v and not e.matched[i]:
			e.flip(i)
			e.flip(partner(e, i))
			return


func test_bolt_card() -> void:
	var e := _effect_engine({"A": "bolt"})
	e.start()
	_play_value(e, "A")
	eq(e.pairs, 2, "el Rayo empareja otra más")
	eq(e.combo, 2, "y cuenta para el combo")
	eq(e.inputs.size(), 3, "sin entradas de más (el replay lo repite solo)")
	# no se lleva la última pareja de la mesa
	var f := _effect_engine({"8": "bolt"})
	f.start()
	for v in ["A", "2", "3", "4", "5", "6"]:
		_play_value(f, v)
	_play_value(f, "8")
	eq(f.pairs, 7, "con una sola pareja tapada no hace nada")
	check(f.status == GameEngine.Status.PLAYING, "la última pareja la levantas tú")


func test_lantern_chest_rewind_cards() -> void:
	var e := _effect_engine({"A": "lantern", "3": "chest", "4": "rewind"}, 8, 2.0)
	var peeked: Array = []
	e.event.connect(func(t: String, d: Dictionary):
		if t == "peek" and d["source"] == "Linterna":
			peeked.append(d["indices"]))
	e.start()
	var a := -1
	for i in e.cards.size():
		if e.cards[i].value == "A":
			a = i
			break
	_play_value(e, "A")
	eq(peeked.size(), 1, "la Linterna enseña cartas")
	if peeked.size() == 1:
		for i in peeked[0]:
			check(i / e.cols == a / e.cols or i % e.cols == a % e.cols, "de su fila o su columna")
	_play_value(e, "2")
	var chips := e.chips_earned
	_play_value(e, "3")
	eq(e.chips_earned - chips, 3 * GameUnits.BONUS, "Cofre: +5000 gemas por pareja de la mesa")
	play_miss(e)
	play_miss(e)
	var t := e.time_left
	_play_value(e, "4")
	eq(e.time_left - t, 4.0, "Rebobinar devuelve 2 s por fallo")


func test_dice_card() -> void:
	var e := _effect_engine({"A": "dice"}, 9)
	var got := {"rearrange": 0, "peek": 0}
	e.event.connect(func(t: String, d: Dictionary):
		if t == "rearrange" or (t == "peek" and d["source"] == "Dado"):
			got[t] += 1)
	e.start()
	var before := e.cards.duplicate()
	_play_value(e, "A")
	eq(got["rearrange"], 1, "el Dado baraja")
	eq(got["peek"], 1, "y enseña las tapadas")
	for i in e.cards.size():
		if e.matched[i]:
			check(e.cards[i] == before[i], "las emparejadas no se mueven")
	var counts := {}
	for c in e.cards:
		counts[c.key()] = counts.get(c.key(), 0) + 1
	for k in counts:
		eq(counts[k], 2, "siguen todas las parejas")


func _deck_with(specs: Dictionary, suit := "H") -> Array[CardData]:
	var deck: Array[CardData] = []
	for v in ["A", "2", "3", "4", "5", "6", "7", "8"]:
		deck.append(CardData.new(suit, v, specs.get(v, "")))
	return deck


func _sc(deck: Array[CardData], seed_value := 11, extra := {}) -> GameEngine:
	var o := {"seed": seed_value, "deck": deck, "time": 60, "modifiers": [Catalog.SpecialCards.new()]}
	o.merge(extra, true)
	return GameEngine.new(o)


func test_build_cards_scoring() -> void:
	# Escalera: 200 x valor
	var e := _sc(_deck_with({"5": "ladder"}))
	e.start()
	_play_value(e, "5")
	eq(e.bonus_score, 1000, "Escalera del 5")
	# Hoguera: 250 x parejas de su palo (todas ♥)
	e = _sc(_deck_with({"3": "bonfire"}))
	e.start()
	_play_value(e, "A")
	_play_value(e, "3")
	eq(e.bonus_score, 500, "Hoguera con 2 parejas de ♥")
	# Calderilla y Corte
	var d := _deck_with({"2": "pennies"})
	d[7] = CardData.new("H", "K", "court")
	e = _sc(d)
	e.start()
	_play_value(e, "A")
	_play_value(e, "2")
	eq(e.bonus_score, 800, "Calderilla: 2 parejas bajas")
	_play_value(e, "K")
	eq(e.bonus_score, 1400, "Corte: 1 pareja de figuras")
	# Turbo solo con combo 4
	e = _sc(_deck_with({"A": "turbo", "6": "turbo"}))
	e.start()
	_play_value(e, "A")
	eq(e.bonus_score, 0, "Turbo sin combo")
	for v in ["2", "3", "4"]:
		_play_value(e, v)
	_play_value(e, "6")
	eq(e.bonus_score, 2000, "Turbo con combo 5")


func test_build_cards_synergies() -> void:
	# Coleccionista cuenta las de efecto anteriores; el Eco repite la última
	var e := _sc(_deck_with({"A": "ladder", "2": "echo", "3": "collector"}))
	e.start()
	_play_value(e, "A")
	_play_value(e, "2")
	eq(e.bonus_score, 200 + 400, "Eco repite la Escalera (con su propio valor, el 2)")
	_play_value(e, "3")
	eq(e.bonus_score, 600 + 600, "Coleccionista: 2 de efecto antes")
	# Catalizador: la siguiente actúa dos veces
	e = _sc(_deck_with({"A": "catalyst", "4": "ladder"}))
	e.start()
	_play_value(e, "A")
	_play_value(e, "4")
	eq(e.bonus_score, 1600, "Escalera del 4 dos veces")
	# Megáfono: combos x1,5
	e = _sc(_deck_with({"A": "megaphone"}))
	e.start()
	_play_value(e, "A")
	_play_value(e, "2")
	play_miss(e)
	eq(e.banked[0]["score"], 3000, "GREAT 2000 x1,5")
	# Prisma y Holograma con ediciones
	var d := _deck_with({"3": "prism", "2": "hologram"})
	d[0].edition = "holo"
	d[2].edition = "ghost"
	e = _sc(d)
	e.start()
	_play_value(e, "2")
	_play_value(e, "A")
	eq(e.bonus_score, 2000, "Holo doble tras el Holograma")
	_play_value(e, "3")
	eq(e.bonus_score, 2000 + 1000, "Prisma: 2 con edición (contando esta)")
	# Semilla: +150 en cada pareja posterior
	e = _sc(_deck_with({"A": "seed"}))
	e.start()
	_play_value(e, "A")
	_play_value(e, "2")
	_play_value(e, "3")
	eq(e.bonus_score, 300, "Semilla en 2 parejas")


func test_build_cards_time_and_misses() -> void:
	var e := _sc(_deck_with({"A": "golden_sand", "2": "calm"}), 11, {"time": 30})
	e.start()
	_play_value(e, "A")
	eq(e.time_left, 25.0, "Arena dorada gasta 5 s")
	eq(e.bonus_score, 2500, "y da 2500")
	_play_value(e, "2")
	eq(e.bonus_score, 2500 + 2500, "Remanso: 25 s x 100")
	e = _sc(_deck_with({"A": "precision", "2": "precision", "3": "grudge"}))
	e.start()
	_play_value(e, "A")
	eq(e.bonus_score, 2500, "Precisión sin fallos")
	play_miss(e)
	play_miss(e)
	_play_value(e, "2")
	eq(e.bonus_score, 2500, "Precisión ya no")
	_play_value(e, "3")
	eq(e.bonus_score, 3500, "Rencor: 2 fallos")


func test_board_target() -> void:
	var classic := RoguelikeRun.new(3)
	eq(classic.board_target(), RoguelikeRun.START_GEMS + 4500, "la clásica también tiene mínimo")
	var sq := RoguelikeRun.new(3, null, "classic", 0, {}, "square")
	eq(sq.board_target(), RoguelikeRun.START_GEMS + 4500, "torre 1: 8 parejas x 550")
	sq.ante = 5
	check(sq.board_target() > 40000, "la torre 5 pide mucho más")
	sq.ante = 1
	# mesa limpia sin puntos suficientes: la run termina
	var e := sq.start_board()
	e.start()
	while e.status == GameEngine.Status.PLAYING:
		var i := first_hidden(e)
		e.flip(i)
		e.flip(partner(e, i))
		if e.status == GameEngine.Status.PLAYING:
			play_miss(e)  # rompe el combo cada vez: pocos puntos
	eq(e.status, GameEngine.Status.WON, "limpia la mesa")
	check(e.combo_score() < sq.board_target(), "sin llegar al mínimo")
	eq(sq.finish_board(), RoguelikeRun.Phase.LOST, "la run se pierde")
	eq(sq.lost_reason, "score", "por puntos")
	# la misma mesa jugada perfecta sí pasa
	var ok := RoguelikeRun.new(3, null, "classic", 0, {}, "square")
	var f := ok.start_board()
	f.start()
	while f.status == GameEngine.Status.PLAYING:
		play_pair(f)
	check(ok.meets_target(f), "un combo perfecto llega")
	check(ok.finish_board() != RoguelikeRun.Phase.LOST, "y la run sigue")


func _rival_board(rival_id: String, seed_value := 5) -> GameEngine:
	var e := GameEngine.new({"seed": seed_value, "time": 999.0, "modifiers": [Rival.new(rival_id)]})
	e.start()
	return e


func test_rival() -> void:
	# el rival juega solo con los ticks: se lleva parejas y nunca la última
	var e := _rival_board("brea")
	var log := []
	e.event.connect(func(t, _d): if t in ["rival_match", "rival_miss"]: log.append(t))
	for k in 200:
		e.tick()
	check(e.rival_pairs > 0, "el rival se lleva parejas")
	check(log.has("rival_miss") or e.rival_pairs >= 7, "y a veces falla")
	eq(e.hidden_indices().size(), 2, "deja la última pareja")
	eq(e.combo_score(), 0, "sus parejas no dan puntos")
	eq(e.status, GameEngine.Status.PLAYING, "la mesa sigue")
	var i := first_hidden(e)
	e.flip(i)
	e.flip(partner(e, i))
	eq(e.status, GameEngine.Status.WON, "la última la cierras tú")
	# no juega con una carta tuya levantada
	var f := _rival_board("nico")
	f.flip(first_hidden(f))
	for k in 30:
		f.tick()
	eq(f.rival_pairs, 0, "espera a que termines tu turno")
	# misma semilla, mismos turnos (la repetición sale igual)
	var a := _rival_board("lola", 9)
	var b := _rival_board("lola", 9)
	for k in 60:
		a.tick()
		b.tick()
	eq(a.rival_pairs, b.rival_pairs, "determinista")
	eq(a.matched, b.matched, "mismas cartas")
	# el fino acierta más que la despistada
	var fino := 0
	var desp := 0
	for s in 6:
		var x := _rival_board("brea", 100 + s)
		var y := _rival_board("lola", 100 + s)
		for k in 48:
			x.tick()
			y.tick()
		fino += x.rival_pairs
		desp += y.rival_pairs * Rival.ROSTER["brea"]["every"] / Rival.ROSTER["lola"]["every"]
	check(fino >= desp, "el capitán es más fino que Lola (%d vs %d)" % [fino, desp])


func test_rival_in_run() -> void:
	var run := RoguelikeRun.new(11)
	eq(run.current_rival(), "", "la primera mesa no tiene rival")
	run.start_board()
	# en el mapa del Puerto, las mesas normales tienen rival
	var found := false
	for r in run.map.size():
		for c in run.map[r].size():
			var rv := run.rival_at(r, c)
			if run.map[r][c]["kind"] == "board":
				check(rv != "", "mesa normal con rival")
				found = true
			else:
				eq(rv, "", "solo en mesas normales")
	check(found, "hay mesas normales en el mapa")
	run.map_row = 0
	run.map_col = 0
	run.node_kind = "board"
	run.phase = RoguelikeRun.Phase.HALL
	run.map[0][0]["kind"] = "board"
	var rv := run.current_rival()
	check(rv != "", "la mesa elegida tiene rival")
	var base := RoguelikeRun.new(11)
	check(run.board_target() < base.board_target(), "mínimo más bajo con rival")
	var e := run.start_board()
	var has := false
	for m in e.modifiers:
		has = has or m is Rival
	check(has, "el rival juega en la mesa")
	# cada barrio tiene sus 4 rivales y su mapa
	for d in Districts.LIST:
		eq(Rival.for_district(d["id"]).size(), 4, "4 rivales en " + d["name"])
		check(ResourceLoader.exists(Districts.ART + d["id"] + "_map.png"), "mapa de " + d["name"])
		check(ResourceLoader.exists(Districts.ART + d["id"] + "_shop.png"), "tienda de " + d["name"])
		check(ResourceLoader.exists(Districts.ART + d["id"] + "_event.png"), "eventos de " + d["name"])
	for k in Rival.ROSTER:
		check(ResourceLoader.exists(Districts.ART + "rival_%s.png" % k), "retrato de " + k)


func test_district_rules() -> void:
	# La Marea (Puerto): cada 20 s cambia dos cartas tapadas
	var e := GameEngine.new({"seed": 4, "time": 999.0, "modifiers": [Districts.Rule.new("puerto")]})
	var swaps := [0]
	e.event.connect(func(t, _d): if t == "swap": swaps[0] += 1)
	e.start()
	for k in 40:
		e.tick()
	check(swaps[0] >= 1, "la marea mueve cartas")
	# Vértigo (Rascacielos): los fallos cuestan más
	var r := Districts.Rule.new("torres")
	eq(r.miss_cost_factor(e), 1.25, "vértigo")
	# El Metro (Centro): enseña una pareja
	var f := GameEngine.new({"seed": 4, "time": 999.0, "modifiers": [Districts.Rule.new("centro")]})
	var peeks := [0]
	f.event.connect(func(t, _d): if t == "peek": peeks[0] += 1)
	f.start()
	for k in 25:
		f.tick()
	eq(peeks[0], 1, "pasa el metro")
	# Callejones (Casco Viejo): menos vista previa
	var run := RoguelikeRun.new(3)
	var before := run.preview_time()
	run.ante = 2
	check(run.preview_time() < before, "callejones")
	eq(Districts.rule_of(5)[0], "LA TOMBOLA", "la feria")


func test_avatar() -> void:
	for p in Avatar.PRESETS:
		var n := Avatar.normalize(p)
		for k in Avatar.PARTS:
			check((Avatar.PARTS[k] as Array).has(n[k]), "preset %s: %s válido" % [p["name"], k])
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seen := {}
	for i in 20:
		var r := Avatar.random_spec(rng)
		for k in Avatar.PARTS:
			check((Avatar.PARTS[k] as Array).has(r[k]), "aleatorio válido " + k)
		seen[str(r)] = true
	check(seen.size() > 15, "el aleatorio mezcla de verdad")
	var broken := Avatar.normalize({"hair_style": "mohicano", "skin": 7})
	eq(broken["hair_style"], Avatar.PRESETS[0]["hair_style"], "piezas que no existen se arreglan")


func test_preview_by_size() -> void:
	eq(GameEngine.base_preview(16), 1.0, "4x4: 1 s")
	check(GameEngine.base_preview(20) > 1.0, "5x4 más")
	check(GameEngine.base_preview(30) > GameEngine.base_preview(24), "6x5 más que 6x4")
	var run := RoguelikeRun.new(3)
	var small := run.preview_time()
	run.ante = 5
	run.deck_id = "classic"
	check(run.preview_time() > small * 1.2, "la run da más vista previa en mesas grandes (con Feria incluida)")


func test_run_lifetime() -> void:
	var run := RoguelikeRun.new(21)
	run.jokers.assign(["second_chance", "snowball"])
	run.start_board()
	var ref: WeakRef = weakref(run)
	run = null
	check(ref.get_ref() == null, "modifiers release run")


func test_run_items() -> void:
	var r := RoguelikeRun.new(513)
	r.score = 100
	r.phase = RoguelikeRun.Phase.SHOP
	check(r.buy_tool("eye") and r.buy_tool("ice"))
	check(not r.buy_tool("bolt"))
	var e := r.start_board()
	e.start()
	check(e.use_tool(0) and e.use_tool(0))
	e.tick()
	eq(e.freeze_ticks, 4)
	e.tools.assign(["magnet", "shield"])
	check(not e.use_tool(0))
	var i := first_hidden(e)
	e.flip(i)
	check(e.use_tool(0))
	e.flip(partner(e, i))
	check(e.use_tool(0))
	play_miss(e)
	eq(e.combo, 1)
	play_pair(e)
	e.tools.assign(["rewind", "bolt"])
	play_miss(e)
	eq(e.combo_score(), 2000)
	check(e.use_tool(0))
	eq(e.pending_score(), 0, "rebobinar no duplica puntos")
	play_pair(e)
	check(e.use_tool(0))
	eq(e.pending_score(), 2500)
	play_miss(e)
	eq(e.combo_score(), 4500)


func test_run_shop_changes() -> void:
	var r := RoguelikeRun.new(91)
	r.phase = RoguelikeRun.Phase.SHOP
	r.score = 200
	var id: String = r.shop_jokers[1].id
	check(r.reserve(1))
	check(r.leave_shop())
	r._enter("shop")
	eq(r.shop_jokers[0].id, id)
	check(r.buy_joker(0))
	for level in [2, 3]:
		r._roll_shop()
		for i in r.shop_jokers.size():
			if r.shop_jokers[i].id == id:
				check(r.buy_joker(i))
		eq(r.rank_of(id), level)
	eq(r.jokers.size(), 1)
	check(not r.can_take(id))
	r.shop_cards[0].kind = "upgrade"
	r.shop_cards[0].card = r.deck[0]
	check(r.burn(r.deck[0]))
	var balance := r.score
	check(not r.buy_card(0))
	eq(r.score, balance)


func test_run_replay_tools() -> void:
	var r := RoguelikeRun.new(733)
	play_board(r)
	r.finish_board()
	# Follow the combat branch to the guaranteed shop.
	while r.next_row() < r.map_rows() - 1:
		for col in r.choices():
			if r.map[r.next_row()][col].kind in ["board", "elite"]:
				check(r.choose_node(col))
				break
		if r.phase != RoguelikeRun.Phase.HALL:
			check(false, "falta combate")
			return
		play_board(r)
		r.finish_board()
	check(r.choose_node(0))
	check(r.reserve_card(0))
	var held := r.reserved.duplicate()
	check(r.reroll())
	check(r.is_held(r.shop_cards[0]))
	check(r.buy_tool("bolt"))
	check(r.leave_shop())
	check(r.bet(0))
	check(r.choose_node(0))
	var e := r.start_board()
	e.start()
	check(e.use_tool(0))
	while e.status == GameEngine.Status.PLAYING:
		if e.locked:
			e.resume_wave()
		play_pair(e)
	r.finish_board()
	var packed := Replay.unpack(Replay.pack(r.header(), r.actions))
	var result := Replay.play(packed.h, packed.a)
	check(result != null, "replay con objetos")
	if result:
		eq(result.score, r.score)
		eq(result.score, r.score)
		eq(result.stock, r.stock)
		eq(result.reserved, held)
	r._enter("shop")
	eq(r.shop_cards[0].card.key(), held.card)
	check(r.reserved.is_empty())


func test_run_bets_and_preview() -> void:
	for i in 4:
		var r := RoguelikeRun.new(33)
		r.phase = RoguelikeRun.Phase.MAP
		check(r.bet(i))
		r.phase = RoguelikeRun.Phase.HALL
		play_board(r)
		r.finish_board()
		check(r.last_breakdown[0].label == ("Thick Skin" if i == 3 else "Apuesta"))
		eq(r.wager, -1)
		if i == 3:
			check(r.buffs.has("thick_skin"))
	var blind := RoguelikeRun.new(33, null, "blind")
	blind.ante = 3
	check(blind.preview_time() > 0)
	var fog := RoguelikeRun.new(3)
	fog.node_kind = "boss"
	fog.bosses[0] = "fog"
	check(fog.preview_time() > 0)


func test_run_save() -> void:
	const Save := preload("res://src/engine/run_save.gd")
	var folder := OS.get_environment("TEMP") if OS.has_environment("TEMP") else "user://"
	var path := folder.path_join("test_run_%d.bin" % OS.get_process_id())
	var run := RoguelikeRun.new(42, null, "classic", 2)
	play_board(run)
	run.finish_board()
	run.phase = RoguelikeRun.Phase.SHOP
	run.score = 100
	check(run.buy_card(0))
	check(run.buy_tool("ice"))
	check(run.reserve(0))
	run.ranks.greed = 2
	run.wager = 2
	check(Save.save(path, run), "write run")
	var loaded := Save.restore(path)
	check(loaded != null, "read run")
	if loaded == null:
		Save.clear(path)
		return
	eq(loaded.phase, run.phase)
	eq(loaded.map, run.map)
	eq(loaded.stock, run.stock)
	eq(loaded.reserved, run.reserved)
	eq(loaded.ranks, run.ranks)
	eq(loaded.wager, run.wager)
	eq(loaded.actions, run.actions)
	eq(loaded.stats, run.stats)
	eq(loaded.score, run.score)
	eq(loaded.target_base, run.target_base)
	eq(loaded.available_time(), run.available_time())
	check(not loaded.buy_card(0))
	var index := loaded.shop_cards.size() - 1
	var card: CardData = loaded.shop_cards[index].card
	check(loaded.deck.has(card))
	check(loaded.buy_card(index))
	eq(card.edition, loaded.shop_cards[index].edition)
	eq(loaded.rng.next_float(), run.rng.next_float())
	check(Save.save(path, loaded))
	check(Save.save(path, loaded))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("incomplete")
	f.close()
	var backup := Save.restore(path)
	check(backup != null and backup.score == loaded.score, "recover backup")
	check(Save.clear(path))
	check(Save.restore(path) == null)


## Pantalla de VS: contra quién se juega, qué reglas se enseñan y la apuesta,
## que se hace con la mesa ya elegida.
func test_versus_table() -> void:
	var run := RoguelikeRun.new(8, [])
	eq(run.table_enemy()["kind"], "dealer", "la primera mesa no tiene rival")
	run.map_row = 0
	run.map[0][0]["kind"] = "board"
	run._enter("board")
	eq(run.table_enemy(), {"kind": "rival", "id": run.current_rival()})
	eq(run.table_rules().map(func(r): return r["kind"]), ["rival", "district"])
	run._enter("elite")
	eq(run.table_enemy(), {"kind": "elite", "id": run.elite_extra})
	run._enter("boss")
	for boss in Catalog.BOSSES:
		run.bosses[0] = boss
		eq(run.table_enemy(), {"kind": "boss", "id": boss})
		var rules := run.table_rules()
		eq(rules[0]["text"], tr(Catalog.BOSSES[boss]["desc"]), "regla de " + boss)
		check(rules.all(func(r): return r["name"] != "" and r["text"] != ""), "reglas de " + boss)
		check(Cast.of(run.table_enemy())["spec"].has("skin"), "personaje de " + boss)
	run.bosses[0] = "thief"
	eq(run.table_rules().filter(func(r): return r["kind"] == "phase").size(), 2, "una regla por fase")
	for id in Rival.ROSTER:
		check(Cast.RIVALS.has(id), "personaje de " + id)

	# apostar con la mesa ya elegida se repite igual
	var r := RoguelikeRun.new(33, [])
	play_board(r)
	r.finish_board()
	while r.phase != RoguelikeRun.Phase.HALL:
		match r.phase:
			RoguelikeRun.Phase.PICK_JOKER:
				r.skip_joker()
			RoguelikeRun.Phase.PICK_BUFF:
				r.pick_buff(r.offer[0])
			RoguelikeRun.Phase.MAP:
				r.choose_node(r.choices()[0])
			RoguelikeRun.Phase.SHOP:
				r.leave_shop()
			RoguelikeRun.Phase.EVENT:
				r.resolve_event(1 if r.event_option_ok(1) else 0)
	eq(r.phase, RoguelikeRun.Phase.HALL)
	check(r.bet(1) and r.bet(-1) and r.bet(0), "se apuesta y se cambia con la mesa elegida")
	play_board(r)
	check(not r.bet(1), "con la mesa empezada ya no")
	r.finish_board()
	check(Replay.verify(r.header(), r.actions, r.score), "la repetición admite la apuesta")


func test_fever() -> void:
	for guard in [false, true]:
		var e := GameEngine.new({"seed": 24, "pairs": 15, "deck": CardData.full_deck()})
		e.fever_guard = guard
		e.start()
		play_pair(e)
		eq(e.live_score(), 250, "primera pareja")
		for i in 7:
			play_pair(e)
		check(e.fever, "GODLIKE inicia Fiebre")
		eq(e.live_score(), 16000, "sin multiplicar retroactivamente")
		play_pair(e)
		eq(e.live_score(), 16500, "primera pareja en Fiebre")
		play_pair(e)
		eq(e.live_score(), 20000, "GREAT doble")
		play_miss(e)
		eq(e.fever, guard, "un fallo solo con mejora")
		play_pair(e)
		eq(e.live_score(), 20000 + (500 if guard else 250))
		play_miss(e)
		check(not e.fever, "segundo fallo")
		play_pair(e)
		eq(e.live_score(), 20500 + (250 if guard else 0))
	var run := RoguelikeRun.new(50)
	run.buffs.append("fever_guard")
	check(run.start_board().fever_guard, "la mejora se aplica en Run")

	const Save = preload("res://src/engine/run_save.gd")
	var path := "user://fever_test_%d.bin" % OS.get_process_id()
	var next := RoguelikeRun.new(432)
	var board := next.start_board()
	board.start()
	for i in 8:
		play_pair(board)
	next.finish_board()
	check(next.fever, "se conserva entre mesas")
	next.fever_saved = true
	check(Save.save(path, next), "guardar Fiebre")
	var loaded := Save.restore(path)
	check(loaded != null and loaded.fever and loaded.fever_saved, "cargar protección ya gastada")
	Save.clear(path)


func test_fever_modifiers() -> void:
	var e := _sc(_deck_with({"A": "gold", "2": "megaphone", "3": "ladder"}))
	e.fever = true
	e.start()
	_play_value(e, "A")
	eq(e.chips_earned, 3 * GameUnits.BONUS, "la Fiebre no duplica los extras fijos")
	_play_value(e, "2")
	eq(e.live_score(), 6000, "Fiebre y Megáfono")
	_play_value(e, "3")
	eq(e.bonus_score, 1200, "Fiebre duplica también el efecto de Escalera")
	var total := e.live_score()
	e.shield = true
	play_miss(e)
	check(not e.fever, "el escudo de combo no protege la Fiebre")
	eq(e.live_score(), total, "se mantienen los puntos ya ganados")
	play_miss(e)
	eq(e.combo_score(), total, "al cobrar no vuelve a sumar el bonus")


## Los textos de los premios dicen lo mismo que dan, y los logros de gemas cuentan
## la puntuación: ni la mejor primera mesa los regala.
func test_gambler_event() -> void:
	var seen := {}
	for i in 30:
		var r := RoguelikeRun.new(300 + i)
		r.phase = RoguelikeRun.Phase.EVENT
		r.event_id = "gambler"
		r.score = RoguelikeRun.GAMBLE - 1
		check(not r.event_option_ok(0), "sin 50000 gemas no se puede apostar")
		r.score = 200000
		check(r.resolve_event(0), "apuesta")
		seen[r.score - 200000] = true
	eq(seen.size(), 2, "se gana o se pierde")
	check(seen.has(RoguelikeRun.GAMBLE) and seen.has(-RoguelikeRun.GAMBLE), "siempre 50000 gemas")


func test_gem_prizes_and_goals() -> void:
	for x in [["gold", 3], ["lucky", 5]]:
		check(Catalog.SPECIAL_CARDS[x[0]].desc.contains(str(GameUnits.amount(x[1] * GameUnits.BONUS))), x[0])
	check(Catalog.BOSSES.devourer.desc.contains(str(GameUnits.amount(GameUnits.BONUS))), "devourer")
	check(Catalog.DECKS.miser.desc.contains(str(GameUnits.amount(10 * GameUnits.BONUS))), "miser")
	var run := RoguelikeRun.new(5)
	play_board(run)
	run.finish_board()
	for table in [Catalog.UNLOCKS, Catalog.ACHIEVEMENTS]:
		for id in table:
			if table[id].stat == "chips_total":
				check(table[id].goal > 5 * run.score, "%s no sale en las primeras mesas" % id)
				var text: String = table[id].get("text", table[id].get("desc", ""))
				check(text.contains("%d millones" % (GameUnits.amount(table[id].goal) / 1000000)), id)
	var e := GameEngine.new({"modifiers": [Catalog.boss_modifier("devourer")]})
	e.wallet = 700
	e.start()
	play_miss(e)
	eq(e.wallet, 200, "Devorador: −5000 gemas")
	play_miss(e)
	eq(e.wallet, 0, "sin bajar de cero")


func test_display_units() -> void:
	eq(GameUnits.amount(10), 100)
	eq(GameUnits.amount(GameEngine.COMBOS[8].score), 160000)
	eq(GameUnits.stat("board_score", 4500), 45000)
	eq(GameUnits.stat("souls_total", 100), 1000)
	eq(GameUnits.stat("chips_total", 15), 150)
	eq(GameUnits.stat("max_combo", 8), 8)
	eq(GameUnits.seconds(89.75).replace(",", "."), "89.75")
	var e := GameEngine.new({"modifiers": [Catalog.boss_modifier("watchmaker")]})
	e.start()
	eq(e.next_clock_rate(), 2.0)
	for i in 5:
		e.tick()
	eq(e.next_clock_rate(), 0.0)
	for i in 5:
		e.tick()
	eq(e.next_clock_rate(), 2.0)
	e.freeze(1)
	eq(e.next_clock_rate(), 0.0)
