extends SceneTree


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var session = root.get_node("Session")
	var folder := OS.get_environment("TEMP") if OS.has_environment("TEMP") else "user://"
	session.save_path = folder.path_join("resume_%d.bin" % OS.get_process_id())
	session.mode = session.Mode.RUN
	session.run = RoguelikeRun.new(325)
	session.checkpoint()
	var first = session.run.start_board().cards.map(func(c): return c.key())
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	print(current_scene.scene_file_path)
	assert(session.has_run())
	await process_frame
	change_scene_to_file("res://scenes/run/run_setup.tscn")
	await scene_changed
	print(current_scene.scene_file_path)
	current_scene._request_start("run")
	await process_frame
	assert(current_scene.find_children("*", "Label", true, false).any(
		func(l): return l.text == "¿REEMPLAZAR PARTIDA?" or l.text == tr("¿REEMPLAZAR PARTIDA?")))
	session.continue_run()
	await scene_changed
	print(current_scene.scene_file_path)
	await create_timer(1.0).timeout
	assert(current_scene.scene_file_path == "res://scenes/game/game_screen.tscn")
	assert(first == session.run.engine.cards.map(func(c): return c.key()))
	session.run.phase = RoguelikeRun.Phase.LOST
	session.checkpoint()
	assert(not FileAccess.file_exists(session.save_path))
	unload_current_scene()
	await process_frame
	session.run = RoguelikeRun.new(326)
	session.run.daily = "2026-01-01"
	session.run.phase = RoguelikeRun.Phase.MAP
	session.checkpoint()
	assert(FileAccess.file_exists(session.save_path))
	session.run.phase = RoguelikeRun.Phase.HALL
	session.checkpoint()
	assert(not FileAccess.file_exists(session.save_path))
	print("Resume OK")
	root.get_node("Audio").queue_free()
	await create_timer(0.25).timeout
	quit()
