extends SceneTree
## Prueba la mesa clásica, ilustrada, versus y el modo sin 3D.
## Con GPU, guarda capturas de revisión en .godot/.


func _initialize() -> void:
	_run.call_deferred()


func _shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_png("res://.godot/table_" + label + ".png") == OK)


func _move(point: Vector2) -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.position = point
	mouse.global_position = point
	root.push_input(mouse, true)


func _run() -> void:
	var session = root.get_node("Session")
	session.settings.parallax = 1.0
	session.settings.table_3d = true
	session.active_style = "classic"
	session.run = RoguelikeRun.new(47)
	session.run.phase = RoguelikeRun.Phase.SHOP
	for scene in ["main_menu", "run/hall", "collection/collection", "run/picker"]:
		if scene == "run/picker":
			session.run.phase = RoguelikeRun.Phase.PICK_JOKER
			session.run.offer.assign(["second_chance", "snowball", "insurance"])
			session.active_style = "square"
		change_scene_to_file("res://scenes/" + scene + ".tscn")
		await scene_changed
		_move(Vector2(545, 300))
		await create_timer(2.0 if scene == "main_menu" else 0.85).timeout
		await _shot(scene.get_file())
		print(scene, " OK")
		unload_current_scene()
		await process_frame
	session.run = null
	for mode in ["classic", "square", "versus", "large", "flat"]:
		session.active_style = "square" if mode == "square" else "classic"
		session.settings.table_3d = mode != "flat"
		session.settings.arcade_size = "6x5" if mode == "large" else "4x4"
		session.mode = session.Mode.ARCADE
		if mode == "versus":
			session.mode = session.Mode.VERSUS
			session.versus = {"seed": 123, "me": {}, "rival": {}}
		change_scene_to_file("res://scenes/game/game_screen.tscn")
		await scene_changed
		var game = current_scene
		while not game.views[0].visible:
			await process_frame
		await create_timer(3.4 if mode == "large" else 2.2).timeout
		if mode == "large":
			assert(game.views.size() == 30)
			game.views[0].edition = "holo"
			game.views[1].edition = "marked"
			game.views[2].edition = "ghost"
			game.views[3].hide_suit = true
			game.views[4].matched = true
			await create_timer(0.1).timeout
		assert(game.views[0].spatial == (mode != "flat"))
		if mode != "flat":
			var table = game._table_3d
			assert(table.pieces.size() == game.views.size())
			assert(table.pieces[0].art.face_up == game.views[0].face_up)
			if mode == "versus":
				assert(game._rival_3d.pieces.size() == game.rival_views.size())
			await _shot(mode)
			if mode == "classic":
				table.pulse(7, table.center)
			var card = game.views[0]
			for step in 12:
				_move(game.board.get_global_transform() * table.project(card.position + Vector2(14 - step, 10)))
				await process_frame
			assert(table.pieces[0].body.position.z > 3.0)
			assert(card.surface_pose().y < -0.12)
			game.views[1].flip(false, 0.35)
			await create_timer(0.12).timeout
			await _shot(mode + "_turn")
			await create_timer(0.28).timeout
			assert(not table.pieces[1].art.face_up)
			_move(Vector2(618, 325))
			card._tilt.motion(Vector2(90, 90))
			card.set_process(true)
			await create_timer(0.42).timeout
			assert(card.surface_pose() == Vector3.ZERO)
			assert(table.pieces[0].body.position.z == 2.0)
			var seat := Vector3(deg_to_rad(table.SEAT), 0, 0)
			var orbit: float = table.camera.rotation.distance_to(seat)
			assert(orbit > 0.02 and orbit < 0.058)
			await _shot(mode + "_tilt")
			session.settings.parallax = 0.0
			await create_timer(0.65).timeout
			assert(table.camera.rotation.distance_to(seat) < 0.002)
			session.settings.parallax = 1.0
			if mode == "large":
				assert(table.pieces[1].art.edition == "marked")
				assert(table.pieces[3].art.hide_suit)
				assert(table.pieces[4].art.matched)
			if mode == "classic":
				for v in game.views:
					v.face_up = false
				await create_timer(0.10).timeout
				await _shot("backs")
		if mode == "flat":
			await _shot(mode)
		print(mode, " OK")
		unload_current_scene()
		await process_frame
	root.get_node("Audio").queue_free()
	await create_timer(0.4).timeout
	quit()
