extends "res://tests/screenshot_tour.gd"


func _tour() -> void:
	Progress.stats["tutorial_done"] = 1
	Tutorial.stop()
	for style in ["classic", "square"]:
		Session.mode = Session.Mode.RUN
		Session.active_style = style
		Session.run = RoguelikeRun.new(8, null, "classic", 0, {}, style)
		var run := Session.run
		run.map_row = 0
		run.map_col = 0
		run.map[0][0]["kind"] = "board"
		run.node_kind = "board"
		run.phase = RoguelikeRun.Phase.HALL
		var g = await _show("res://scenes/game/game_screen.tscn")
		await get_tree().create_timer(6.5).timeout
		var e: GameEngine = g.engine
		for k in 3:
			var hid := e.hidden_indices()
			e.flip(hid[0])
			e.flip(_pair_of(e, hid[0]))
			await get_tree().create_timer(0.35).timeout
		await _shot("h_%s_combo" % style, 0.15)
		var hid2 := e.hidden_indices()
		var other := hid2[1] if _pair_of(e, hid2[0]) != hid2[1] else hid2[2]
		e.flip(hid2[0])
		e.flip(other)
		await _shot("h_%s_after" % style, 1.4)
