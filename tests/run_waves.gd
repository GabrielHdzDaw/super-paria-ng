extends SceneTree

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var session = root.get_node("Session")
	root.get_node("Progress").stats["tutorial_done"] = 1
	root.get_node("Tutorial").stop()
	session.save_path = OS.get_environment("TEMP").path_join("waves_%d.bin" % OS.get_process_id())
	session.mode = session.Mode.RUN
	session.settings.shake = 1.0
	session.settings.vibration = false
	var run := RoguelikeRun.new(21)
	session.run = run
	run.phase = RoguelikeRun.Phase.SHOP
	run.score = 80
	run.jokers.append("gold_rush")
	run.ranks.gold_rush = 3
	run._roll_shop()
	change_scene_to_file("res://scenes/run/hall.tscn")
	await scene_changed
	await process_frame
	current_scene._set_tab("tools")
	await process_frame
	assert(run.buy_tool("eye") and run.buy_tool("ice"))
	run.leave_shop()
	change_scene_to_file("res://scenes/run/map.tscn")
	await scene_changed
	await process_frame
	run.ante = 3
	run.phase = RoguelikeRun.Phase.HALL
	change_scene_to_file("res://scenes/run/versus_table.tscn")
	await scene_changed
	await process_frame
	current_scene.bets[0].pressed.emit()
	await process_frame
	assert(run.wager == 0)
	change_scene_to_file("res://scenes/game/game_screen.tscn")
	await scene_changed
	var game = current_scene
	var e: GameEngine = game.engine
	assert(e.waves == 2)
	for stage in [1, 2]:
		var seen := false
		while e.locked:
			if game.views.size() == e.cards.size() and game.views.all(func(v): return v.face_up):
				assert(game.tick_timer.is_stopped())
				seen = true
			await process_frame
		assert(seen and game.views.all(func(v): return not v.face_up))
		print("Preview OK ", stage)
		if stage == 2:
			break
		assert(e.use_tool(1))
		while e.wave == 1:
			var hidden := e.hidden_indices()
			var a := hidden[0]
			for b in hidden:
				if a != b and e.is_pair(e.cards[a], e.cards[b]):
					e.flip(a)
					e.flip(b)
					break
			# el golpe llega tras la carga y el temblor empieza en la segunda pareja
			var shook := false
			var until := Time.get_ticks_msec() + 5000
			while Time.get_ticks_msec() < until and (game._collecting or (e.pairs == 2 and not shook)):
				shook = shook or game._impact._layers.any(func(layer): return layer.position != Vector2.ZERO)
				await process_frame
			assert(not game._collecting)
			if e.pairs == 2:
				assert(shook)
	unload_current_scene()
	root.get_node("Audio").queue_free()
	await create_timer(0.3).timeout
	print("Waves OK")
	quit()
