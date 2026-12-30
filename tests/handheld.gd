extends SceneTree
## Consola portátil: pantalla 4:3 y solo mando, sin ratón del sistema.
## SP_HANDHELD=1 godot --headless --path . -s res://tests/handheld.gd

var pad: Node
var shots := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	_run.call_deferred()


func _press(b: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func _hovered() -> Control:
	return root.gui_get_hovered_control()


func _aim(c: Control) -> void:
	pad._go(c)
	await process_frame
	await process_frame


func _scene(path: String) -> void:
	while current_scene == null or current_scene.scene_file_path != path or root.get_node("Scenes").is_busy():
		await process_frame
	await create_timer(0.6).timeout


func _shot(n: String) -> void:
	if shots:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/handheld_%s.png" % n)


func _run() -> void:
	pad = root.get_node("Gamepad")
	var session = root.get_node("Session")
	assert(session.handheld and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await _scene("res://scenes/main_menu.tscn")
	pad.jump(Vector2.DOWN)
	await process_frame
	await process_frame
	assert(_hovered() != null and _hovered().get_global_rect().has_point(pad.pointer()), "la cruceta mueve el puntero")
	await _aim(current_scene._button("combat"))
	assert(current_scene._selected == "combat", "señalar cambia la opción")
	await create_timer(0.5).timeout
	await _shot("menu")
	await _press(JOY_BUTTON_A)
	await create_timer(0.6).timeout
	assert(current_scene._stage == "style", "Combate pregunta la modalidad")
	await _aim(current_scene._button("classic"))
	await _press(JOY_BUTTON_A)
	await _scene("res://scenes/combat/deck_select.tscn")
	await _shot("mazo")
	current_scene._asking = true
	for b in current_scene.find_children("*", "Button", true, false):
		if b.custom_minimum_size.x == 140:
			await _aim(b)
	await _press(JOY_BUTTON_A)
	await _scene("res://scenes/combat/fight.tscn")
	var game = current_scene
	while game.battle.status != Battle.Status.PLAYING:
		await process_frame
	for i in game.views.size():
		await _aim(game.views[i])
		assert(_hovered() == game.views[i], "carta %d bajo el puntero" % i)
	await _press(JOY_BUTTON_A)
	assert(game.battle.face_up[15], "A levanta la carta señalada")
	# mientras la carta gira se ve de canto: el puntero no se mueve de su casilla
	pad._auto_place()
	await _aim(game.views[15])
	var spot: Vector2 = pad.pointer()
	for up in [false, true]:
		game.views[15].flip(up)
		for k in 20:
			await process_frame
			pad._auto_place()
			assert(pad.pointer() == spot, "el puntero salta a otra carta al girar")
	game.views[15].scale.x = 0.0
	pad._auto_place()
	assert(pad.pointer() == spot, "de canto del todo tampoco salta")
	pad.jump(Vector2.UP)
	assert(pad.pointer().distance_to(pad._rect(game.views[11]).get_center()) < 2.0, "la cruceta sigue desde la carta que gira")
	game.views[15].scale.x = 1.0
	await _shot("combate")
	await _press(JOY_BUTTON_START)
	assert(paused and game.pause_layer != null, "START pausa")
	await _press(JOY_BUTTON_B)
	assert(not paused)
	session.settings.arcade_size = "6x5"
	session.start_arcade()
	await _scene("res://scenes/game/game_screen.tscn")
	game = current_scene
	while game.engine.status != GameEngine.Status.PLAYING:
		await process_frame
	for i in game.views.size():
		await _aim(game.views[i])
		assert(_hovered() == game.views[i], "6x5: carta %d" % i)
	await _shot("arcade")
	var full: Rect2 = game._frame.get_global_rect()
	assert(root.get_visible_rect().encloses(full), "la mesa cabe en la pantalla")
	assert(game.board.scale.x > 1.1, "6x5 ampliada")
	session.start_versus(5)
	await create_timer(0.1).timeout
	while root.get_node("Scenes").is_busy() or current_scene == game or current_scene == null:
		await process_frame
	game = current_scene
	while game.engine.status != GameEngine.Status.PLAYING:
		await process_frame
	assert(not game._frame.get_global_rect().intersects(game._rival_frame.get_global_rect()), "las dos mesas no se pisan")
	for i in game.views.size():
		await _aim(game.views[i])
		assert(_hovered() == game.views[i], "versus: carta %d" % i)
	print("Consola OK")
	unload_current_scene()
	root.get_node("Audio").queue_free()
	await create_timer(0.3).timeout
	quit()
