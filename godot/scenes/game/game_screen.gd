extends Control
## Pantalla de partida para los tres modos. Traduce clics y segundos en
## llamadas al motor y reacciona a sus eventos con sonido y animaciones.

## Tamaño de carta y huecos; en la modalidad ILUSTRADA las cartas son
## cuadradas y la mesa tiene más sitio (los boosts ocupan menos que los comodines).
var CARD := Vector2(48, 64)
var GAP := Vector2(6, 5)
var BOARD_POS := Vector2(215, 56)
var _square := false
## Columnas de los paneles laterales: x de la izquierda, x de la derecha.
var _side_x := Vector2(40, 450)
## Versus: dos mesas a tamaño normal, P1 (quien crea la partida) a la izquierda.
const VS_POS := [Vector2(90, 56), Vector2(340, 56)]
const DEAL_DELAY := 0.08
const MISS_SHOW := 0.6
const PEEK_TIME := 0.8

const ComboImpact := preload("res://src/ui/combo_impact.gd")
var _impact := ComboImpact.new()
var _flash_tween: Tween
var engine: GameEngine
var views: Array[CardView] = []
var preview_time := 1.0
var miss_show := MISS_SHOW

var bg: BattleBackground
const Table3D := preload("res://src/cards/table_3d.gd")
var _table_3d: Table3D
var _rival_3d: Table3D
## Última fase del jefe final: el tablero son varias mesitas en una esfera.
const SphereTable := preload("res://src/cards/sphere_table.gd")
const SPHERE_TOUR := 7.0
var _sphere: SphereTable
var _table_layer: Control
## Vista previa de la run; cada mesa del jefe final puede traer la suya.
var _run_preview := 1.0
var _run_miss_show := MISS_SHOW
var lbl_stage: Label
var board: Control
var fx_layer: Control

## Orden de dibujado: mesa (0, carta señalada 1) < HUD < efectos y títulos < destello.
const Z_HUD := 10
const Z_FX := 100
const Z_FLASH := 200
var lbl_left: Label
var lbl_time: Label
## Tic tac de los últimos segundos (ver _process).
const TICK_FROM := 10.0
var _tick_wait := 0.0
var _tock := false
var lbl_chips: Label
var chips_box: HBoxContainer
var clock: ClockIcon
var combo_list: VBoxContainer
var jokers_grid: GridContainer
var stats_label: Label
var rival_board: Control
var lbl_right: Label
var _board_pos := BOARD_POS
var _frame: NinePatchRect
## Espacio para el tablero entre los paneles laterales; si es más grande, se encoge.
var BOARD_MAX := Vector2(226, 276)
var rival_views: Array[CardView] = []
var flash: ColorRect
var pause_layer: CanvasLayer
var tick_timer := Timer.new()
var _ending := false
var lbl_score: Label
## Modalidad ilustrada: puntos de la mesa frente al mínimo para pasarla.
var lbl_goal: Label
var _pending_bar: ColorRect
var _bank_bar: ColorRect
var _items: HBoxContainer
var _challenge: Label
var _chip_origin := Vector2(320, 180)
var _shown_score := 0
var _score_tween: Tween
## Partes de la pantalla que señala el tutorial del modo Run.
var _tut_clock: Control
var _tut_left: Control
var _tut_score: Control
## Rival de la mesa (modo Run, mesas normales del barrio).
var _rival_id := ""
var _rival_box: Control
var lbl_rival: Label


func _ready() -> void:
	_square = CardStyle.square()
	if _square:
		CARD = CardView.SQUARE_SIZE
		GAP = Vector2(4, 4)
		BOARD_MAX = Vector2(296, 284)
		# centro de la mesa en (320, 196), como en la clásica
		BOARD_POS = Vector2(320, 196) - (CARD * 4 + GAP * 3) / 2
		_side_x = Vector2(14, 482)
	_build_ui()
	tick_timer.wait_time = 1.0
	tick_timer.timeout.connect(_on_tick)
	add_child(tick_timer)
	match Session.mode:
		Session.Mode.ARCADE, Session.Mode.VERSUS:
			bg.set_preset("arcade", false)
			Audio.play_music("game")
			if Session.mode == Session.Mode.VERSUS:
				Net.message.connect(_on_net)
				Net.rival_left.connect(_on_rival_left)
		Session.Mode.ZEN:
			bg.set_preset("zen", false)
			Audio.play_music("zen")
		Session.Mode.RUN:
			var run := Session.run
			bg.set_preset("boss" if run.is_boss_next() or run.is_elite_next() else "ante%d" % ((run.ante - 1) % 3 + 1), false)
			Audio.play_music("boss" if run.is_boss_next() else "run")
			preview_time = run.preview_time()
			miss_show = run.miss_show_time()
			_run_preview = preview_time
			_run_miss_show = miss_show
	_new_board()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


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
	if Session.mode == Session.Mode.VERSUS:
		_board_pos = VS_POS[_my_side()]
	frame.position = _board_pos - Vector2(10, 10)
	frame.size = board_size + Vector2(20, 20)
	_frame = frame
	frame.visible = not Session.settings.table_3d
	# capa de la mesa: el parallax mueve la capa y el shake mueve el tablero
	var table := Control.new()
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact.mount(self, table, 0.79)
	_table_layer = table
	table.add_child(frame)

	board = Control.new()
	board.position = _board_pos
	board.size = board_size
	table.add_child(board)
	if Session.mode == Session.Mode.VERSUS:
		# la mesa del rival, igual de grande, al otro lado
		var rf := frame.duplicate() as NinePatchRect
		rf.position = VS_POS[1 - _my_side()] - Vector2(10, 10)
		rf.modulate = Color(1, 0.85, 0.9)
		table.add_child(rf)
		rival_board = Control.new()
		rival_board.position = VS_POS[1 - _my_side()]
		rival_board.size = board_size
		rival_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
		table.add_child(rival_board)
	Parallax.register(table, 1.35)

	# HUD
	var hud := HBoxContainer.new()
	hud.position = Vector2(20, 6)
	hud.size = Vector2(600, 40)
	hud.alignment = BoxContainer.ALIGNMENT_CENTER
	_impact.mount(self, hud, 0.72)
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
	_tut_clock = center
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
	if Session.mode == Session.Mode.RUN:
		_rival_id = Session.run.current_rival()
	var left := VBoxContainer.new()
	left.position = Vector2(_side_x.x, 60)
	left.size = Vector2(140, 260)
	left.add_theme_constant_override("separation", 6)
	_impact.mount(self, left, 1.0)
	_tut_left = left
	Parallax.register(left, 5.0)
	if Session.mode == Session.Mode.RUN:
		left.add_child(UI.text(CardStyle.words(tr("COMODINES")), Palette.PARCHMENT))
		jokers_grid = GridContainer.new()
		jokers_grid.columns = 3 if _square else 2
		jokers_grid.add_theme_constant_override("h_separation", 4 if _square else 10)
		jokers_grid.add_theme_constant_override("v_separation", 6)
		left.add_child(jokers_grid)
		for j in Session.run.jokers:
			var jv := JokerView.make("joker", j).set_edition(Session.run.joker_editions.get(j, ""))
			InfoPopup.attach(jv, InfoPopup.joker_info.bind(j, Session.run.joker_editions.get(j, ""), Session.run, true))
			jokers_grid.add_child(jv)
		if Session.run.jokers.is_empty():
			left.add_child(UI.text("(NINGUNO)", Palette.STONE))
		var rule := Districts.rule_of(Session.run.ante)
		var rl := UI.text(tr("REGLA: ") + tr(rule[0]), Palette.CYAN)
		rl.mouse_filter = Control.MOUSE_FILTER_PASS
		InfoPopup.attach(rl, func(): return [[tr(rule[0]), Palette.CYAN], [tr(rule[1]), Palette.CREAM]])
		left.add_child(rl)
	else:
		stats_label = UI.text("", Palette.PARCHMENT)
		left.add_child(stats_label)
	if Session.mode == Session.Mode.VERSUS:
		# sin columnas: las dos mesas ocupan el centro
		left.visible = false
		lbl_right = UI.title("", 20, Palette.PINK)
		lbl_right.custom_minimum_size = Vector2(220, 0)
		lbl_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl_right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chips_box.get_parent().add_child(lbl_right)

	# columna derecha: el rival (si lo hay) y los combos cobrados. El
	# multiplicador ya no tiene contador fijo: sale junto al nombre del combo.
	var right := VBoxContainer.new()
	right.position = Vector2(_side_x.y, 56)
	right.size = Vector2(170 - (_side_x.y - 450), 270)
	right.add_theme_constant_override("separation", 4)
	_impact.mount(self, right, 1.0)
	Parallax.register(right, 5.0)
	if _rival_id != "":
		right.add_child(_build_rival_box())
	combo_list = VBoxContainer.new()
	combo_list.add_theme_constant_override("separation", 2)
	right.add_child(combo_list)
	right.visible = Session.mode != Session.Mode.VERSUS

	# puntuación que crece al cerrar combos
	var score_box := VBoxContainer.new()
	score_box.position = Vector2(_side_x.y, 284)
	score_box.add_theme_constant_override("separation", 0)
	_impact.mount(self, score_box, 1.15)
	_tut_score = score_box
	Parallax.register(score_box, 5.0)
	score_box.add_child(UI.text("PUNTOS", Palette.PARCHMENT))
	lbl_score = UI.title("0", 20, Palette.CREAM)
	score_box.add_child(lbl_score)
	if Session.mode == Session.Mode.RUN and Session.run.board_target() > 0:
		score_box.position.y -= 14
		lbl_goal = UI.text("", Palette.PARCHMENT)
		score_box.add_child(lbl_goal)
		var track := ColorRect.new()
		track.custom_minimum_size = Vector2(132, 5)
		track.color = Palette.STONE.darkened(0.55)
		score_box.add_child(track)
		_pending_bar = ColorRect.new()
		_pending_bar.color = Palette.GOLD
		track.add_child(_pending_bar)
		_bank_bar = ColorRect.new()
		_bank_bar.color = Palette.MINT
		track.add_child(_bank_bar)
		_items = HBoxContainer.new()
		_items.position = Vector2(_side_x.x, 294)
		if Session.run.wager >= 0 and Session.run.chips >= 2:
			_challenge = UI.text("", Palette.GOLD)
			_challenge.position = Vector2(_side_x.x, 273)
			add_child(_challenge)
		add_child(_items)
	score_box.visible = Session.mode != Session.Mode.VERSUS

	# jefe final: las reglas de la mesa que toca, siempre a la vista
	lbl_stage = UI.text("", Palette.PINK)
	lbl_stage.position = Vector2(20, 42)
	lbl_stage.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl_stage.visible = false
	InfoPopup.attach(lbl_stage, func():
		return _stage_lines().map(func(l): return [tr(l[0]).to_upper() + ": " + tr(l[1]), Palette.CREAM]))
	add_child(lbl_stage)

	if Session.mode == Session.Mode.ZEN:
		var fin := UI.button("TERMINAR", _finish_zen)
		fin.position = Vector2(540, 326)
		add_child(fin)

	var hint: Control
	if Session.mobile:
		# en táctil no hay clic derecho: botón de pausa en la esquina
		var pb := UI.button("II  PAUSA", func(): if not _ending: _toggle_pause())
		pb.position = Vector2(14, 322)
		hint = pb
	else:
		hint = UI.text("CLIC DERECHO: PAUSA", Palette.STONE)
		hint.position = Vector2(20, 340)
	add_child(hint)

	fx_layer = Control.new()
	fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# capa de efectos y títulos: siempre por encima de las cartas (que suben a
	# z 1 al pasar el ratón) y del HUD
	fx_layer.z_index = Z_FX
	add_child(fx_layer)
	fx_layer.add_child(_impact)

	flash = ColorRect.new()
	flash.color = Color(Palette.CREAM, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.z_index = Z_FLASH
	add_child(flash)
	if Session.mode == Session.Mode.RUN:
		UI.display_3d(self, [chip_icon] + jokers_grid.get_children())
	for panel in [hud, left, right, score_box, hint, lbl_stage]:
		panel.z_index = Z_HUD


func _slot(i: int) -> Vector2:
	var c := engine.cols if engine else 4
	return Vector2(i % c, i / c) * (CARD + GAP)


## Centro de la carta i en pantalla (el tablero puede estar encogido).
func _card_center(i: int) -> Vector2:
	if _sphere:
		var at := _sphere.card_center(i)
		if at == Vector2.INF:
			return SCREEN_CENTER
		return fx_layer.get_global_transform().affine_inverse() * (_sphere.get_global_transform() * at)
	return fx_layer.get_global_transform().affine_inverse() * (board.get_global_transform() * (_slot(i) + CARD / 2))


const SCREEN_CENTER := Vector2(320, 180)


## Lo que se agita y se apaga: el tablero o la esfera.
func _surface() -> Control:
	return _sphere if _sphere else board


## Ajusta el tablero (y su marco) al número de columnas y filas de la mesa.
func _layout_board() -> void:
	if Session.mode == Session.Mode.VERSUS or _frame == null:
		return
	var sz := Vector2(CARD.x * engine.cols + GAP.x * (engine.cols - 1), CARD.y * engine.rows + GAP.y * (engine.rows - 1))
	var k := minf(1.0, minf(BOARD_MAX.x / sz.x, BOARD_MAX.y / sz.y))
	var base := Vector2(CARD.x * 4 + GAP.x * 3, CARD.y * 4 + GAP.y * 3)
	var center := BOARD_POS + base / 2
	board.size = sz
	board.scale = Vector2(k, k)
	board.set_meta("base_scale", board.scale)
	board.pivot_offset = sz / 2  # se escala desde el centro
	_board_pos = (center - sz / 2).round()
	board.position = _board_pos
	_frame.position = (center - sz * k / 2).round() - Vector2(10, 10)
	_frame.size = (sz * k).round() + Vector2(20, 20)


# --- Mesa --------------------------------------------------------------------

func _new_board() -> void:
	_ending = false
	for v in views:
		v.queue_free()
	views.clear()
	board.modulate = Color.WHITE
	board.position = _board_pos
	match Session.mode:
		Session.Mode.ARCADE:
			var dims := Session.arcade_dims()
			engine = GameEngine.new({"time": Session.arcade_time(), "cols": dims.x, "rows": dims.y})
		Session.Mode.VERSUS:
			# misma semilla en los dos lados: la misma mesa exacta
			# mismas cartas para los dos, colocadas distinto en cada mesa
			engine = _versus_engine(_my_side())
		Session.Mode.ZEN:
			var seed_value: int = (Session.zen["seed"] + Session.zen["boards"] * 7919) & 0xFFFFFFFF
			engine = GameEngine.new({"timed": false, "seed": seed_value})
		Session.Mode.RUN:
			engine = Session.run.start_board()
	if Session.mode != Session.Mode.RUN:
		preview_time = GameEngine.base_preview(engine.cards.size())
	engine.event.connect(_on_event)
	_apply_stage()
	_refresh_items()
	_layout_board()
	if Session.mode == Session.Mode.VERSUS:
		_build_rival_board()
	_spawn_views()
	_refresh_hud()
	_reset_combo_ui()
	_shown_score = _target_score()
	lbl_score.text = str(_shown_score)
	_refresh_goal()
	_deal()


func _spawn_views() -> void:
	for i in engine.cards.size():
		var v := CardView.from_data(engine.cards[i], false)
		v.add_to_group("gamepad_first")  # con mando, se empieza en las cartas
		v.hide_suit = engine.hide_suits
		v.position = Vector2(board.size.x / 2 - CARD.x / 2, 340)
		v.pressed.connect(_on_card_pressed.bind(i))
		board.add_child(v)
		views.append(v)
	if engine.panel > 0:
		_spawn_sphere()
	elif Session.settings.table_3d:
		if is_instance_valid(_table_3d):
			_table_3d.queue_free()
		_table_3d = Table3D.new()
		_table_3d.setup(board, views)


## La esfera ocupa toda la pantalla, por detrás del HUD. Las cartas de siempre
## siguen existiendo, ocultas: guardan el estado que la esfera dibuja.
func _spawn_sphere() -> void:
	if is_instance_valid(_table_3d):
		_table_3d.queue_free()
	_table_3d = null
	board.visible = false
	_frame.visible = false
	for i in views.size():
		views[i].spatial = true
		views[i].position = _slot(i)
	_sphere = SphereTable.new()
	_table_layer.add_child(_sphere)
	_sphere.setup(views, engine.panel)
	_sphere.card_pressed.connect(_on_card_pressed)


func _is_final() -> bool:
	return Session.mode == Session.Mode.RUN and Session.run.is_final_next()


## Reglas de la mesa del jefe final que se está jugando: [[nombre, texto], ...].
func _stage_lines() -> Array:
	return Catalog.final_lines(engine.stage_rules["stage"]) if engine and engine.stage_rules.has("stage") else []


## Vista previa, duración de los fallos y aviso de reglas de la mesa actual.
func _apply_stage() -> void:
	if not _is_final():
		return
	preview_time = minf(_run_preview, engine.stage_rules.get("preview", _run_preview))
	miss_show = engine.stage_rules.get("miss_show", _run_miss_show)
	lbl_stage.visible = true
	lbl_stage.text = " + ".join(_stage_lines().map(func(l): return tr(l[0]).to_upper()))


## Antes de cada mesa del jefe final se enseñan las reglas que trae.
func _stage_intro() -> void:
	var strip := PanelContainer.new()
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(400, 0)
	box.add_theme_constant_override("separation", 2)
	strip.add_child(box)
	fx_layer.add_child(strip)
	var stage: int = engine.stage_rules["stage"]
	var head := UI.title(tr("MESA %d DE %d") % [stage + 1, Catalog.FINAL_STAGES.size()], 40, Palette.RED, 6)
	box.add_child(head)
	for l in _stage_lines():
		box.add_child(UI.title(tr(l[0]).to_upper(), 20, Palette.GOLD))
		var d := UI.text(tr(l[1]), Palette.CREAM)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(d)
	for l: Label in box.get_children():
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip.modulate.a = 0.0
	await get_tree().process_frame
	strip.position = (SCREEN_CENTER - strip.size / 2).round()
	strip.modulate.a = 1.0
	UI.pop_in(strip)
	Audio.play_sfx("woosh", -4.0, 0.8)
	_flash(Palette.RED, 0.35)
	await get_tree().create_timer(1.6 + 0.7 * _stage_lines().size(), false).timeout
	var tw := strip.create_tween()
	tw.tween_property(strip, "modulate:a", 0.0, 0.2)
	tw.tween_callback(strip.queue_free)


## Mesa limpia en un combate de varias: se va la vieja y se reparte la nueva.
func _on_wave(d: Dictionary) -> void:
	tick_timer.stop()
	clock.running = false
	var old := views.duplicate()
	views.clear()
	await get_tree().create_timer(0.9, false).timeout  # deja leer el combo
	for i in old.size():
		var v: Control = old[i]
		var tw := v.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_interval(i * 0.015)
		tw.tween_property(v, "position:y", v.position.y - 260, 0.3)
		tw.parallel().tween_property(v, "modulate:a", 0.0, 0.3)
		tw.tween_callback(v.queue_free)
	Audio.play_sfx("woosh", -4.0, 1.1)
	var boss := Session.mode == Session.Mode.RUN and Session.run.is_boss_next()
	if _is_final():
		_apply_stage()
		await get_tree().create_timer(0.3, false).timeout
		await _stage_intro()
	else:
		var t := UI.title(("%d/%d" % [d["wave"], d["waves"]]), 64, Palette.RED if boss else Palette.GOLD, 6)
		_center_banner(t)
		t.scale = Vector2(2.4, 2.4)
		var bt := t.create_tween()
		bt.tween_property(t, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bt.tween_interval(0.5)
		bt.tween_property(t, "modulate:a", 0.0, 0.25)
		bt.tween_callback(t.queue_free)
		if boss:
			UI.shake(self, 6.0, 0.3)
			_flash(Palette.RED, 0.35)
		await get_tree().create_timer(0.8, false).timeout
	_spawn_views()
	if _sphere:
		await _open_sphere()
		engine.resume_wave()
		clock.running = engine.timed
		tick_timer.start()
		_refresh_hud()
		return
	for i in views.size():
		var v := views[i]
		var tw := v.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(i * DEAL_DELAY * 0.6)
		tw.tween_callback(Audio.play_sfx.bind("flip", -10.0, randf_range(0.9, 1.1)))
		tw.tween_property(v, "position", _slot(i), 0.3)
	await get_tree().create_timer(views.size() * DEAL_DELAY * 0.6 + 0.35, false).timeout
	await _preview_wave()
	engine.resume_wave()
	clock.running = engine.timed
	tick_timer.start()
	_refresh_hud()


## Llegan las mesitas, la cámara da una vuelta con las cartas a la vista y
## empieza la fase.
func _open_sphere() -> void:
	await _sphere.arrive()
	var blind := _run_preview <= 0.5
	if not blind:
		Audio.play_sfx("flip")
		for v in views:
			v.flip(true)
	await _sphere.tour(SPHERE_TOUR * 0.5 if blind else SPHERE_TOUR + maxf(0.0, _run_preview - 1.0))
	if not blind:
		Audio.play_sfx("flip")
		for v in views:
			v.flip(false)
	_sphere.start()
	UI.float_text(fx_layer, tr("ARRASTRA PARA GIRAR"), SCREEN_CENTER, Palette.GOLD)


func _preview_wave() -> void:
	if preview_time > 0.0:
		Audio.play_sfx("flip")
		for v in views:
			v.flip(true)
		await get_tree().create_timer(preview_time, false).timeout
		Audio.play_sfx("flip")
		for v in views:
			v.flip(false)
	await get_tree().create_timer(0.5, false).timeout


func _deal() -> void:
	if Session.mode == Session.Mode.RUN and Session.run.is_boss_next():
		await _boss_intro()
	elif Session.mode == Session.Mode.RUN and Session.run.is_elite_next():
		await _boss_intro(true)
	if _rival_id != "":
		await _rival_intro()
	await _tutorial_intro()
	if _is_final():
		await _stage_intro()
	if _sphere:
		await _open_sphere()
		engine.start()
		clock.running = engine.timed
		tick_timer.start()
		_refresh_hud()
		return
	for i in views.size():
		var v := views[i]
		var tw := v.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(i * DEAL_DELAY)
		tw.tween_callback(Audio.play_sfx.bind("flip", -8.0, randf_range(0.9, 1.1)))
		tw.tween_property(v, "position", _slot(i), 0.35)
	await get_tree().create_timer(views.size() * DEAL_DELAY + 0.4, false).timeout
	await _preview_wave()
	engine.start()
	clock.running = engine.timed
	tick_timer.start()
	_refresh_hud()
	if Session.autoplay:
		_autoplay()


## Presentación del jefe. Con elite = true, la de la mesa difícil (lleva un
## efecto de jefe).
func _boss_intro(elite := false) -> void:
	var boss := Session.run.elite_extra if elite else Session.run.current_boss()
	var data: Dictionary = Catalog.BOSSES[boss]
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(box)
	var icon := TextureRect.new()
	icon.texture = load(Catalog.boss_icon(boss))
	icon.custom_minimum_size = Vector2(60, 52)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	var t := UI.title((tr("MESA DIFICIL: ") if elite else tr("JEFE: ")) + tr(data["name"]).to_upper(), 40, Palette.ORANGE if elite else Palette.RED, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var d := UI.text(tr(data["desc"]), Palette.CREAM)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(d)
	var extra := "" if elite else Session.run.current_boss_extra()
	if extra != "":
		var x := UI.text(tr("Y ADEMAS: ") + tr(Catalog.BOSSES[extra]["desc"]), Palette.PINK)
		x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(x)
	Audio.play_sfx("woosh")
	await get_tree().process_frame
	UI.pop_in(t)
	UI.shake(box, 8.0, 0.4)
	await get_tree().create_timer(1.8, false).timeout
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 0.0, 0.25)
	tw.tween_callback(box.queue_free)


func _on_card_pressed(i: int) -> void:
	if Session.autoplay:
		return
	engine.flip(i)


## Galería dev: encuentra todas las parejas seguidas (combo máximo). Al
## limpiar la mesa, Zen reparte otra y esto vuelve a empezar.
func _autoplay() -> void:
	var e := engine
	while is_inside_tree() and e == engine and e.status == GameEngine.Status.PLAYING:
		if e.locked:
			await get_tree().create_timer(0.2, false).timeout
			continue
		var hidden := e.hidden_indices()
		if hidden.size() < 2:
			break
		var a: int = hidden[0]
		var b := -1
		for x in hidden:
			if x != a and e.is_pair(e.cards[a], e.cards[x]):
				b = x
				break
		if b < 0:
			# la carta suelta no tiene pareja: prueba con otra
			var found := false
			for x in hidden:
				for y in hidden:
					if x != y and e.is_pair(e.cards[x], e.cards[y]):
						a = x
						b = y
						found = true
						break
				if found:
					break
			if not found:
				break
		await get_tree().create_timer(0.35, false).timeout
		if e != engine:
			return
		e.flip(a)
		await get_tree().create_timer(0.3, false).timeout
		if e != engine:
			return
		e.flip(b)
		# deja respirar a los textos de combo grandes
		await get_tree().create_timer(0.35 + 0.12 * e.combo, false).timeout


func _on_tick() -> void:
	engine.tick()


# --- Eventos del motor ----------------------------------------------------------

func _refresh_items() -> void:
	if not _items:
		return
	for old in _items.get_children():
		_items.remove_child(old)
		old.queue_free()
	for i in engine.tools.size():
		var id := engine.tools[i]
		var btn := UI.tool_button(id, _use_item.bind(i))
		btn.tooltip_text = btn.text + " · " + btn.tooltip_text
		btn.text = str(i + 1)
		btn.custom_minimum_size = Vector2(56, 24)
		_items.add_child(btn)

func _use_item(i: int) -> void:
	if not _ending and not engine.use_tool(i):
		Audio.play_sfx("scratch", -8.0)

func _fly_chip() -> void:
	var coin := TextureRect.new()
	coin.texture = load("res://assets/art/placeholder/icons/chip.png")
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(coin)
	coin.position = _chip_origin
	var tw := coin.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(coin, "global_position", lbl_chips.global_position, 0.38)
	tw.tween_callback(coin.queue_free)

func _on_event(type: String, d: Dictionary) -> void:
	if _sphere and type == "flip" and engine.first < 0:
		_sphere.show_held(engine.cards[d["index"]])
	elif _sphere and type in ["match", "miss_hidden"]:
		_sphere.show_held(null)
	if lbl_goal:
		if type in ["match", "miss", "combo_capped", "combo_boost", "used", "combo_banked", "blocked"]:
			_refresh_goal.call_deferred()
		if d.has("source") and engine.owned.has(d.source):
			_punch(jokers_grid.get_child(engine.owned.find(d.source)), 0.16)
		if type == "blocked":
			for jv in jokers_grid.get_children():
				jv.modulate = Palette.STONE if jv.id == engine.blocked_id else Color.WHITE
		if type == "used":
			_refresh_items()
			Audio.play_sfx("woosh", -4.0)
		if type == "chips":
			_fly_chip()
		if type in ["note", "miss"]:
			_refresh_hud()
	match type:
		"flip":
			Audio.play_sfx("flip", -4.0)
			views[d["index"]].flip(true)
			if Session.mode == Session.Mode.VERSUS:
				Net.send({"t": "flip", "i": d["index"]})
		"called":
			# el Sabueso enseña la carta cuya pareja hay que encontrar
			views[d["index"]].highlight = Palette.GOLD
			UI.float_text(fx_layer, tr("¡BUSCA SU PAREJA!"), _card_center(d["index"]) - Vector2(0, 30), Palette.GOLD)
		"match":
			if Session.mode == Session.Mode.VERSUS:
				Net.send({"t": "match", "a": d["a"], "b": d["b"]})
			_on_match(d)
		"miss":
			Tutorial.step("miss", board)
			Platform.buzz(40 if d["broken"] >= 4 else 20)
			if d["broken"] >= 4:
				# romper una racha larga duele: sacudida fuerte y destello rojo
				UI.shake(_surface(), 7.0, 0.4)
				_flash(Palette.RED, 0.35)
			if d["broken"] >= 2:
				Audio.play_sfx("scratch", -2.0)
				_reset_combo_ui()
			elif d["broken"] > 0:
				_reset_combo_ui()
			get_tree().create_timer(miss_show, false).timeout.connect(engine.hide_miss)
		"miss_hidden":
			if Session.mode == Session.Mode.VERSUS:
				Net.send({"t": "hide", "a": d["a"], "b": d["b"]})
			Audio.play_sfx("flip", -6.0)
			if not d["keep"]:
				views[d["a"]].flip(false)
			views[d["b"]].flip(false)
			views[d["a"]].seen_mark = _photo()
			views[d["b"]].seen_mark = _photo()
		"bonus":
			_update_score()
			UI.float_text(fx_layer, "+%d %s" % [d["score"], tr(Catalog.JOKERS.get(d.source, {}).get("name", d.source)).to_upper()], Vector2(535, 170), Palette.ORCHID)
		"combo_banked":
			_add_banked(d)
			if d.get("score", 0) > 0:
				Tutorial.step("combo", _tut_score)
			Progress.add("combos_closed")
			_update_score()
		"combo_capped":
			_reset_combo_ui()
		"combo_protected":
			UI.float_text(fx_layer, tr("COMBO SAVED!"), Vector2(535, 120), Palette.MINT)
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
		"rival_miss":
			var idx: Array[int] = [d["a"], d["b"]]
			_on_peek(idx, _rival_color(), 0.9)
		"rival_match":
			_on_rival_match(d)
		"rearrange":
			_on_rearrange()
		"freeze":
			UI.float_text(fx_layer, tr("CONGELADO %ds") % d["seconds"], Vector2(330, 40), Palette.SKY)
			lbl_time.label_settings.font_color = Palette.SKY
			Audio.play_sfx("woosh", -4.0, 1.5)
		"note":
			UI.float_text(fx_layer, "%s %s" % [tr(d["source"]).to_upper(), d["text"]], Vector2(535, 135), Palette.CYAN)
		"auto":
			UI.float_text(fx_layer, tr("¡RAYO!"), (_card_center(d["a"]) + _card_center(d["b"])) / 2, Palette.GOLD)
		"shield":
			UI.float_text(fx_layer, tr("ESCUDO x%d") % d["left"], Vector2(535, 135), Palette.CYAN)
		"combo_boost":
			_update_combo_ui(d["combo"])
			Progress.record_max("max_combo", d["combo"])
			UI.float_text(fx_layer, "+1 COMBO", Vector2(535, 150), Palette.STONE)
		"wave":
			_on_wave(d)
		"won":
			_end(true)
		"lost":
			_end(false)


func _on_match(d: Dictionary) -> void:
	var a: int = d["a"]
	var b: int = d["b"]
	var combo: int = d["combo"]
	_chip_origin = (_card_center(a) + _card_center(b)) * 0.5
	Progress.record_max("max_combo", combo)
	if engine.cards[a].special == "gold" or engine.cards[b].special == "gold":
		Progress.add("gold_matched")
	# el tono sube con el combo
	Audio.play_sfx("match", -2.0, 1.0 + 0.07 * mini(combo, 10))
	Tutorial.step("match", board)
	if engine.cards[a].special != "" or engine.cards[b].special != "":
		Tutorial.step("special", board)
	var mid := (_card_center(a) + _card_center(b)) / 2
	if _sphere:
		mid = _card_center(b)  # la que se acaba de tocar: la otra puede estar detrás
	for i in [a, b]:
		views[i].highlight = Color(0, 0, 0, 0)
		if not _sphere or _sphere.card_center(i) != Vector2.INF:
			UI.burst(fx_layer, _card_center(i))
	var va: CardView = views[a]
	var vb: CardView = views[b]
	get_tree().create_timer(0.2, false).timeout.connect(func():
		if is_instance_valid(va):
			va.matched = true
		if is_instance_valid(vb):
			vb.matched = true)
	_update_combo_ui(combo, mid)
	_refresh_hud()


## Congela el juego un instante para que el golpe se note (hit-stop).
func _hit_stop(seconds: float) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0


## Golpe de escala sobre un nodo (sin mover su posición, que usa el shake).
func _punch(node: Control, amount: float) -> void:
	node.pivot_offset = node.size / 2
	var base: Vector2 = node.get_meta("base_scale", Vector2.ONE)
	if node.has_meta("hit_tween"):
		var previous: Tween = node.get_meta("hit_tween")
		if previous and previous.is_valid():
			previous.kill()
	var tw := node.create_tween()
	node.set_meta("hit_tween", tw)
	tw.tween_property(node, "scale", base * (1.0 + amount), 0.05)
	tw.tween_property(node, "scale", base, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _flash(color: Color, alpha: float) -> void:
	var k := Session.fx("flashes")
	if k <= 0.0:
		return
	flash.color = Color(color, alpha * k)
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(flash, "color:a", 0.0, 0.14).set_delay(0.05)


func _target_score() -> int:
	var base := Session.run.score if Session.mode == Session.Mode.RUN else 0
	return base + engine.combo_score()


## Mesa / mínimo, en verde cuando ya llegas.
func _refresh_goal() -> void:
	if lbl_goal == null or engine == null or Session.run == null:
		return
	var target := Session.run.board_target()
	var have := engine.combo_score()
	var pending := engine.pending_score()
	_pending_bar.size = Vector2(132 * minf(1, float(have + pending) / target), 5)
	_bank_bar.size = Vector2(132 * minf(1, float(have) / target), 5)
	lbl_goal.text = tr("MESA %d / %d") % [have, target]
	lbl_goal.add_theme_color_override("font_color", Palette.MINT if have >= target else Palette.PARCHMENT)


## La puntuación sube contando, más deprisa cuanto mayor es el salto.
func _update_score() -> void:
	_refresh_goal()
	var to := _target_score()
	if _score_tween:
		_score_tween.kill()
	_score_tween = create_tween()
	_score_tween.tween_method(func(x: float):
		_shown_score = int(x)
		lbl_score.text = str(_shown_score), float(_shown_score), float(to), 0.5).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	UI.bump(lbl_score)
	lbl_score.label_settings.font_color = Palette.GOLD
	_score_tween.tween_callback(func(): lbl_score.label_settings.font_color = Palette.CREAM)


# --- Rival ---------------------------------------------------------------------

func _rival_color() -> Color:
	return Rival.ROSTER[_rival_id]["color"] if _rival_id != "" else Palette.CYAN


static func rival_portrait(id: String) -> Texture2D:
	var p := "res://assets/art/districts/rival_%s.png" % id
	return load(p) if ResourceLoader.exists(p) else null


func _build_rival_box() -> Control:
	var rd: Dictionary = Rival.ROSTER[_rival_id]
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.add_child(UI.text("RIVAL", Palette.PARCHMENT))
	var pic := TextureRect.new()
	pic.texture = rival_portrait(_rival_id)
	pic.custom_minimum_size = Vector2(48, 48)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(pic)
	box.add_child(UI.title(rd["name"], 20, rd["color"]))
	box.add_child(UI.text(tr(rd["style"]), Palette.GOLD))
	lbl_rival = UI.text(tr("PAREJAS SUYAS: %d") % 0, Palette.PARCHMENT)
	box.add_child(lbl_rival)
	InfoPopup.attach(box, func(): return [[rd["name"], rd["color"]], [tr(rd["style"]), Palette.GOLD], [tr(rd["bio"]), Palette.CREAM]])
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	_rival_box = box
	return box


## Presentación antes de repartir: «VS» con el retrato y una frase.
func _rival_intro() -> void:
	var rd: Dictionary = Rival.ROSTER[_rival_id]
	var panel := UI.panel()
	fx_layer.add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	panel.add_child(h)
	var me := Avatar.make(Avatar.current(), "portrait", 4.0 / 3.0)
	me.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(me)
	var vs := UI.title("VS", 40, rd["color"], 6)
	vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(vs)
	var pic := TextureRect.new()
	pic.texture = rival_portrait(_rival_id)
	pic.custom_minimum_size = Vector2(64, 64)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(pic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	v.add_child(UI.title(rd["name"], 20, rd["color"]))
	v.add_child(UI.text(tr(rd["style"]), Palette.GOLD))
	var hello: Array = rd["hello"]
	var line := UI.text("\"" + tr(hello[posmod(Session.run.map_row + Session.run.map_col, hello.size())]) + "\"", Palette.CREAM)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD
	line.custom_minimum_size = Vector2(220, 0)
	v.add_child(line)
	await get_tree().process_frame
	var sz := panel.get_combined_minimum_size()
	var to := Vector2(640 - sz.x - 16, 360 - sz.y - 24)
	panel.position = to + Vector2(sz.x + 40, 0)
	Audio.play_sfx("woosh", -4.0)
	var tw := panel.create_tween()
	tw.tween_property(panel, "position", to, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(2.2, false).timeout
	if is_instance_valid(panel):
		var out := panel.create_tween()
		out.tween_property(panel, "position:x", 680.0, 0.2)
		out.tween_callback(panel.queue_free)


func _on_rival_match(d: Dictionary) -> void:
	var col := _rival_color()
	Audio.play_sfx("match", -6.0, 0.8)
	for i in [d["a"], d["b"]]:
		var v: CardView = views[i]
		v.highlight = col
		v.flip(true)
	var va: CardView = views[d["a"]]
	var vb: CardView = views[d["b"]]
	get_tree().create_timer(0.5, false).timeout.connect(func():
		for v in [va, vb]:
			if is_instance_valid(v):
				v.matched = true
				v.highlight = Color(0, 0, 0, 0)
				v.modulate = Color(0.55, 0.52, 0.65))
	var mid := (_card_center(d["a"]) + _card_center(d["b"])) / 2
	UI.float_text(fx_layer, tr("¡PARA %s!") % Rival.ROSTER[_rival_id]["name"], mid, col)
	if lbl_rival:
		lbl_rival.text = tr("PAREJAS SUYAS: %d") % engine.rival_pairs
		UI.bump(lbl_rival)
	_refresh_hud()


func _rival_says(kind: String) -> void:
	var lines: Array = Rival.ROSTER[_rival_id][kind]
	var rd: Dictionary = Rival.ROSTER[_rival_id]
	var l := UI.text(rd["name"] + ": \"" + tr(lines[0]) + "\"", rd["color"])
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Palette.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(640, 12)
	l.position = Vector2(0, 236)
	l.z_index = 50
	fx_layer.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


# --- Tutorial -----------------------------------------------------------------

## Antes de repartir: en la primera mesa del tutorial se explica la pantalla;
## en jefes y mesas difíciles, lo que tienen de especial.
func _tutorial_intro() -> void:
	if Session.mode != Session.Mode.RUN or not Tutorial.active:
		return
	var run := Session.run
	if run.board_number() == 1:
		Tutorial.step("intro")
		Tutorial.step("clock", _tut_clock)
		if run.board_target() > 0:
			Tutorial.step("goal", _tut_score)
		Tutorial.step("jokers", _tut_left)
		Tutorial.step("board", _frame)
	if _rival_id != "":
		Tutorial.step("rival", _rival_box)
	if run.is_boss_next():
		Tutorial.step("boss", lbl_left)
	elif run.is_elite_next():
		Tutorial.step("elite", lbl_left)
	while Tutorial.is_open():
		await Tutorial.closed


func _on_swap(a: int, b: int) -> void:
	# las cartas pueden irse antes de acabar (mesa siguiente): se comprueba al final
	var va: CardView = views[a]
	var vb: CardView = views[b]
	va.highlight = Palette.RED
	vb.highlight = Palette.RED
	Audio.play_sfx("woosh", -6.0)
	var alive := func() -> bool:
		return is_instance_valid(va) and is_instance_valid(vb) and a < views.size() and views[a] == va and views[b] == vb
	var tw := va.create_tween().set_parallel()
	tw.tween_property(va, "position", _slot(b), 0.3)
	tw.tween_property(vb, "position", _slot(a), 0.3)
	tw.chain().tween_callback(func():
		if alive.call():
			va.position = _slot(a)
			vb.position = _slot(b)
			_sync(a)
			_sync(b))
	tw.chain().tween_interval(0.6)
	tw.chain().tween_callback(func():
		for v in [va, vb]:
			if is_instance_valid(v):
				v.highlight = _idle_highlight(v))


## Borde de una carta cuando no hay aviso: dorado en la que enseña el Sabueso.
func _idle_highlight(v: CardView) -> Color:
	return Palette.GOLD if engine.called and engine.first >= 0 and views.find(v) == engine.first else Color(0, 0, 0, 0)


func _on_peek(indices: Array, color := Palette.CYAN, seconds := PEEK_TIME) -> void:
	# si el tablero se está barajando (carta Dado), espera a que termine
	var wait := 0.26 - (Time.get_ticks_msec() - _rearranged_at) / 1000.0
	if wait > 0.0:
		await get_tree().create_timer(wait, false).timeout
	var vs: Array = []
	for i in indices:
		if i >= views.size():
			return
		vs.append(views[i])
		views[i].highlight = color
		views[i].flip(true)
	var e := engine
	await get_tree().create_timer(seconds, false).timeout
	for k in indices.size():
		var v: CardView = vs[k]
		if not is_instance_valid(v) or e != engine or not views.has(v):
			continue
		var i: int = indices[k]
		v.highlight = _idle_highlight(v)
		if not engine.face_up[i] and not engine.matched[i]:
			v.flip(false)


var _rearranged_at := -100000


func _on_rearrange() -> void:
	_rearranged_at = Time.get_ticks_msec()
	Audio.play_sfx("woosh", -4.0)
	var tw := board.create_tween()
	tw.tween_property(board, "scale:x", 0.0, 0.12)
	tw.tween_callback(func():
		for i in views.size():
			_sync(i)
			if engine.called:
				views[i].highlight = _idle_highlight(views[i]))
	tw.tween_property(board, "scale:x", board.get_meta("base_scale", Vector2.ONE).x, 0.12)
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
			stats_label.text = tr("PAREJAS  %d/%d\nINTENTOS %d\nPRECISION %d%%") % [engine.pairs, engine.built_pairs * engine.waves, engine.attempts, int(engine.accuracy() * 100)]
		Session.Mode.VERSUS:
			chips_box.visible = false
			_send_progress()
			_refresh_rival()
		Session.Mode.ZEN:
			lbl_left.text = tr("ZEN · MESA %d") % (Session.zen["boards"] + 1)
			chips_box.visible = false
			stats_label.text = tr("PAREJAS  %d\nMESAS    %d") % [Session.zen["pairs"] + engine.pairs, Session.zen["boards"]]
		Session.Mode.RUN:
			var run := Session.run
			if run.is_boss_next():
				lbl_left.text = tr("BARRIO %d · %s") % [run.ante, tr(Catalog.BOSSES[run.current_boss()]["name"]).to_upper()]
				lbl_left.label_settings.font_color = Palette.RED
			elif run.is_elite_next():
				lbl_left.text = tr("BARRIO %d · MESA DIFICIL") % run.ante
				lbl_left.label_settings.font_color = Palette.ORANGE
			else:
				lbl_left.text = tr("BARRIO %d · MESA %d") % [run.ante, run.board_in_ante]
			lbl_chips.text = str(engine.wallet + engine.chips_earned)
			if _challenge:
				_challenge.text = run.bet_label()
				var met: bool = run.bet_met(engine)
				_challenge.modulate = Palette.MINT if met else (Palette.RED if run.wager in [1, 3] else Palette.GOLD)
	if engine.timed:
		var t := int(ceil(engine.time_left))
		lbl_time.text = "%d" % t
		var warn := t <= 10 and engine.status == GameEngine.Status.PLAYING and engine.freeze_ticks == 0
		clock.warning = warn
		if lbl_goal:
			clock.modulate = Palette.RED if warn else (Palette.SKY if engine.time_scale == 0 else Color.WHITE)
			if warn:
				_punch(clock, 0.12)
		clock.running = engine.freeze_ticks == 0 and engine.status == GameEngine.Status.PLAYING
		if engine.freeze_ticks > 0:
			lbl_time.label_settings.font_color = Palette.SKY
		else:
			lbl_time.label_settings.font_color = Palette.RED if warn else Palette.GOLD
	else:
		lbl_time.text = "ZEN"
		clock.visible = false


func _update_combo_ui(combo: int, mid := Vector2.ZERO) -> void:
	var lvl := mini(combo, 8)
	var center := _frame.position + _frame.size / 2
	var at := center if lvl >= 7 or mid == Vector2.ZERO else mid
	var caption := "%s x%d!" % [_combo_label(combo), combo] if combo >= 2 else ""
	_impact.hit(combo, at, caption)
	if _table_3d:
		var local := board.get_global_transform().affine_inverse() * (fx_layer.get_global_transform() * at)
		_table_3d.pulse(combo, local)
	_flash(Palette.GOLD if lvl == 8 else Palette.CREAM, 0.06 + 0.045 * lvl)
	var gain := Session.fx("shake")
	if lvl >= 4 and gain > 0.0:
		_hit_stop(0.04 + 0.01 * lvl)
		_punch(_surface(), (0.015 + 0.0016 * lvl * lvl) * gain * ComboImpact.TRAVEL)


func _reset_combo_ui() -> void:
	_impact.reset()


func _add_banked(d: Dictionary) -> void:
	var row := UI.text("%s  +%d" % [d["name"], d["score"]], Palette.COMBO_COLORS[mini(d["level"], 8) - 2])
	combo_list.add_child(row)
	combo_list.move_child(row, 0)
	# queue_free no quita el nodo hasta el final del fotograma: hay que sacarlo
	# del contenedor ya, o el bucle no termina nunca (cuelgue en Zen al 7.º combo)
	while combo_list.get_child_count() > 6:
		var old := combo_list.get_child(combo_list.get_child_count() - 1)
		combo_list.remove_child(old)
		old.queue_free()
	UI.pop_in(row)
	Audio.play_sfx("score", -8.0)


# --- Final ---------------------------------------------------------------------

func _end(won: bool) -> void:
	if _ending:
		return
	# modalidad ilustrada: limpiar la mesa sin llegar a los puntos mínimos también pierde
	var short := won and Session.mode == Session.Mode.RUN and not Session.run.meets_target(engine)
	Progress.record_max("board_score", engine.combo_score())
	if short:
		won = false
	if won:
		Tutorial.step("won", _tut_score)
	tick_timer.stop()
	clock.running = false
	clock.warning = false
	_ending = true
	_impact.reset()
	if _sphere:
		_sphere.finish()
	if _impact.playing_finale():
		await get_tree().create_timer(1.48, false).timeout
	if won:
		if engine.misses == 0:
			Progress.add("flawless_boards")
		Audio.play_sfx("applause", -6.0)
		UI.burst(fx_layer, Vector2(320, 180), [Palette.GOLD, Palette.MAGENTA, Palette.CYAN], 40)
		if _rival_id != "":
			_rival_says("lose")
		var t := UI.title(tr("¡LIMPIO!") if Session.mode != Session.Mode.ZEN else tr("MESA %d") % (Session.zen["boards"] + 1), 40, Palette.GOLD, 6)
		_center_banner(t)
		await get_tree().create_timer(1.3, false).timeout
		t.queue_free()
		_after_board(true)
	else:
		Audio.stop_music()
		Audio.play_sfx("gameover")
		Platform.buzz(120)
		if _rival_id != "":
			_rival_says("win")
		var t := UI.title(tr("¡FALTAN PUNTOS!") if short else tr("TIME UP!"), 48 if short else 80, Palette.RED, 8)
		_center_banner(t)
		t.scale = Vector2(3, 3)
		t.create_tween().tween_property(t, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		UI.shake(self, 10.0, 0.4)
		var stage := _surface()
		var tw := stage.create_tween().set_parallel()
		tw.tween_property(stage, "modulate", Color(0.45, 0.42, 0.5), 0.6)
		if stage == board:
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
				"kind": "arcade", "won": won, "size": Session.arcade_size(),
				"time": int(floor(engine.time_left)) if won else 0,
				"combos": engine.banked.duplicate(),
				"score": engine.arcade_score() if won else engine.combo_score(),
				"pairs": engine.pairs, "accuracy": engine.accuracy(),
			})
		Session.Mode.VERSUS:
			var me: Dictionary = Session.versus["me"]
			me["pairs"] = engine.pairs
			me["score"] = engine.arcade_score() if won else engine.combo_score()
			me["time"] = int(floor(engine.time_left)) if won else 0
			me["best_combo"] = engine.best_combo
			me["won"] = won
			me["done"] = true
			Net.send({"t": "done", "pairs": me["pairs"], "score": me["score"], "time": me["time"], "won": won, "best_combo": me["best_combo"]})
			Scenes.go("res://scenes/versus/versus_result.tscn")
		Session.Mode.ZEN:
			_accumulate_zen()
			_new_board()
		Session.Mode.RUN:
			var run := Session.run
			var boss_fight := run.is_boss_next()
			var boss := run.current_boss()
			var ante := run.ante
			var board := run.board_in_ante
			var score_before := run.score
			if Session.practice:
				Session.end_fight()
				return
			run.finish_board()
			Session.checkpoint()
			if won:
				var earned := 0
				for e in run.last_breakdown:
					earned += e["chips"]
				Progress.add("chips_total", earned)
				if boss_fight:
					Progress.add("bosses_beaten")
					Progress.add("boss_" + boss)
				Session.board_result = _board_result(run, ante, board, boss if boss_fight else "", score_before)
				Scenes.go("res://scenes/run/board_clear.tscn")
				return
			Session.finish_run(false)


## Desglose de la mesa ganada para la pantalla de recuento.
func _board_result(run: RoguelikeRun, ante: int, board: int, boss: String, score_before: int) -> Dictionary:
	var points: Array = []
	for b in engine.banked:
		points.append([b["name"], b["score"], Palette.COMBO_COLORS[mini(b["level"], 8) - 2]])
	if engine.bonus_score > 0:
		points.append(["Bonus", engine.bonus_score, Palette.ORCHID])
	points.append(["Mesa superada", RoguelikeRun.BOARD_POINTS, Palette.CREAM])
	var rest := run.score - score_before - engine.combo_score() - RoguelikeRun.BOARD_POINTS
	if rest > 0:
		points.append(["Tiempo final", rest, Palette.MINT])
	return {
		"ante": ante, "board": board, "boss": boss,
		"points": points, "chips": run.last_breakdown.duplicate(true),
		"score_before": score_before, "score_after": run.score,
	}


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
	if Session.autoplay and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Session.autoplay = false
		Scenes.go("res://scenes/dev/art_gallery.tscn")
		return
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
	var daily := Session.mode == Session.Mode.RUN and Session.run.daily != ""
	v.add_child(UI.button("ABANDONAR" if daily else "MENU", func():
		get_tree().paused = false
		Session.to_menu()))
	UI.pop_in(p)


# --- Versus ----------------------------------------------------------------------

func _send_progress() -> void:
	if engine == null:
		return
	Net.send({"t": "progress", "pairs": engine.pairs, "score": engine.combo_score(), "combo": engine.combo})


func _on_net(msg: Dictionary) -> void:
	if not is_inside_tree():
		return
	var r: Dictionary = Session.versus["rival"]
	match msg.get("t", ""):
		"progress":
			var before: int = r.get("pairs", 0)
			r["pairs"] = int(msg.get("pairs", 0))
			r["score"] = int(msg.get("score", 0))
			r["combo"] = int(msg.get("combo", 0))
			if r["pairs"] > before and lbl_right:
				UI.pop_in(lbl_right if _my_side() == 0 else lbl_left)
		"flip":
			var i := int(msg.get("i", -1))
			if i >= 0 and i < rival_views.size():
				rival_views[i].flip(true)
		"match":
			for k in ["a", "b"]:
				var i := int(msg.get(k, -1))
				if i >= 0 and i < rival_views.size():
					rival_views[i].matched = true
		"hide":
			for k in ["a", "b"]:
				var i := int(msg.get(k, -1))
				if i >= 0 and i < rival_views.size():
					rival_views[i].flip(false)
		"done":
			for k in ["pairs", "score", "time", "won", "best_combo"]:
				r[k] = msg.get(k, r.get(k, 0))
			r["done"] = true
			Toast.say(tr("%s HA TERMINADO") % Net.rival_name)
	_refresh_rival()


func _on_rival_left() -> void:
	if not is_inside_tree():
		return
	Session.versus["rival"]["left"] = true
	_refresh_rival()


func _refresh_rival() -> void:
	if lbl_right == null or engine == null:
		return
	var r: Dictionary = Session.versus["rival"]
	var me_txt := "%s  %d/8" % [Net.my_name, engine.pairs]
	var rv_txt := "%s  %d/8" % [Net.rival_name if Net.rival_name != "" else tr("RIVAL"), r.get("pairs", 0)]
	if r.get("left", false):
		rv_txt += "  · " + tr("SE HA IDO")
	elif r.get("done", false):
		rv_txt += "  · " + (tr("¡LIMPIA!") if r.get("won", false) else tr("SIN TIEMPO"))
	elif r.get("combo", 0) >= 2:
		rv_txt += "  x%d" % r["combo"]
	var mine := lbl_left if _my_side() == 0 else lbl_right
	var theirs := lbl_right if _my_side() == 0 else lbl_left
	mine.text = me_txt
	theirs.text = rv_txt
	mine.label_settings.font_color = Palette.CYAN
	theirs.label_settings.font_color = Palette.PINK


func _my_side() -> int:
	return 0 if Net.is_host else 1


## Motor de la mesa de un lado: misma semilla (mismas cartas) y un orden
## propio de cada lado, así ver la mesa del rival no chiva tus parejas.
func _versus_engine(side: int) -> GameEngine:
	var seed_value: int = Session.versus["seed"]
	var e := GameEngine.new({"time": Session.ARCADE_TIME, "seed": seed_value})
	var perm: Array[int] = []
	for i in e.cards.size():
		perm.append(i)
	var rng := SeededRng.new((seed_value + 7919 * (side + 1)) & 0x7FFFFFFF)
	perm.assign(rng.shuffled(perm))
	e.rearrange(perm)
	return e


## La mesa del rival: sus cartas en su orden real; se voltean en directo.
func _build_rival_board() -> void:
	if rival_board == null:
		return
	for v in rival_views:
		v.queue_free()
	rival_views.clear()
	var re := _versus_engine(1 - _my_side())
	for i in re.cards.size():
		var v := CardView.from_data(re.cards[i], false)
		v.interactive = false
		v.tilt_enabled = false
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.position = _slot(i)
		rival_board.add_child(v)
		rival_views.append(v)
	if Session.settings.table_3d:
		if is_instance_valid(_rival_3d):
			_rival_3d.queue_free()
		_rival_3d = Table3D.new()
		_rival_3d.setup(rival_board, rival_views, true)


# --- Tic tac -----------------------------------------------------------------------

## Con el reloj en rojo suena un tic tac que acelera y sube un poco de volumen
## según se acerca a 0 (de 1 golpe/s y -18 dB a 4 golpes/s y -6 dB).
func _process(delta: float) -> void:
	if engine == null or not engine.timed or engine.status != GameEngine.Status.PLAYING \
			or engine.freeze_ticks > 0 or engine.time_left > TICK_FROM or engine.time_left <= 0.0 \
			or tick_timer.is_stopped():
		_tick_wait = 0.0
		return
	_tick_wait -= delta
	if _tick_wait > 0.0:
		return
	var k := clampf(1.0 - engine.time_left / TICK_FROM, 0.0, 1.0)  # 0 al empezar, 1 en el último segundo
	Audio.play_sfx("clock_tock" if _tock else "clock_tick", lerpf(-18.0, -6.0, k), 1.0 + 0.15 * k)
	_tock = not _tock
	_tick_wait = lerpf(0.28, 0.04, k)
