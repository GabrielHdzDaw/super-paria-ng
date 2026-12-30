extends SceneTree
## La mesa cae, golpea, se inclina y luego se reparte. Con la mesa inclinada,
## el clic tiene que dar en la carta que se ve debajo del puntero.


func _initialize() -> void:
	_run.call_deferred()


func _click(point: Vector2) -> void:
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = point
		b.global_position = point
		root.push_input(b, true)


func _run() -> void:
	var session = root.get_node("Session")
	session.settings.vibration = false
	session.settings.shake = 1.0
	for mode in ["classic", "square", "large", "versus", "flat"]:
		session.active_style = "square" if mode == "square" else "classic"
		session.settings.table_3d = mode != "flat"
		session.settings.arcade_size = "6x5" if mode == "large" else "4x4"
		session.mode = session.Mode.VERSUS if mode == "versus" else session.Mode.ARCADE
		session.versus = {"seed": 123, "me": {}, "rival": {}}
		change_scene_to_file("res://scenes/game/game_screen.tscn")
		await scene_changed
		var game = current_scene
		var home: Vector2 = game._board_pos
		assert(game.board.position.y < home.y - 300, "empieza fuera de la pantalla")
		assert(game.views.all(func(v): return not v.visible), "sin cartas hasta que se posa")
		var shook := false
		while not game.views[0].visible:
			shook = shook or game._impact._layers.any(func(layer): return layer.position.length() > 3.0)
			await process_frame
		assert(shook, "el golpe hace temblar la pantalla")
		assert(game.board.position == home, "cae justo en su sitio")
		while game.engine.status != GameEngine.Status.PLAYING:
			await process_frame
		assert(range(game.views.size()).all(func(i): return game.views[i].position.is_equal_approx(game._slot(i))))
		if mode == "versus":
			assert(game.rival_views.all(func(v): return v.visible))
			assert(range(16).all(func(i): return game.rival_views[i].position.is_equal_approx(game._slot(i))))
		if mode != "flat":
			var table = game._table_3d
			assert(table.tilt == 1.0)
			for p in [Vector2.ZERO, table.center, game.board.size]:
				assert(table.unproject(table.project(p)).distance_to(p) < 0.01)
			# la carta de arriba a la izquierda se ve más abajo y hacia dentro
			assert(table.project(Vector2.ZERO).x > 2.0 and table.project(Vector2.ZERO).y > 2.0)
		var got := []
		for v in game.views:
			for c in v.pressed.get_connections():
				v.pressed.disconnect(c.callable)
			v.pressed.connect(func(): got.append(v))
		for i in game.views.size():
			for corner in [Vector2(3, 3), game.CARD / 2, game.CARD - Vector2(3, 3)]:
				var at: Vector2 = game._slot(i) + corner
				if mode != "flat":
					at = game._table_3d.project(at)
				got.clear()
				_click(game.board.get_global_transform() * at)
				assert(got == [game.views[i]], "%s: carta %d en %s" % [mode, i, corner])
		print(mode, " OK")
		unload_current_scene()
		await process_frame
	root.get_node("Audio").queue_free()
	await create_timer(0.3).timeout
	print("Drop OK")
	quit()
