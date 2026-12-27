extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var session = root.get_node("Session")
	session.mode = session.Mode.ARCADE
	session.settings.arcade_size = "6x5"
	session.active_style = "square"
	change_scene_to_file("res://scenes/game/game_screen.tscn")
	await scene_changed
	var game = current_scene
	var e: GameEngine = game.engine
	while e.status != GameEngine.Status.PLAYING:
		await process_frame
	var initial: String = game.lbl_time.text
	await create_timer(0.18).timeout
	assert(initial != game.lbl_time.text)
	assert(game.lbl_time.text.length() >= 5)
	for n in range(1, 10):
		var hidden := e.hidden_indices()
		var a: int = hidden[0]
		for b in hidden:
			if a != b and e.is_pair(e.cards[a], e.cards[b]):
				game._on_card_pressed(a)
				game._on_card_pressed(b)
				break
		assert(game._collecting and game.tick_timer.paused)
		var time := e.time_left
		var timer: float = game.tick_timer.time_left
		var shown_time: String = game.lbl_time.text
		await create_timer(0.06).timeout
		assert(game._flight.visible)
		assert(game.lbl_time.text == shown_time)
		assert(game._flight._tokens.size() == 2 + mini(n, 8))
		assert(game._flight._hold >= 0.32)
		if n in [3, 8, 9] and DisplayServer.get_name() != "headless":
			await create_timer(0.06 if n == 3 else 0.4).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/fever%d.png" % n)
		await game.rewards_done
		assert(is_equal_approx(time, e.time_left))
		assert(absf(timer - game.tick_timer.time_left) < 0.05)
		assert(game._credited_score == e.live_score() * 10)
		print("x", n, " ", game._credited_score)
	assert(game.bg.family == "fever")
	assert(root.get_node("Audio")._active.pitch_scale > 1)
	var left := e.hidden_indices()
	e.flip(left[0])
	for i in left:
		if i != left[0] and not e.is_pair(e.cards[left[0]], e.cards[i]):
			e.flip(i)
			break
	assert(not e.fever and game.bg.family == "arcade")
	assert(root.get_node("Audio")._active.pitch_scale == 1)
	await create_timer(0.9).timeout
	session.mode = session.Mode.RUN
	session.run = RoguelikeRun.new(47, null, "classic", 0, {}, "square")
	session.run.fever = true
	session.run.buffs.append("fever_guard")
	root.get_node("Progress").stats["tutorial_done"] = 1
	change_scene_to_file("res://scenes/game/game_screen.tscn")
	await scene_changed
	game = current_scene
	e = game.engine
	while e.status != GameEngine.Status.PLAYING:
		await process_frame
	assert(e.fever and e.fever_guard)
	var cash: String = game.lbl_chips.text
	var first := 0
	for i in range(1, e.cards.size()):
		if e.is_pair(e.cards[first], e.cards[i]):
			e.flip(first)
			e.flip(i)
			break
	e.award_chips(3, "gold")
	await create_timer(0.35).timeout
	assert(game.lbl_chips.text == cash)
	for money in [true, false]:
		var pile: Array = game._flight._tokens.filter(func(t): return t.money == money)
		assert(pile.size() >= 3)
		var bounds := Rect2(pile[0].spread, Vector2.ZERO)
		for token in pile:
			bounds = bounds.expand(token.spread)
		assert(bounds.size.x < 45 and bounds.size.y > 4)
		assert(bounds.size.y < 32)
	assert(game._flight._tokens.any(func(t): return not t.money))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/fever_cash.png")
	await game.rewards_done
	assert(int(game.lbl_chips.text) == int(cash) + 30)
	assert(game.lbl_goal.text.contains(str(e.live_score() * 10)))
	await process_frame
	session.run.phase = RoguelikeRun.Phase.HALL
	change_scene_to_file("res://scenes/run/hall.tscn")
	await scene_changed
	await create_timer(0.5).timeout
	var minis := current_scene.find_children("*", "CardView", true, false)
	assert(not minis.is_empty() and minis.all(func(v): return v.mini and v.square))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/fever_deck.png")
	print("Fever HUD OK")
	await process_frame
	unload_current_scene()
	root.get_node("Audio").queue_free()
	await create_timer(0.7).timeout
	quit()
