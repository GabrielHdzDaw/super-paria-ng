extends Node
## Recorre las pantallas y guarda capturas en user://shots (o SHOTS_DIR).
## xvfb-run godot --path godot --rendering-driver opengl3 res://tests/screenshot_tour.tscn

var out_dir := "user://shots"
var current: Node


func _ready() -> void:
	Session.save_path = "user://tour_run.bin"
	if OS.has_environment("SHOTS_DIR"):
		out_dir = OS.get_environment("SHOTS_DIR")
	DirAccess.make_dir_recursive_absolute(out_dir)
	if OS.has_environment("SHOTS_LOCALE"):
		Session.settings["locale"] = OS.get_environment("SHOTS_LOCALE")
		Session.apply_settings()
	await _tour()
	get_tree().quit()


func _show(path: String) -> Node:
	if current:
		current.queue_free()
		await get_tree().process_frame
	current = load(path).instantiate()
	add_child(current)
	return current


func _shot(name: String, wait := 0.5) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _pair_of(e: GameEngine, i: int) -> int:
	for j in e.cards.size():
		if j != i and e.is_pair(e.cards[i], e.cards[j]):
			return j
	return -1


func _tour() -> void:
	await _show("res://scenes/main_menu.tscn")
	await _shot("01_menu", 1.0)

	# Arcade: tres parejas seguidas
	Session.mode = Session.Mode.ARCADE
	var g = await _show("res://scenes/game/game_screen.tscn")
	await get_tree().create_timer(4.9).timeout
	var e: GameEngine = g.engine
	for k in 3:
		var i := -1
		for x in e.cards.size():
			if not e.matched[x]:
				i = x
				break
		e.flip(i)
		e.flip(_pair_of(e, i))
		await get_tree().create_timer(0.25).timeout
	await _shot("02_arcade_combo", 0.1)
	# tilt: ratón en la esquina superior derecha de una carta tapada y de una boca arriba
	for v in [g.views[e.hidden_indices()[0]], g.views[0]]:
		v._tilt.motion(Vector2(44, 6))
		v.set_process(true)
	Parallax._target = Vector2(1, 1)
	await _shot("12_tilt_parallax", 0.5)
	Parallax._target = Vector2.ZERO

	# Run: hall con tienda
	Session.run = RoguelikeRun.new(42)
	Session.mode = Session.Mode.RUN
	var run := Session.run
	run.score = 23
	run.jokers.assign(["burning_heart", "royal_court", "hourglass", "photographic_memory"])
	run.deck[0].edition = "holo"
	run.deck[3].edition = "ghost"
	run.deck[5].edition = "marked"
	run.deck[14].edition = "holo"
	run.buffs.assign(["sharp_eye"])
	run._roll_shop()
	run.phase = RoguelikeRun.Phase.SHOP
	run.joker_editions = {"royal_court": "holo", "photographic_memory": "gold"}
	if not run.shop_jokers.is_empty():
		run.shop_jokers[0]["edition"] = "ghost"
	run.last_breakdown.assign([{"label": "Mesa superada", "chips": 2000}, {"label": "Tiempo sobrante", "chips": 2500}, {"label": "Combos", "chips": 2000}, {"label": "Interés", "chips": 1000}])
	var h = await _show("res://scenes/run/hall.tscn")
	await _shot("03_hall_shop", 0.8)
	var shop_cards := h.find_children("*", "CardView", true, false)
	if not shop_cards.is_empty():
		InfoPopup.show_for(shop_cards[0], InfoPopup.shop_card_info(run.shop_cards[0]))
		await _shot("03b_hall_popup_card", 0.5)
		InfoPopup.hide_for(shop_cards[0], true)
	var shop_jokers := h.find_children("*", "JokerView", true, false)
	if not shop_jokers.is_empty():
		InfoPopup.show_for(shop_jokers[0], InfoPopup.joker_info(run.shop_jokers[0]["id"], run.shop_jokers[0].get("edition", ""), run))
		await _shot("03c_hall_popup_joker", 0.5)
		InfoPopup.hide_for(shop_jokers[0], true)
	h._set_tab("deck")
	await _shot("04_hall_deck", 0.3)
	h._set_tab("jokers")
	await _shot("05_hall_jokers", 0.3)

	# Primera mesa con tutorial, baraja de 4 colores y puntuación
	Progress.stats["tutorial_done"] = 0
	Session.settings["four_color"] = true
	run.board_in_ante = 1
	run.deck.assign(CardData.full_deck().slice(0, 26))
	g = await _show("res://scenes/game/game_screen.tscn")
	await get_tree().create_timer(6.5).timeout
	e = g.engine
	for k in 4:
		var t0 := e.hidden_indices()[0]
		e.flip(t0)
		e.flip(_pair_of(e, t0))
		await get_tree().create_timer(0.3).timeout
	await _shot("06a_tutorial_4color", 0.6)
	Session.settings["four_color"] = false
	run.deck.assign(CardData.suits_deck(["H", "S"]))

	# Mapa del ante
	run.phase = RoguelikeRun.Phase.MAP
	run.map_row = -1
	await _show("res://scenes/run/map.tscn")
	await _shot("05b_map", 1.0)
	var c1: int = run.map[0][0]["links"][0]
	run.map_path.assign([[0, 0], [1, c1]])
	run.map_row = 1
	run.map_col = c1
	run.map[2][run.map[1][c1]["links"][0]]["kind"] = "mystery"
	await _show("res://scenes/run/map.tscn")
	await _shot("05c_map_progress", 1.0)

	# Run: mesa de jefe
	run.node_kind = "boss"
	run.bosses[0] = "thief"
	g = await _show("res://scenes/game/game_screen.tscn")
	await _shot("06_boss_intro", 0.9)
	await get_tree().create_timer(7.5).timeout
	e = g.engine
	var i0 := e.hidden_indices()[0]
	e.flip(i0)
	e.flip(_pair_of(e, i0))
	var miss_a := e.hidden_indices()[0]
	var miss_b := -1
	for x in e.hidden_indices():
		if x != miss_a and not e.is_pair(e.cards[miss_a], e.cards[x]):
			miss_b = x
			break
	e.flip(miss_a)
	e.flip(miss_b)
	await _shot("07_boss_board", 0.3)
	await get_tree().create_timer(1.0).timeout
	await _shot("07b_seen_marks", 0.1)

	# Recuento de mesa superada
	Session.board_result = {
		"ante": 1, "board": 3, "boss": "thief",
		"points": [["GREAT", 2000, Palette.MINT], ["CRAZY", 5500, Palette.GOLD], ["Bonus", 1000, Palette.ORCHID], ["Mesa superada", RoguelikeRun.BOARD_POINTS, Palette.CREAM]],
		"chips": [{"label": "Mesa superada", "chips": 2000}, {"label": "Jefe derrotado", "chips": 3000}, {"label": "Tiempo sobrante", "chips": 1500}, {"label": "Combos", "chips": 2000}, {"label": "Interés", "chips": 2000}],
		"score_before": 23500, "score_after": 37000,
	}
	await _show("res://scenes/run/board_clear.tscn")
	await _shot("07c_board_clear_mid", 1.6)
	await _shot("07d_board_clear", 3.0)

	# Elegir comodín
	run.node_kind = "board"
	run.phase = RoguelikeRun.Phase.PICK_JOKER
	run._offer_jokers()
	var pk = await _show("res://scenes/run/picker.tscn")
	await _shot("08_picker", 1.0)
	var pj := (pk as Node).find_children("*", "JokerView", true, false)
	if pj.size() > 2:
		InfoPopup.show_for(pj[2], InfoPopup.joker_info(run.offer[2], "", run))
		await _shot("08a_picker_popup", 0.5)
		InfoPopup.hide_for(pj[2], true)

	# Evento entre mesas
	run.phase = RoguelikeRun.Phase.EVENT
	run.event_id = "altar"
	var ev = await _show("res://scenes/run/event.tscn")
	await _shot("08b_event", 0.8)
	ev._choose(0)
	await _shot("08c_event_result", 0.8)

	Progress.stats["ascension"] = 3
	Session.settings["last_ascension"] = 3
	await _show("res://scenes/run/run_setup.tscn")
	await _shot("08d_run_setup", 0.8)
	var rs_backs := get_tree().current_scene.find_children("*", "TextureButton", true, false)
	if rs_backs.size() > 1:
		rs_backs[1].mouse_entered.emit()
		await _shot("08d2_run_setup_info", 0.5)
		InfoPopup.hide_for(rs_backs[1], true)

	# Hall en modo infinito con Ascensión 5 (jefe con segundo efecto)
	var inf := RoguelikeRun.new(99, null, "arcane", 5)
	inf.endless = true
	inf.ante = 4
	inf.board_in_ante = 3
	inf._ensure_boss()
	Session.run = inf
	await _show("res://scenes/run/hall.tscn")
	await _shot("08e_hall_endless", 0.8)
	Session.run = run

	# Resumen de run ganada: botón de modo infinito
	var won := RoguelikeRun.new(5)
	won.phase = RoguelikeRun.Phase.WON
	Session.run = won
	Session.result = {"kind": "run", "won": true, "score": 98000, "boards": 9, "pairs": 72, "accuracy": 0.81,
		"best_combo": 8, "seed": 5, "ascension": 2, "daily": "", "endless": false, "ante": 3, "can_endless": true}
	await _show("res://scenes/summary/summary.tscn")
	await _shot("08f_summary_run", 3.5)
	Session.run = run

	Session.demo = true
	Session.result = {"kind": "run", "won": true, "score": 64000, "boards": 6, "pairs": 48, "accuracy": 0.77,
		"best_combo": 6, "seed": 5, "ascension": 0, "daily": "", "endless": false, "ante": 2, "can_endless": false, "demo_end": true}
	await _show("res://scenes/summary/summary.tscn")
	await _shot("08g_demo_end", 3.5)
	load("res://scenes/options/options.gd").tab = 1
	await _show("res://scenes/options/options.tscn")
	await _shot("08h_options", 0.8)
	Session.demo = false

	# Resumen arcade
	Session.result = {"kind": "arcade", "won": true, "time": 61,
		"combos": [{"name": "CRAZY", "level": 4, "score": 5500}, {"name": "GREAT", "level": 2, "score": 2000}, {"name": "MANIAC", "level": 5, "score": 7750}],
		"score": 76250, "pairs": 8, "accuracy": 0.67}
	await _show("res://scenes/summary/summary.tscn")
	await _shot("09_summary", 3.5)

	load("res://scenes/options/options.gd").tab = 2
	await _show("res://scenes/options/options.tscn")
	await _shot("10_options", 0.8)

	# Time up
	Session.mode = Session.Mode.ARCADE
	g = await _show("res://scenes/game/game_screen.tscn")
	await get_tree().create_timer(4.9).timeout
	g.engine.time_left = 1.0
	g.engine.tick()
	await _shot("11_time_up", 0.8)

	# Colección con algo de progreso y un aviso de desbloqueo
	Progress.reset()
	Progress.stats["combos_closed"] = 12
	Progress.stats["gold_matched"] = 4
	Progress.record_max("max_combo", 8)
	await _show("res://scenes/collection/collection.tscn")
	await get_tree().create_timer(0.3).timeout
	Progress.add("runs_won")
	await _shot("13_collection_toast", 0.9)
	current._show_info("joker", "midas")
	await _shot("14_collection_info", 3.5)
	current.tab = "decks"
	current._rebuild()
	current._show_info("deck", "arcane")
	await _shot("14b_collection_decks", 0.5)
	for k in 4:
		Progress.record_run({"date": "2026-12-0%d" % (k + 5), "seed": 1000 + k, "deck": ["classic", "blind", "miser", "arcane"][k],
			"ascension": k, "daily": k == 2, "won": k % 2 == 0, "endless": k == 0, "ante": 5 if k == 0 else 2,
			"boards": 9 - k * 2, "score": 120000 - k * 30000, "jokers": ["greed", "infinity"], "best_combo": 6})
	current.tab = "history"
	current._rebuild()
	await _shot("14c_collection_history", 0.5)
	Progress.add("runs_won")
	current.tab = "achievements"
	current._rebuild()
	await _shot("14d_achievements", 1.0)
	Platform.submit("ascension_0", 123456)
	Platform.submit("ascension_0", 98000)
	current.tab = "ranking"
	current.board_idx = 1
	current._rebuild()
	await _shot("14e_ranking", 0.5)

	await _show("res://scenes/dev/art_gallery.tscn")
	await _shot("15_gallery", 0.6)
	load("res://scenes/dev/art_gallery.gd").page = 1
	await _show("res://scenes/dev/art_gallery.tscn")
	await _shot("15b_gallery_editions", 1.0)
	load("res://scenes/dev/art_gallery.gd").page = 0

	Session.settings["crt"] = 1.0
	Session.apply_settings()
	await _show("res://scenes/main_menu.tscn")
	await _shot("16_menu_crt", 1.0)
	Session.settings["crt"] = 0.0
	Session.apply_settings()
