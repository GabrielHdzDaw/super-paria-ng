extends SceneTree
## Se sigue jugando mientras vuelan las gemas: el reloj corre, las cartas
## responden y el marcador acaba cuadrando aunque se crucen varios premios.


func _initialize() -> void:
	_run.call_deferred()


func _pair(e: GameEngine) -> Array:
	for a in e.hidden_indices():
		for b in e.hidden_indices():
			if a != b and e.is_pair(e.cards[a], e.cards[b]):
				return [a, b]
	return []


func _run() -> void:
	var session = root.get_node("Session")
	session.settings.vibration = false
	session.mode = session.Mode.ARCADE
	session.settings.arcade_size = "6x5"
	change_scene_to_file("res://scenes/game/game_screen.tscn")
	await scene_changed
	var game = current_scene
	var e: GameEngine = game.engine
	while e.status != GameEngine.Status.PLAYING:
		await process_frame
	var rest := [game.board.position, game.board.scale, game.board.pivot_offset]
	var busiest := 0
	var before := e.time_left
	# 11 parejas a toda prisa: la 8.ª carga GODLIKE y las siguientes son fiebre
	for n in 11:
		for i in _pair(e):
			game.views[i].pressed.emit()
			assert(e.face_up[i], "la carta responde con gemas en el aire")
		await create_timer(0.25).timeout
		busiest = maxi(busiest, game._pending)
	assert(e.pairs == 11 and busiest >= 2, "se cruzan varios premios")
	assert(e.time_left < before, "el reloj corre")
	# romper la racha en plena carga: la mesa vuelve a su sitio
	var h := e.hidden_indices()
	for i in h:
		if not e.is_pair(e.cards[h[0]], e.cards[i]):
			game.views[h[0]].pressed.emit()
			game.views[i].pressed.emit()
			break
	if game._collecting:
		await game.rewards_done
	await create_timer(1.2).timeout
	assert(game.board.position == rest[0] and game.board.scale.is_equal_approx(rest[1]) and game.board.pivot_offset == rest[2], "la mesa no se descoloca")
	assert(game._credited_score == game._target_score(), "el marcador cuadra")
	assert(int(game.lbl_score.text) == game._target_score())
	assert(range(30).all(func(i): return game.views[i].matched == e.matched[i]))
	assert(game._flight._tokens.is_empty() and game._pending == 0 and game._impact.chain == e.combo)
	# la mesa se recoloca con un premio a medias (jefe El espejo)
	var p := _pair(e)
	e.flip(p[0])
	e.flip(p[1])
	await process_frame
	var turned: Array[int] = []
	turned.assign(range(30))
	turned.reverse()
	e.rearrange(turned)
	await game.rewards_done
	await create_timer(0.3).timeout
	assert(range(30).all(func(i): return game.views[i].matched == e.matched[i]), "cada carta marcada en su sitio nuevo")
	# la última pareja: el cobro final no gasta reloj
	while e.status == GameEngine.Status.PLAYING:
		p = _pair(e)
		e.flip(p[0])
		e.flip(p[1])
	assert(game.tick_timer.is_stopped() and game._collecting)
	await game.rewards_done
	assert(game._credited_score == game._target_score() and game._ending)
	await process_frame
	print("Seguir jugando OK")
	unload_current_scene()
	root.get_node("Audio").queue_free()
	await create_timer(0.3).timeout
	quit()
