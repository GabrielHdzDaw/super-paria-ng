extends "res://tests/screenshot_tour.gd"
## Capturas del tutorial del modo Run.
## xvfb-run godot --path godot --rendering-driver opengl3 res://tests/tutorial_tour.tscn


func _next(name: String, wait := 0.4) -> void:
	await _shot(name, wait)
	Tutorial._close()


func _tour() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in ["tutorial_done", "tutorial_asked", "tutorial_pending", "runs_won", "runs_lost"]:
		Progress.stats[k] = 0
	print("should_ask ", Tutorial.should_ask())
	Session.set_chosen_style(OS.get_environment("TUT_STYLE") if OS.has_environment("TUT_STYLE") else CardStyle.CLASSIC)
	await _show("res://scenes/run/run_setup.tscn")
	Tutorial.ask(func(_y): pass)
	await _shot("t_00_ask", 0.8)
	Tutorial._layer.queue_free()
	Tutorial._layer = null

	Session.mode = Session.Mode.RUN
	Session.use_chosen_style()
	Session.run = RoguelikeRun.new(7, null, "classic", 0, {}, Session.active_style)
	Tutorial.begin()
	var g = await _show("res://scenes/game/game_screen.tscn")
	for s in ["t_01_intro", "t_02_clock", "t_03_goal", "t_04_jokers", "t_05_board"]:
		await _next(s, 0.8)
	await get_tree().create_timer(5.5).timeout
	var e: GameEngine = g.engine
	var hid := e.hidden_indices()
	e.flip(hid[0])
	e.flip(_pair_of(e, hid[0]))
	await _next("t_06_match", 0.8)
	hid = e.hidden_indices()
	var other := hid[1] if _pair_of(e, hid[0]) != hid[1] else hid[2]
	e.flip(hid[0])
	e.flip(other)
	await _next("t_07_miss", 0.8)

	var run := Session.run
	run.phase = RoguelikeRun.Phase.SHOP
	run.score = 30
	run._roll_shop()
	await _show("res://scenes/run/hall.tscn")
	for s in ["t_08_shop", "t_09_shop_cards", "t_10_shop_tools"]:
		await _next(s, 1.2)
	await _show("res://scenes/run/map.tscn")
	await _next("t_11_map", 1.2)
	# pantalla de VS: un rival y su apuesta
	run.map_row = 0
	run.map_col = 0
	run.map[0][0]["kind"] = "board"
	run._enter("board")
	await _show("res://scenes/run/versus_table.tscn")
	for s in ["t_11b_rival", "t_11c_bet"]:
		await _next(s, 1.8)
	run.phase = RoguelikeRun.Phase.MAP
	# recuento de la mesa
	Session.board_result = {"ante": 1, "board": 1, "boss": "", "points": [["GREAT", 2000, Palette.CREAM]],
		"chips": [{"label": "Mesa superada", "chips": 1500}], "score_before": 0, "score_after": 5200}
	await _show("res://scenes/run/board_clear.tscn")
	await _next("t_12_board_clear", 1.4)
	run._offer_jokers()
	run.phase = RoguelikeRun.Phase.PICK_JOKER
	await _show("res://scenes/run/picker.tscn")
	await _next("t_13_picker", 1.2)
	run.event_id = Catalog.EVENTS.keys()[0]
	run.phase = RoguelikeRun.Phase.EVENT
	await _show("res://scenes/run/event.tscn")
	await _next("t_14_event", 1.2)
	run._offer_buffs()
	run.phase = RoguelikeRun.Phase.PICK_BUFF
	await _show("res://scenes/run/picker.tscn")
	await _next("t_15_buff", 1.2)
	await _show("res://scenes/run/map.tscn")
	await _shot("t_16_done", 1.6)
	print("seen ", Tutorial._seen.keys(), " done ", Progress.stats["tutorial_done"])
