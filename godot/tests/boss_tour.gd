extends "res://tests/screenshot_tour.gd"
## Capturas y comprobaciones del Sabueso, el jefe final y la esfera (ratón y,
## con SP_MOBILE=1, dedo), entrando por el selector de peleas de la galería dev.
## SHOTS_DIR=carpeta xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 res://tests/boss_tour.tscn
##   SHOTS_LOCALE=en, en inglés; SHOTS_STYLE=square, con cartas ilustradas;
##   SHOTS_PART=hound|final|sphere, solo esa parte.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FALLO: ", what)


## Entre captura y captura no se dibuja, para que vaya más deprisa. Necesita
## --fixed-fps, y hay que quitarlo si el juego pasa a usar partículas de GPU.
func _shot(name: String, wait := 0.5) -> void:
	await _wait(wait)
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await get_tree().process_frame
	await super(name, 0.0)
	RenderingServer.render_loop_enabled = false


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _send(e: InputEventMouse, at: Vector2) -> void:
	e.position = get_viewport().get_final_transform() * at
	e.global_position = e.position
	Input.parse_input_event(e)


func _move_to(at: Vector2) -> void:
	_send(InputEventMouseMotion.new(), at)
	await _wait(0.05)


func _button(down: bool, at: Vector2) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = down
	_send(b, at)
	await _wait(0.05)


func _click(at: Vector2) -> void:
	await _move_to(at)
	await _button(true, at)
	await _button(false, at)


func _drag(from: Vector2, by: Vector2) -> void:
	await _move_to(from)
	await _button(true, from)
	for k in 8:
		await _move_to(from + by * (k + 1) / 8.0)
	await _button(false, from + by)


## La cortinilla va con el reloj real: mientras dura, no se puede cambiar de escena.
func _settled() -> void:
	while Scenes._busy:
		await get_tree().process_frame


## Abre una pelea y espera a que se pueda jugar.
func _fight(kind: String, id: String, ante: int, stage := 0) -> Control:
	while Scenes._busy:
		await get_tree().process_frame
	Session.start_fight(kind, id, ante, stage)
	await get_tree().scene_changed
	_check(get_tree().current_scene.scene_file_path.ends_with("versus_table.tscn"), "%s pasa por la pantalla de VS" % id)
	await _shot("b_00_vs_%s_%d" % [id, stage], 1.6)
	while Scenes._busy:
		await get_tree().process_frame
	get_tree().current_scene._play()
	await get_tree().scene_changed
	return get_tree().current_scene


func _playing(g: Control) -> void:
	while g.engine.status != GameEngine.Status.PLAYING or g.engine.locked:
		await get_tree().process_frame


func _pairs(g: Control, n: int) -> void:
	for k in n:
		if g.engine.first >= 0:
			g.engine.flip(_pair_of(g.engine, g.engine.first))
		else:
			await _flip_one(g.engine)
		await _wait(0.12)


func _flip_one(e: GameEngine) -> void:
	for i in e.hidden_indices():
		var p := _pair_of(e, i)
		if p >= 0:
			e.flip(i)
			e.flip(p)
			return


func _tour() -> void:
	Progress.stats["tutorial_done"] = 1
	# deja de ser la escena actual para seguir vivo al cambiar de escena
	get_tree().current_scene = null
	if OS.has_environment("SHOTS_LOCALE"):
		Session.settings["locale"] = OS.get_environment("SHOTS_LOCALE")
		TranslationServer.set_locale(Session.settings["locale"])
	Session.settings["card_style"] = OS.get_environment("SHOTS_STYLE") if OS.has_environment("SHOTS_STYLE") else "classic"
	Session.use_chosen_style()
	var part := OS.get_environment("SHOTS_PART")
	var kept := RoguelikeRun.new(5)
	Session.run = kept
	var wins: int = Progress.stats["max_combo"]
	if part in ["", "hound"]:
		await _hound(kept)
	if part in ["", "final"]:
		await _final()
	if part in ["", "sphere"]:
		await _sphere()
	_check(Progress.stats["max_combo"] == wins, "las peleas de prueba no cuentan para el progreso")
	print("boss_tour: ", "OK" if _fails == 0 else "%d FALLOS" % _fails)
	get_tree().quit(mini(_fails, 1))


func _pair_of(e: GameEngine, i: int) -> int:
	for j in e.hidden_indices():
		if j != i and e.is_pair(e.cards[i], e.cards[j]):
			return j
	return -1


## El selector CLASICA / ILUSTRADA manda en la pelea y no toca la del menú.
func _styles() -> void:
	var chosen := Session.chosen_style()
	for k in 2:
		var style: String = CardStyle.ALL[1 - k]
		await _settled()
		var gallery := get_tree().current_scene
		var pick: Button = gallery.find_child("Styles", true, false).get_child(1 - k)
		if not pick.disabled:
			await _click(pick.get_global_rect().get_center())
			await _wait(0.2)
		await _shot("b_01_peleas_%s" % style, 0.1)
		await _click(Vector2(42, 60))  # el primer rival
		await get_tree().scene_changed
		await _wait(1.6)
		await _settled()
		get_tree().current_scene._play()
		await get_tree().scene_changed
		var g := get_tree().current_scene
		await _playing(g)
		_check(Session.run.style == style and g.views[0].square == (style == CardStyle.SQUARE), "la pelea usa las cartas elegidas: %s" % style)
		await _shot("b_01_rival_%s" % style, 0.6)
		await _settled()
		Session.end_fight()
		await get_tree().scene_changed
		await _wait(1.0)
		_check(Session.active_style == chosen and Session.chosen_style() == chosen, "la modalidad del menú no cambia")


func _hound(kept: RoguelikeRun) -> void:
	Scenes.go("res://scenes/dev/art_gallery.tscn")
	await get_tree().scene_changed
	await _wait(1.0)
	get_tree().current_scene._go(4)
	await _shot("b_01_peleas", 0.4)
	await _styles()
	var g := await _fight("boss", "hound", 1)
	await _playing(g)
	await _shot("b_02_sabueso", 0.6)
	var shown: int = g.engine.first
	for i in g.engine.hidden_indices():
		if not g.engine.is_pair(g.engine.cards[i], g.engine.cards[shown]):
			g.engine.flip(i)
			break
	await _shot("b_03_sabueso_fallo", 0.3)
	await _wait(0.8)
	_check(g.views[shown].face_up and g.engine.first == shown, "la carta sigue levantada tras el fallo")
	await _pairs(g, 2)
	await _shot("b_04_sabueso_sigue", 0.8)
	Session.end_fight()
	await get_tree().scene_changed
	_check(Session.run == kept and not Session.practice, "vuelve la run que había")
	await _wait(1.0)


func _final() -> void:
	var g := await _fight("boss", Catalog.FINAL_BOSS, 5)
	await _wait(3.2)
	await _shot("b_05_final_reglas", 0.1)
	for st in Catalog.FINAL_STAGES.size() - 1:
		await _playing(g)
		g.engine.time_left = 90.0
		await _shot("b_06_final_mesa%d" % (st + 1), 0.4)
		await _pairs(g, 8)
		await _shot("b_07_final_aviso%d" % (st + 2), 2.4)
	await _playing(g)
	_check(g._sphere != null, "la última mesa es la esfera")
	Session.end_fight()
	await get_tree().scene_changed
	await _wait(1.0)


func _sphere() -> void:
	var g := await _fight("boss", Catalog.FINAL_BOSS, 5, Catalog.FINAL_STAGES.size() - 1)
	while g._sphere == null or not g._sphere._touring:
		await get_tree().process_frame
	await _shot("b_10_esfera_vuelta", 2.0)
	await _playing(g)
	var sp = g._sphere
	var e: GameEngine = g.engine
	await _shot("b_11_esfera", 1.0)
	# arrastrar gira
	var yaw: float = sp._yaw
	await _drag(Vector2(320, 180), Vector2(120, 30))
	_check(sp._yaw - yaw > 0.4, "arrastrar gira la esfera")
	_check(e.attempts == 0 and e.first == -1, "arrastrar no levanta cartas")
	# también empezando sobre un personaje, donde no hay esfera a la vista
	yaw = sp._yaw
	await _drag(g.foe.get_global_rect().get_center(), Vector2(-100, 0))
	_check(yaw - sp._yaw > 0.2, "se puede arrastrar por encima de los personajes")
	await _wait(1.0)
	await _shot("b_12_esfera_girada", 0.1)
	# tocar una mesita la acerca, sin levantar nada
	var off: Vector2 = sp.get_global_transform().origin
	var t := -1
	var middle: Vector2 = sp.size / 2
	for k in sp.tables:
		var at: Vector2 = sp._project(sp._stands[k].position)
		if at != Vector2.INF and (t < 0 or at.distance_to(middle) < sp._project(sp._stands[t].position).distance_to(middle)):
			t = k
	await _click(sp._project(sp._stands[t].position) + off)
	_check(t >= 0 and sp.focused == t, "tocar una mesita la elige")
	_check(e.first == -1, "el primer toque no levanta cartas")
	await _wait(1.0)
	await _shot("b_13_mesita", 0.1)
	# tocar fuera vuelve a la esfera, aunque debajo haya otra mesita o un personaje
	var outside: Array[Vector2] = [Vector2(320, 14), g.foe.get_global_rect().get_center()]
	for other in sp.tables:
		var at: Vector2 = sp._project(sp._stands[other].position)
		if other != t and at != Vector2.INF and sp.pick(at)[0] == other:
			outside.append(at + off)
	for at in outside:
		await _click(at)
		_check(sp.focused == -1, "tocar fuera (%s) vuelve a la esfera" % at)
		await _wait(0.8)
		_check(sp._zoom == 0.0, "se ve la esfera entera")
		sp.focus(t)
		await _wait(1.0)
	_check(e.first == -1 and e.attempts == 0, "tocar fuera no levanta cartas")
	# y entonces se tocan sus cartas: cada una levanta la suya
	var a := t * 9 + 5
	await _click(sp.card_center(a) + off)
	_check(e.first == a, "tocar una carta la levanta")
	await _shot("b_14_carta", 0.4)
	# la pareja puede estar en otra mesita
	var b := -1
	for i in e.hidden_indices():
		if i / 9 != t and e.is_pair(e.cards[a], e.cards[i]):
			b = i
	if b < 0:
		b = _pair_of(e, a)
	while sp.focused != b / 9:
		sp.step(1)
		await _wait(0.7)
	await _wait(0.6)
	await _shot("b_15_otra_mesita", 0.1)
	await _click(sp.card_center(b) + off)
	_check(e.matched[a] and e.matched[b], "pareja entre dos mesitas")
	await _shot("b_16_pareja", 0.35)
	await _wait(0.8)
	# mando: las cartas y las mesitas se pueden señalar
	var spots := Gamepad.targets_in(sp, get_viewport().get_visible_rect())
	_check(spots.size() >= 11, "el mando llega a las cartas (%d)" % spots.size())
	await _pairs(g, 20)
	sp.unfocus()
	await _shot("b_17_esfera_casi", 1.4)
	await _pairs(g, 6)
	_check(e.status == GameEngine.Status.WON, "esfera limpia")
	await _shot("b_18_ganada", 0.8)
	await get_tree().scene_changed
	_check(get_tree().current_scene.scene_file_path.ends_with("art_gallery.tscn"), "al ganar vuelve a la galería")
	await _wait(1.0)
