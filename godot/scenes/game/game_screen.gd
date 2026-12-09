extends Control
## Pantalla de partida para los tres modos. Traduce clics y segundos en
## llamadas al motor y reacciona a sus eventos con sonido y animaciones.

const CARD := Vector2(48, 64)
const GAP := Vector2(6, 5)
const BOARD_POS := Vector2(215, 56)
const DEAL_DELAY := 0.08
const MISS_SHOW := 0.6
const PEEK_TIME := 0.8

var engine: GameEngine
var views: Array[CardView] = []
var preview_time := 1.0
var miss_show := MISS_SHOW

var bg: BattleBackground
var board: Control
var fx_layer: Control
var lbl_left: Label
var lbl_time: Label
var lbl_chips: Label
var chips_box: HBoxContainer
var clock: ClockIcon
var combo_big: Label
var combo_name: Label
var combo_list: VBoxContainer
var jokers_grid: GridContainer
var stats_label: Label
var flash: ColorRect
var pause_layer: CanvasLayer
var tick_timer := Timer.new()
var _ending := false


func _ready() -> void:
	_build_ui()
	tick_timer.wait_time = 1.0
	tick_timer.timeout.connect(_on_tick)
	add_child(tick_timer)
	match Session.mode:
		Session.Mode.ARCADE:
			bg.set_preset("arcade", false)
			Audio.play_music("game")
		Session.Mode.ZEN:
			bg.set_preset("zen", false)
			Audio.play_music("zen")
		Session.Mode.RUN:
			var run := Session.run
			bg.set_preset("boss" if run.is_boss_next() else "ante%d" % run.ante, false)
			Audio.play_music("game")
			preview_time = run.preview_time()
			miss_show = run.miss_show_time()
	_new_board()


# --- Construcción de la interfaz ------------------------------------------------

func _build_ui() -> void:
	bg = BattleBackground.new()
	add_child(bg)

	# marco blanco del tablero
	var frame := NinePatchRect.new()
	frame.texture = load("res://assets/art/placeholder/ui/panel.png")
	frame.patch_margin_left = 6
	frame.patch_margin_top = 6
	frame.patch_margin_right = 6
	frame.patch_margin_bottom = 6
	var board_size := Vector2(CARD.x * 4 + GAP.x * 3, CARD.y * 4 + GAP.y * 3)
	frame.position = BOARD_POS - Vector2(10, 10)
	frame.size = board_size + Vector2(20, 20)
	# capa de la mesa: el parallax mueve la capa y el shake mueve el tablero
	var table := Control.new()
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table)
	table.add_child(frame)

	board = Control.new()
	board.position = BOARD_POS
	board.size = board_size
	table.add_child(board)
	Parallax.register(table, 3.0)

	# HUD
	var hud := HBoxContainer.new()
	hud.position = Vector2(20, 6)
	hud.size = Vector2(600, 40)
	hud.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(hud)
	Parallax.register(hud, 2.0)
	lbl_left = UI.title("", 20, Palette.CREAM)
	lbl_left.custom_minimum_size = Vector2(220, 0)
	lbl_left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud.add_child(lbl_left)
	var center := HBoxContainer.new()
	center.custom_minimum_size = Vector2(160, 0)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 6)
	hud.add_child(center)
	clock = ClockIcon.new(2)
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(clock)
	lbl_time = UI.title("", 40, Palette.GOLD, 6)
	center.add_child(lbl_time)
	chips_box = HBoxContainer.new()
	chips_box.custom_minimum_size = Vector2(220, 0)
	chips_box.alignment = BoxContainer.ALIGNMENT_END
	chips_box.add_theme_constant_override("separation", 4)
	hud.add_child(chips_box)
	var chip_icon := TextureRect.new()
	chip_icon.texture = load("res://assets/art/placeholder/icons/chip.png")
	chip_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	chip_icon.custom_minimum_size = Vector2(18, 18)
	chip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chip_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chips_box.add_child(chip_icon)
	lbl_chips = UI.title("", 20, Palette.GOLD)
	chips_box.add_child(lbl_chips)

	# columna izquierda: comodines (Run) o estadísticas
	var left := VBoxContainer.new()
	left.position = Vector2(40, 60)
	left.size = Vector2(140, 260)
	left.add_theme_constant_override("separation", 6)
	add_child(left)
	Parallax.register(left, 5.0)
	if Session.mode == Session.Mode.RUN:
		left.add_child(UI.text("COMODINES", Palette.PARCHMENT))
		jokers_grid = GridContainer.new()
		jokers_grid.columns = 2
		jokers_grid.add_theme_constant_override("h_separation", 10)
		jokers_grid.add_theme_constant_override("v_separation", 6)
		left.add_child(jokers_grid)
		for j in Session.run.jokers:
			jokers_grid.add_child(JokerView.make("joker", j))
		if Session.run.jokers.is_empty():
			left.add_child(UI.text("(NINGUNO)", Palette.STONE))
	else:
		stats_label = UI.text("", Palette.PARCHMENT)
		left.add_child(stats_label)

	# columna derecha: combo
	var right := VBoxContainer.new()
	right.position = Vector2(450, 56)
	right.size = Vector2(170, 270)
	right.add_theme_constant_override("separation", 0)
	add_child(right)
	Parallax.register(right, 5.0)
	right.add_child(UI.text("COMBO", Palette.PARCHMENT))
	combo_big = UI.title("x0", 80, Palette.STONE, 8)
	right.add_child(combo_big)
	combo_name = UI.title(" ", 20, Palette.CREAM)
	right.add_child(combo_name)
	combo_list = VBoxContainer.new()
	combo_list.add_theme_constant_override("separation", 2)
	right.add_child(combo_list)

	if Session.mode == Session.Mode.ZEN:
		var fin := UI.button("TERMINAR", _finish_zen)
		fin.position = Vector2(540, 326)
		add_child(fin)

	var hint := UI.text("CLIC DERECHO: PAUSA", Palette.STONE)
	hint.position = Vector2(20, 340)
	add_child(hint)

	fx_layer = Control.new()
	fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)

	flash = ColorRect.new()
	flash.color = Color(Palette.CREAM, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)


func _slot(i: int) -> Vector2:
	return Vector2(i % 4, i / 4) * (CARD + GAP)


# --- Mesa --------------------------------------------------------------------

func _new_board() -> void:
	for v in views:
		v.queue_free()
	views.clear()
	board.modulate = Color.WHITE
	board.position = BOARD_POS
	match Session.mode:
		Session.Mode.ARCADE:
			engine = GameEngine.new({"time": Session.ARCADE_TIME})
		Session.Mode.ZEN:
			var seed_value: int = (Session.zen["seed"] + Session.zen["boards"] * 7919) & 0xFFFFFFFF
			engine = GameEngine.new({"timed": false, "seed": seed_value})
		Session.Mode.RUN:
			engine = Session.run.start_board()
	engine.event.connect(_on_event)
	for i in engine.cards.size():
		var v := CardView.from_data(engine.cards[i], false)
		v.hide_suit = engine.hide_suits
		v.position = Vector2(board.size.x / 2 - CARD.x / 2, 340)
		v.pressed.connect(_on_card_pressed.bind(i))
		board.add_child(v)
		views.append(v)
	_refresh_hud()
	_reset_combo_ui()
	_deal()


func _deal() -> void:
	if Session.mode == Session.Mode.RUN and Session.run.is_boss_next():
		await _boss_intro()
	for i in views.size():
		var v := views[i]
		var tw := v.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(i * DEAL_DELAY)
		tw.tween_callback(Audio.play_sfx.bind("flip", -8.0, randf_range(0.9, 1.1)))
		tw.tween_property(v, "position", _slot(i), 0.35)
	await get_tree().create_timer(views.size() * DEAL_DELAY + 0.4, false).timeout
	if preview_time > 0.0:
		Audio.play_sfx("flip")
		for v in views:
			v.flip(true)
		await get_tree().create_timer(preview_time, false).timeout
		Audio.play_sfx("flip")
		for v in views:
			v.flip(false)
	await get_tree().create_timer(0.5, false).timeout
	engine.start()
	clock.running = engine.timed
	tick_timer.start()
	_refresh_hud()


func _boss_intro() -> void:
	var boss := Session.run.current_boss()
	var data: Dictionary = Catalog.BOSSES[boss]
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(box)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/art/placeholder/bosses/%s.png" % boss)
	icon.custom_minimum_size = Vector2(60, 52)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	var t := UI.title("JEFE: " + data["name"].to_upper(), 40, Palette.RED, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var d := UI.text(data["desc"], Palette.CREAM)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(d)
	Audio.play_sfx("woosh")
	await get_tree().process_frame
	UI.pop_in(t)
	UI.shake(box, 8.0, 0.4)
	await get_tree().create_timer(1.8, false).timeout
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 0.0, 0.25)
	tw.tween_callback(box.queue_free)


func _on_card_pressed(i: int) -> void:
	engine.flip(i)


func _on_tick() -> void:
	engine.tick()


# --- Eventos del motor ----------------------------------------------------------

func _on_event(type: String, d: Dictionary) -> void:
	match type:
		"flip":
			Audio.play_sfx("flip", -4.0)
			views[d["index"]].flip(true)
		"match":
			_on_match(d)
		"miss":
			if d["broken"] >= 2:
				Audio.play_sfx("scratch", -2.0)
				_reset_combo_ui()
			elif d["broken"] > 0:
				_reset_combo_ui()
			get_tree().create_timer(miss_show, false).timeout.connect(engine.hide_miss)
		"miss_hidden":
			Audio.play_sfx("flip", -6.0)
			views[d["a"]].flip(false)
			views[d["b"]].flip(false)
			views[d["a"]].seen_mark = _photo()
			views[d["b"]].seen_mark = _photo()
		"bonus":
			UI.float_text(fx_layer, "+%d %s" % [d["score"], d["source"].to_upper()], Vector2(535, 170), Palette.ORCHID)
		"combo_banked":
			_add_banked(d)
			Progress.add("combos_closed")
		"combo_protected":
			UI.float_text(fx_layer, "COMBO SAVED!", Vector2(535, 120), Palette.MINT)
			Audio.play_sfx("woah", -4.0)
		"tick", "time_changed":
			_refresh_hud()
			if type == "time_changed" and d["source"] != "pair":
				var col := Palette.MINT if d["delta"] > 0 else Palette.RED
				UI.float_text(fx_layer, "%+ds" % int(d["delta"]), Vector2(330, 40), col)
			elif type == "time_changed":
				UI.float_text(fx_layer, "+%ds" % int(d["delta"]), Vector2(372, 30), Palette.MINT, 20)
		"chips":
			_refresh_hud()
			UI.float_text(fx_layer, "+%d" % d["chips"], chips_box.global_position + Vector2(chips_box.size.x - 10, 20), Palette.GOLD)
		"swap":
			_on_swap(d["a"], d["b"])
		"peek":
			_on_peek(d["indices"])
		"rearrange":
			_on_rearrange()
		"freeze":
			UI.float_text(fx_layer, "CONGELADO %ds" % d["seconds"], Vector2(330, 40), Palette.SKY)
			lbl_time.label_settings.font_color = Palette.SKY
			Audio.play_sfx("woosh", -4.0, 1.5)
		"combo_boost":
			_update_combo_ui(d["combo"])
			Progress.record_max("max_combo", d["combo"])
			UI.float_text(fx_layer, "+1 COMBO", Vector2(535, 150), Palette.STONE)
		"won":
			_end(true)
		"lost":
			_end(false)


func _on_match(d: Dictionary) -> void:
	var a: int = d["a"]
	var b: int = d["b"]
	var combo: int = d["combo"]
	Progress.record_max("max_combo", combo)
	if engine.cards[a].special == "gold" or engine.cards[b].special == "gold":
		Progress.add("gold_matched")
	Audio.play_sfx("match", -2.0, 1.0 + 0.05 * mini(combo, 8))
	# destello blanco de 50 ms + rumble + partículas
	flash.color.a = 0.55
	create_tween().tween_property(flash, "color:a", 0.0, 0.12).set_delay(0.05)
	UI.shake(board, 3.0 + combo, 0.25)
	var mid := board.global_position + (_slot(a) + _slot(b)) / 2 + CARD / 2
	UI.burst(fx_layer, board.global_position + _slot(a) + CARD / 2)
	UI.burst(fx_layer, board.global_position + _slot(b) + CARD / 2)
	get_tree().create_timer(0.2, false).timeout.connect(func():
		views[a].matched = true
		views[b].matched = true)
	if combo >= 2:
		var lvl := mini(combo, 8)
		Audio.play_combo_voice(lvl)
		var col: Color = Palette.COMBO_COLORS[lvl - 2]
		UI.float_text(fx_layer, _combo_label(combo) + "!", mid, col, 40)
	_update_combo_ui(combo)
	_refresh_hud()


func _on_swap(a: int, b: int) -> void:
	views[a].highlight = Palette.RED
	views[b].highlight = Palette.RED
	Audio.play_sfx("woosh", -6.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(views[a], "position", _slot(b), 0.3)
	tw.tween_property(views[b], "position", _slot(a), 0.3)
	tw.chain().tween_callback(func():
		views[a].position = _slot(a)
		views[b].position = _slot(b)
		_sync(a)
		_sync(b))
	tw.chain().tween_interval(0.6)
	tw.chain().tween_callback(func():
		views[a].highlight = Color(0, 0, 0, 0)
		views[b].highlight = Color(0, 0, 0, 0))


func _on_peek(indices: Array) -> void:
	for i in indices:
		views[i].highlight = Palette.CYAN
		views[i].flip(true)
	await get_tree().create_timer(PEEK_TIME, false).timeout
	for i in indices:
		views[i].highlight = Color(0, 0, 0, 0)
		if not engine.face_up[i] and not engine.matched[i]:
			views[i].flip(false)


func _on_rearrange() -> void:
	Audio.play_sfx("woosh", -4.0)
	var tw := board.create_tween()
	tw.tween_property(board, "scale:x", 0.0, 0.12)
	tw.tween_callback(func():
		for i in views.size():
			_sync(i))
	tw.tween_property(board, "scale:x", 1.0, 0.12)
	board.pivot_offset = board.size / 2


func _sync(i: int) -> void:
	var v := views[i]
	v.set_card(engine.cards[i])
	v.face_up = engine.face_up[i]
	v.matched = engine.matched[i]
	v.seen_mark = _photo() and engine.seen[i]


## Comodín legendario Photographic Memory: marca en el dorso de lo ya visto.
func _photo() -> bool:
	return Session.mode == Session.Mode.RUN and Session.run.jokers.has("photographic_memory")


func _combo_label(combo: int) -> String:
	return GameEngine.combo_name(combo if engine.uncapped else mini(combo, 8))


# --- HUD -----------------------------------------------------------------------

func _refresh_hud() -> void:
	match Session.mode:
		Session.Mode.ARCADE:
			lbl_left.text = "ARCADE"
			chips_box.visible = false
			stats_label.text = "PAREJAS  %d/8\nINTENTOS %d\nPRECISION %d%%" % [engine.pairs, engine.attempts, int(engine.accuracy() * 100)]
		Session.Mode.ZEN:
			lbl_left.text = "ZEN · MESA %d" % (Session.zen["boards"] + 1)
			chips_box.visible = false
			stats_label.text = "PAREJAS  %d\nMESAS    %d" % [Session.zen["pairs"] + engine.pairs, Session.zen["boards"]]
		Session.Mode.RUN:
			var run := Session.run
			if run.is_boss_next():
				lbl_left.text = "ANTE %d · %s" % [run.ante, Catalog.BOSSES[run.current_boss()]["name"].to_upper()]
				lbl_left.label_settings.font_color = Palette.RED
			else:
				lbl_left.text = "ANTE %d · MESA %d/2" % [run.ante, run.board_in_ante]
			lbl_chips.text = str(run.chips + engine.chips_earned)
	if engine.timed:
		var t := int(ceil(engine.time_left))
		lbl_time.text = "%d" % t
		var warn := t <= 10 and engine.status == GameEngine.Status.PLAYING and engine.freeze_ticks == 0
		clock.warning = warn
		clock.running = engine.freeze_ticks == 0 and engine.status == GameEngine.Status.PLAYING
		if engine.freeze_ticks > 0:
			lbl_time.label_settings.font_color = Palette.SKY
		else:
			lbl_time.label_settings.font_color = Palette.RED if warn else Palette.GOLD
	else:
		lbl_time.text = "ZEN"
		clock.visible = false


func _update_combo_ui(combo: int) -> void:
	combo_big.text = "x%d" % combo
	if combo >= 2:
		var lvl := mini(combo, 8)
		combo_big.label_settings.font_color = Palette.COMBO_COLORS[lvl - 2]
		combo_name.text = _combo_label(combo)
		combo_name.label_settings.font_color = Palette.COMBO_COLORS[lvl - 2]
	else:
		combo_big.label_settings.font_color = Palette.CREAM
		combo_name.text = " "
	UI.bump(combo_big)


func _reset_combo_ui() -> void:
	combo_big.text = "x0"
	combo_big.label_settings.font_color = Palette.STONE
	combo_name.text = " "


func _add_banked(d: Dictionary) -> void:
	var row := UI.text("%s  +%d" % [d["name"], d["score"]], Palette.COMBO_COLORS[mini(d["level"], 8) - 2])
	combo_list.add_child(row)
	combo_list.move_child(row, 0)
	while combo_list.get_child_count() > 6:
		combo_list.get_child(combo_list.get_child_count() - 1).queue_free()
	UI.pop_in(row)
	Audio.play_sfx("score", -8.0)


# --- Final ---------------------------------------------------------------------

func _end(won: bool) -> void:
	if _ending:
		return
	tick_timer.stop()
	clock.running = false
	clock.warning = false
	if won:
		if engine.misses == 0:
			Progress.add("flawless_boards")
		Audio.play_sfx("applause", -6.0)
		UI.burst(fx_layer, Vector2(320, 180), [Palette.GOLD, Palette.MAGENTA, Palette.CYAN], 40)
		var t := UI.title("¡LIMPIO!" if Session.mode != Session.Mode.ZEN else "MESA %d" % (Session.zen["boards"] + 1), 40, Palette.GOLD, 6)
		_center_banner(t)
		await get_tree().create_timer(1.3, false).timeout
		t.queue_free()
		_after_board(true)
	else:
		_ending = true
		Audio.stop_music()
		Audio.play_sfx("gameover")
		var t := UI.title("TIME UP!", 80, Palette.RED, 8)
		_center_banner(t)
		t.scale = Vector2(3, 3)
		t.create_tween().tween_property(t, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		UI.shake(self, 10.0, 0.4)
		var tw := board.create_tween().set_parallel()
		tw.tween_property(board, "modulate", Color(0.45, 0.42, 0.5), 0.6)
		tw.tween_property(board, "position:y", board.position.y + 8, 0.6)
		bg.set_preset("lose")
		await get_tree().create_timer(2.2, false).timeout
		_after_board(false)


func _center_banner(t: Label) -> void:
	fx_layer.add_child(t)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size = t.get_minimum_size()
	t.position = (Vector2(320, 170) - t.size / 2).round()
	t.pivot_offset = t.size / 2


func _after_board(won: bool) -> void:
	match Session.mode:
		Session.Mode.ARCADE:
			Session.show_summary({
				"kind": "arcade", "won": won,
				"time": int(floor(engine.time_left)) if won else 0,
				"combos": engine.banked.duplicate(),
				"score": engine.arcade_score() if won else engine.combo_score(),
				"pairs": engine.pairs, "accuracy": engine.accuracy(),
			})
		Session.Mode.ZEN:
			_accumulate_zen()
			_new_board()
		Session.Mode.RUN:
			var run := Session.run
			var boss_fight := run.is_boss_next()
			var boss := run.current_boss()
			var phase := run.finish_board()
			if won:
				var earned := 0
				for e in run.last_breakdown:
					earned += e["chips"]
				Progress.add("chips_total", earned)
				if boss_fight:
					Progress.add("bosses_beaten")
					Progress.add("boss_" + boss)
			if phase == RoguelikeRun.Phase.WON:
				Progress.add("runs_won")
			elif phase == RoguelikeRun.Phase.LOST:
				Progress.add("runs_lost")
			match phase:
				RoguelikeRun.Phase.PICK_JOKER, RoguelikeRun.Phase.PICK_BUFF:
					Scenes.go("res://scenes/run/picker.tscn")
				_:
					Session.show_summary({
						"kind": "run", "won": phase == RoguelikeRun.Phase.WON,
						"score": run.score, "boards": run.boards_won,
						"pairs": run.stats["pairs"], "accuracy": run.accuracy(),
						"best_combo": run.stats["best_combo"], "seed": run.seed_value,
					})


func _accumulate_zen() -> void:
	Session.zen["boards"] += 1 if engine.status == GameEngine.Status.WON else 0
	Session.zen["pairs"] += engine.pairs
	Session.zen["attempts"] += engine.attempts
	Session.zen["best_combo"] = maxi(Session.zen["best_combo"], engine.best_combo)


func _finish_zen() -> void:
	tick_timer.stop()
	_accumulate_zen()
	var z := Session.zen
	Session.show_summary({
		"kind": "zen", "boards": z["boards"], "pairs": z["pairs"],
		"accuracy": float(z["pairs"]) / z["attempts"] if z["attempts"] > 0 else 0.0,
		"best_combo": z["best_combo"],
	})


# --- Pausa ---------------------------------------------------------------------

## Clic derecho (o Esc): pausa / continuar.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _ending:
		get_viewport().set_input_as_handled()
		_toggle_pause()


func _toggle_pause() -> void:
	if pause_layer:
		pause_layer.queue_free()
		pause_layer = null
		get_tree().paused = false
		return
	get_tree().paused = true
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 50
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(Palette.INK, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(center)
	var p := UI.panel()
	center.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(140, 0)
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var t := UI.title("PAUSA", 40, Palette.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(UI.button("CONTINUAR", _toggle_pause))
	v.add_child(UI.button("MENU PRINCIPAL", func():
		get_tree().paused = false
		Session.to_menu()))
	UI.pop_in(p)
