extends "res://tests/screenshot_tour.gd"
## Capturas de la pantalla de VS y de los personajes a los lados de la mesa,
## con aciertos, fallos y final. Termina con error si algo no cuadra.
## xvfb-run godot --path godot --rendering-driver opengl3 res://tests/versus_tour.tscn


func _prepare(kind: String, ante := 1, style := "classic") -> RoguelikeRun:
	Session.mode = Session.Mode.RUN
	Session.active_style = style
	Session.table_back = ""
	Session.run = RoguelikeRun.new(8, null, "classic", 0, {}, style)
	var run := Session.run
	run.ante = ante
	run._gen_map()
	run.chips = 12
	run.map_row = 0
	run.map_col = 0
	run.map[0][0]["kind"] = kind
	run._enter(kind)
	return run


func _tour() -> void:
	Progress.stats["tutorial_done"] = 1
	Tutorial.stop()
	Avatar.save(Avatar.PRESETS[1])
	_prepare("board")
	var v = await _show("res://scenes/run/versus_table.tscn")
	await _shot("v_01_rival", 2.6)
	v.bets[1].pressed.emit()
	assert(Session.run.wager == 1)
	await _shot("v_02_apuesta", 0.5)
	_prepare("elite", 3)
	await _show("res://scenes/run/versus_table.tscn")
	await _shot("v_03_dificil", 2.6)
	var run := _prepare("boss", 5, "square")
	run.bosses[4] = "mirror"
	run.boss_extras[4] = "taxman"
	run.chips = 1
	await _show("res://scenes/run/versus_table.tscn")
	await _shot("v_04_jefe", 2.6)
	for style in ["classic", "square"]:
		await _table(style)


func _table(style: String) -> void:
	var run := _prepare("board", 1 if style == "classic" else 4, style)
	run.jokers.assign(["burning_heart", "royal_court", "hourglass", "photographic_memory", "gold_rush", "momentum"])
	run.stock.assign(["eye", "ice"])
	run.bet(0)
	var g = await _show("res://scenes/game/game_screen.tscn")
	await get_tree().create_timer(6.5).timeout
	var e: GameEngine = g.engine
	await _shot("m_%s_0" % style, 0.1)
	var hid := e.hidden_indices()
	e.flip(hid[0])
	e.flip(_pair_of(e, hid[0]))
	assert(g.me.mood == "happy" and g.foe.mood == "angry")
	await _shot("m_%s_1_acierto" % style, 0.6)
	for k in 3:
		hid = e.hidden_indices()
		e.flip(hid[0])
		e.flip(_pair_of(e, hid[0]))
		await get_tree().create_timer(0.3).timeout
	assert(g.me.mood == "cheer" and g.foe.mood == "furious")
	await _shot("m_%s_2_racha" % style, 0.4)
	hid = e.hidden_indices()
	e.flip(hid[0])
	e.flip(hid[1] if _pair_of(e, hid[0]) != hid[1] else hid[2])
	assert(g.me.mood == "shock" and g.foe.mood == "laugh")
	await _shot("m_%s_3_fallo" % style, 0.5)
	while e.time_left > 0.0 and e.status == GameEngine.Status.PLAYING:
		e.tick()
	assert(g.me.rest == "beaten" and g.foe.rest == "cheer")
	await _shot("m_%s_4_derrota" % style, 0.9)
