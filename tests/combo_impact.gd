extends SceneTree
## Ejercita el HUD real sin registrar logros ni resultados.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var session = root.get_node("Session")
	session.mode = session.Mode.ARCADE
	session.settings.arcade_size = "4x4"
	session.settings.shake = 1.0
	session.settings.flashes = 1.0
	session.settings.vibration = false
	change_scene_to_file("res://scenes/game/game_screen.tscn")
	await scene_changed
	var game = current_scene
	var fx = game._impact
	var e: GameEngine = game.engine
	while e.status != GameEngine.Status.PLAYING:
		await process_frame
	session.autoplay = true
	var base: Vector2 = game.board.position
	var peak := [0.0]
	var watch := func(): peak[0] = maxf(peak[0], fx._layers[0].position.length())
	process_frame.connect(watch)
	for n in range(1, 9):
		var hidden := e.hidden_indices()
		peak[0] = 0.0
		var a: int = hidden[0]
		for b in hidden:
			if a != b and e.cards[a].key() == e.cards[b].key():
				e.flip(a)
				e.flip(b)
				break
		assert(not game.tick_timer.paused)
		if n == 8:
			while game._collecting and not fx._charging:
				await process_frame
			assert(fx._charging)
			fx.hit(1, Vector2(220, 140), "")
			assert(fx.chain == 1)
			fx.reset()
		await game.rewards_done
		assert(fx.chain == n % 8)
		print("x", n, " impact ", fx._power)
		if n < 8:
			assert(peak[0] >= 3.0, "la pareja %d sacude la mesa" % n)
	assert(fx._finale and fx._power > 36.0)
	await create_timer(0.96).timeout
	assert(fx._layers.all(func(layer): return layer.position == Vector2.ZERO))
	game._reset_combo_ui()
	await process_frame
	await process_frame
	assert(fx._layers.all(func(layer): return layer.position == Vector2.ZERO))
	assert(game.board.position == base)
	assert(Engine.time_scale == 1.0)
	session.settings.shake = 0.0
	session.settings.flashes = 0.0
	game._update_combo_ui(9)
	await process_frame
	assert(fx._layers.all(func(layer): return layer.position == Vector2.ZERO))
	game._reset_combo_ui()
	process_frame.disconnect(watch)
	unload_current_scene()
	root.get_node("Audio").queue_free()
	await create_timer(0.3).timeout
	print("Combo OK")
	quit()
