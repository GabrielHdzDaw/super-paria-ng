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
## Ancho de esos paneles.
var _side_w := 170.0
## Consola portátil: lo que sobra por arriba y por abajo (0 en el resto).
var _rise := 0.0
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
var hud_spacer: HBoxContainer
var clock: ClockIcon
var combo_list: VBoxContainer
var jokers_grid: Control
var stats_label: Label
var rival_board: Control
var lbl_right: Label
var _board_pos := BOARD_POS
var _frame: NinePatchRect
var _rival_frame: NinePatchRect
## La mesa ya ha caído y está inclinada (entre oleadas no se mueve).
var _seated := false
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
signal rewards_done

var _flight := preload("res://src/ui/reward_flight.gd").new()
## Hay premios en marcha (_pending cobros a la vez).
var _collecting := false
var _pending := 0
## Cobro de esta jugada, aún sin salir.
var _queued := false
## Puntos que ya han salido hacia el marcador, hayan llegado o no.
var _launched_score := 0
var _hits: Array[Dictionary] = []
var _normal_family := ""
var _fever_label: Label
var _shown_score := 0
var _credited_score := 0
var _score_tween: Tween
## Partes de la pantalla que señala el tutorial del modo Run.
var _tut_clock: Control
var _tut_left: Control
var _tut_score: Control
## Rival de la mesa (modo Run, mesas normales del barrio).
var _rival_id := ""
var lbl_rival: Label
## Modo Run: tu personaje a la izquierda de la mesa y el enemigo a la derecha.
## Ponen caras según lo que pasa en la mesa (ver _react).
const FIGHTER_Y := 40.0
var me: Fighter
var foe: Fighter
var _enemy := {}


func _ready() -> void:
	_square = CardStyle.square()
	if _square:
		CARD = CardView.SQUARE_SIZE
		GAP = Vector2(4, 4)
		BOARD_MAX = Vector2(296, 284)
		# centro de la mesa en (320, 196), como en la clásica
		BOARD_POS = Vector2(320, 196) - (CARD * 4 + GAP * 3) / 2
		_side_x = Vector2(14, 482)
		_side_w = 138.0
	_rise = TableFit.rise(self)
	if _rise > 0.0:
		var side := TableFit.SIDE if Session.mode == Session.Mode.RUN else TableFit.SIDE_THIN
		_side_w = side - 10.0
		_side_x = Vector2(6, 640.0 - side + 4)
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
	Audio.set_fever(false)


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
		_rival_frame = rf
		rival_board = Control.new()
		rival_board.position = VS_POS[1 - _my_side()]
		rival_board.size = board_size
		rival_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
		table.add_child(rival_board)
	if _rise > 0.0 and Session.mode == Session.Mode.VERSUS:
		_fit_versus()
	Parallax.register(table, 1.35)

	# HUD
	var hud := HBoxContainer.new()
	hud.position = Vector2(20, 6 - _rise)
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
	hud_spacer = HBoxContainer.new()
	hud_spacer.custom_minimum_size = Vector2(220, 0)
	hud_spacer.alignment = BoxContainer.ALIGNMENT_END
	hud_spacer.add_theme_constant_override("separation", 4)
	hud.add_child(hud_spacer)


	# columna izquierda: comodines (Run) o estadísticas
	if Session.mode == Session.Mode.RUN:
		_rival_id = Session.run.current_rival()
	var left := VBoxContainer.new()
	left.position = Vector2(_side_x.x, 60 - _rise * 0.7)
	if Session.mode == Session.Mode.RUN:
		_build_fighters()
		left.position = Vector2(0, me.position.y + me.size.y + 4)
	left.size = Vector2(140, 260)
	left.add_theme_constant_override("separation", 6)
	_impact.mount(self, left, 1.0)
	_tut_left = left
	Parallax.register(left, 5.0)
	if Session.mode == Session.Mode.RUN:
		jokers_grid = _build_jokers()
		left.add_child(jokers_grid)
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
		hud_spacer.get_parent().add_child(lbl_right)

	# columna derecha: el rival (si lo hay) y los combos cobrados. El
	# multiplicador ya no tiene contador fijo: sale junto al nombre del combo.
	var right := VBoxContainer.new()
	right.position = Vector2(_side_x.y, foe.position.y + foe.size.y + 2 if foe else 56.0 - _rise * 0.7)
	right.size = Vector2(_side_w, 270)
	right.add_theme_constant_override("separation", 4)
	_impact.mount(self, right, 1.0)
	Parallax.register(right, 5.0)
	if foe:
		right.add_child(_build_enemy_box())
	combo_list = VBoxContainer.new()
	combo_list.add_theme_constant_override("separation", 2)
	right.add_child(combo_list)
	right.visible = Session.mode != Session.Mode.VERSUS

	# puntuación que crece al cerrar combos
	var score_box := VBoxContainer.new()
	score_box.position = Vector2(_side_x.y, 284 + _rise)
	score_box.add_theme_constant_override("separation", 0)
	_impact.mount(self, score_box, 1.15)
	_tut_score = score_box
	Parallax.register(score_box, 5.0)
	score_box.add_child(UI.text("GEMAS", Palette.MINT))
	lbl_score = UI.title("0", 20, Palette.CREAM)
	score_box.add_child(lbl_score)
	if Session.mode == Session.Mode.RUN and Session.run.board_target() > 0:
		score_box.position.y -= 14
		lbl_goal = UI.text("", Palette.PARCHMENT)
		score_box.add_child(lbl_goal)
		var track := ColorRect.new()
		track.custom_minimum_size = Vector2(minf(132, _side_w), 5)
		track.color = Palette.STONE.darkened(0.55)
		score_box.add_child(track)
		_pending_bar = ColorRect.new()
		_pending_bar.color = Palette.GOLD
		track.add_child(_pending_bar)
		_bank_bar = ColorRect.new()
		_bank_bar.color = Palette.MINT
		track.add_child(_bank_bar)
		_items = HBoxContainer.new()
		_items.position = Vector2(_side_x.x, 294 + _rise)
		if Session.run.wager >= 0:
			_challenge = UI.text("", Palette.GOLD)
			_challenge.position = Vector2(_side_x.x, 277 + _rise)
			add_child(_challenge)
		add_child(_items)
	score_box.visible = Session.mode != Session.Mode.VERSUS

	if Session.mode == Session.Mode.ZEN:
		var fin := UI.button("TERMINAR", _finish_zen)
		fin.position = Vector2(540, 326 + _rise)
		add_child(fin)

	var hint: Control
	if Session.mobile:
		# en táctil no hay clic derecho: botón de pausa en la esquina
		var pb := UI.button("II  PAUSA", func(): if not _ending: _toggle_pause())
		pb.position = Vector2(14, 322)
		hint = pb
	else:
		hint = UI.text("START: PAUSA" if Session.handheld else "CLIC DERECHO: PAUSA", Palette.STONE)
		hint.position = Vector2(20 if _rise == 0.0 else 6, 340 + _rise)
	add_child(hint)

	fx_layer = Control.new()
	fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# capa de efectos y títulos: siempre por encima de las cartas (que suben a
	# z 1 al pasar el ratón) y del HUD
	fx_layer.z_index = Z_FX
	add_child(fx_layer)
	fx_layer.add_child(_impact)
	fx_layer.add_child(_flight)
	_flight.credited.connect(_credit_gem)
	_fever_label = UI.title("", 20, Palette.GOLD)
	_fever_label.position = Vector2(12, 35 - _rise)
	_fever_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(_fever_label)

	flash = ColorRect.new()
	flash.color = Color(Palette.CREAM, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.z_index = Z_FLASH
	add_child(flash)
	if Session.mode == Session.Mode.RUN:
		UI.display_3d(self, jokers_grid.get_children())
	for panel in [hud, left, right, score_box, hint]:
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
	var spot := _slot(i) + CARD / 2
	if is_instance_valid(_table_3d):
		spot = _table_3d.project(spot)
	return fx_layer.get_global_transform().affine_inverse() * (board.get_global_transform() * spot)


## Desde dónde cae la mesa al empezar: por encima de la pantalla.
const DROP_HEIGHT := 400.0
const DROP_HANDHELD := 520.0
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
	var edge := 10.0
	if _rise > 0.0:
		k = TableFit.scale(sz, 640.0 - 2.0 * (TableFit.SIDE if Session.mode == Session.Mode.RUN else TableFit.SIDE_THIN), _rise)
		center = Vector2(320, TableFit.middle(_rise))
		edge = 10.0 * k
	board.size = sz
	board.scale = Vector2(k, k)
	board.set_meta("base_scale", board.scale)
	board.pivot_offset = sz / 2  # se escala desde el centro
	_board_pos = (center - sz / 2).round()
	board.position = _board_pos
	_frame.position = (center - sz * k / 2).round() - Vector2(edge, edge)
	_frame.size = (sz * k).round() + Vector2(edge, edge) * 2


## Las dos mesas del duelo, a media pantalla cada una.
func _fit_versus() -> void:
	var sz := board.size
	var k := TableFit.scale(sz, 312.0, _rise)
	for pair in [[board, _frame, _my_side()], [rival_board, _rival_frame, 1 - _my_side()]]:
		var mid := Vector2(162 if pair[2] == 0 else 478, TableFit.middle(_rise))
		var b: Control = pair[0]
		b.pivot_offset = sz / 2
		b.scale = Vector2(k, k)
		b.set_meta("base_scale", b.scale)
		b.position = (mid - sz / 2).round()
		var f: Control = pair[1]
		f.position = (mid - (sz + TableFit.RAIL) * k / 2).round()
		f.size = ((sz + TableFit.RAIL) * k).round()
	_board_pos = board.position


# --- Mesa --------------------------------------------------------------------

func _new_board() -> void:
	_set_fever(false)
	_ending = false
	_seated = false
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
			engine.fever = Session.zen.get("fever", false)
		Session.Mode.RUN:
			engine = Session.run.start_board()
	if Session.mode != Session.Mode.RUN:
		preview_time = GameEngine.base_preview(engine.cards.size())
	engine.event.connect(_on_event)
	if engine.fever:
		_set_fever(true)
	_apply_stage()
	_refresh_items()
	_layout_board()
	if Session.mode == Session.Mode.VERSUS:
		_build_rival_board()
	_spawn_views()
	_refresh_hud()
	_reset_combo_ui()
	_shown_score = _target_score()
	_credited_score = _shown_score
	_launched_score = _shown_score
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
		_table_3d.tilt = 1.0 if _seated else 0.0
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
	for c in get_children():
		if c != fx_layer and not c.is_ancestor_of(_sphere):
			_let_through(c)


## Con la esfera, arrastrar por encima del HUD o de los personajes también la
## gira. Los botones, los comodines y las reglas siguen respondiendo.
func _let_through(n: Node) -> void:
	if n is Container or n is Fighter or (n is Label and n != lbl_stage):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_let_through(c)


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


## La mesa cae desde arriba, golpea y se inclina hasta verse como sentado delante.
func _drop_table() -> void:
	var falling: Array[Control] = [board, _frame]
	var cards: Array[CardView] = views.duplicate()
	if rival_board:
		falling.append_array([rival_board, _rival_frame])
		cards.append_array(rival_views)
	for v in cards:
		v.visible = false
	var rest: Array[float] = []
	for c in falling:
		rest.append(c.position.y)
		c.position.y -= DROP_HANDHELD if _rise > 0.0 else DROP_HEIGHT
	# espera a que se abra la cortinilla para que se vea la caída entera
	await get_tree().create_timer(0.45 if Scenes.is_busy() else 0.1, false).timeout
	Audio.play_sfx("woosh", -8.0, 0.7)
	var fall := create_tween().set_parallel()
	for i in falling.size():
		fall.tween_property(falling[i], "position:y", rest[i], 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall.finished
	Audio.play_sfx("boom", -5.0, 1.25)
	_impact.slam()
	_dust()
	for up in [7.0, 2.0]:
		var hop := create_tween().set_parallel()
		for i in falling.size():
			hop.tween_property(falling[i], "position:y", rest[i] - up, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			hop.tween_property(falling[i], "position:y", rest[i], 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.06)
		await hop.finished
	_seated = true
	var tables := [_table_3d, _rival_3d].filter(func(t): return is_instance_valid(t))
	if not tables.is_empty():
		await get_tree().create_timer(0.12, false).timeout
		var lean := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		for t in tables:
			lean.tween_property(t, "tilt", 1.0, 0.45)
		await lean.finished
	for v in cards:
		v.visible = true


## Polvo que levanta la mesa por los bordes al golpear.
func _dust() -> void:
	for area in [_frame, _rival_frame]:
		if area == null:
			continue
		var r := Rect2(area.position, area.size)
		for i in 7:
			var x := lerpf(r.position.x, r.end.x, i / 6.0)
			UI.burst(fx_layer, Vector2(x, r.end.y), [Palette.PARCHMENT, Palette.STONE, Palette.INK], 7)
		for x in [r.position.x, r.end.x]:
			for k in [0.35, 0.7]:
				UI.burst(fx_layer, Vector2(x, lerpf(r.position.y, r.end.y, k)), [Palette.PARCHMENT, Palette.STONE, Palette.INK], 5)


func _deal() -> void:
	if not _sphere:
		await _drop_table()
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
		if i < rival_views.size():
			var rv := rival_views[i]
			rv.position = v.position
			var rtw := rv.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			rtw.tween_interval(i * DEAL_DELAY)
			rtw.tween_property(rv, "position", _slot(i), 0.35)
	await get_tree().create_timer(views.size() * DEAL_DELAY + 0.4, false).timeout
	await _preview_wave()
	engine.start()
	clock.running = engine.timed
	tick_timer.start()
	_refresh_hud()
	if Session.autoplay:
		_autoplay()


func _on_card_pressed(i: int) -> void:
	if Session.autoplay:
		return
	engine.flip(i)


## Galería dev: encuentra todas las parejas seguidas (combo máximo). Al
## limpiar la mesa, Zen reparte otra y esto vuelve a empezar.
func _autoplay() -> void:
	var e := engine
	while is_inside_tree() and e == engine and e.status == GameEngine.Status.PLAYING:
		if e.locked or _collecting:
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

func _set_fever(active: bool) -> void:
	Audio.set_fever(active)
	_fever_label.text = tr("FIEBRE") + " ×2" if active else ""
	if active:
		_normal_family = bg.family
		bg.set_preset("fever", false)
		UI.bump(_fever_label)
	elif _normal_family != "":
		bg.set_preset(_normal_family, false)
		_normal_family = ""


## Las gemas vuelan sin parar el juego: el reloj corre y se puede seguir
## levantando cartas. Solo el cambio de mesa y el final esperan a que lleguen.
func _queue_rewards() -> void:
	if _queued:
		return
	_queued = true
	_pending += 1
	_collecting = true
	# Los modificadores pueden generar gemas o resolver otra pareja en la misma jugada.
	_collect_rewards.call_deferred()


func _destination(label: Label) -> Vector2:
	return fx_layer.get_global_transform().affine_inverse() * (label.get_global_transform() * Vector2(-5, label.size.y / 2))


func _collect_rewards() -> void:
	_queued = false
	var hits := _hits.duplicate()
	_hits.clear()
	var hit: Dictionary = {}
	for h in hits:
		if h.combo > hit.get("combo", 0):
			hit = h
	var origin: Vector2 = hit.get("mid", SCREEN_CENTER)
	var level := mini(8, hit.get("combo", 1))
	var finale: bool = level >= 8 or hit.get("fever", false)
	var intensity := 1.0 - clampf(float(hit.get("left", 0)) / maxf(1, engine.built_pairs), 0, 1)
	var hold := 0.32 + 0.006 * level * level
	if finale:
		hold = 0.80 + 0.43 * intensity
		_charge(origin, hold, intensity, hits)
	var points := _target_score() - _launched_score
	_launched_score += maxi(0, points)
	if _score_tween:
		_score_tween.kill()
	var target := lbl_score
	if Session.mode == Session.Mode.VERSUS:
		target = lbl_left if _my_side() == 0 else lbl_right
	_flight.begin(hold)
	_flight.launch(origin, _destination(target), points, 8 if finale else level)
	if not hit.is_empty() and not finale:
		_update_combo_ui(hit.combo, origin)
	await get_tree().create_timer(hold, false).timeout
	for h in hits:
		# si la mesa se ha recolocado, _sync ya ha marcado cada carta en su sitio
		if h.moved == _rearranged_at:
			for v in h.views:
				if is_instance_valid(v):
					v.matched = true
		var amount := 5 + level * 2 + (int(34 * intensity) if finale else 0)
		UI.burst(fx_layer, h.mid, [Palette.MINT, Palette.GOLD, Palette.CYAN], amount)
	if finale:
		_update_combo_ui(hit.combo, origin, hit.fever and hit.combo < 8)
		# mientras tanto la racha ha podido romperse o empezar de nuevo
		_impact.chain = mini(_impact.chain, engine.combo)
	# La cola puede estar vacía si un modificador anuló la recompensa.
	if _flight.is_processing():
		await _flight.arrived
	_pending -= 1
	if _pending > 0:
		return
	_collecting = false
	if _target_score() != _credited_score:
		_update_score()
	_refresh_hud()
	_refresh_goal()
	rewards_done.emit()


## Devuelve la mesa a su sitio si el acercamiento sigue en marcha.
func _end_zoom() -> void:
	if _zoom_back.is_valid():
		_zoom.kill()
		_zoom_back.call()


var _zoom: Tween
var _zoom_back := Callable()


func _charge(mid: Vector2, hold: float, intensity: float, hits: Array) -> void:
	var gain := Session.fx("shake")
	for h in hits:
		if h.combo < 2:
			continue
		for v: CardView in h.views:
			var initial := v.rotation
			var shake := v.create_tween()
			shake.tween_method(func(t: float):
				v.rotation = initial + sin(t * 85.0) * t * gain * 0.085 * ComboImpact.SHAKE_GAIN, 0.0, 1.0, hold)
			shake.tween_property(v, "rotation", initial, 0.04)
	if _zoom_back.is_valid():
		return  # otra pareja en plena carga: sigue el mismo acercamiento
	var surface := _surface()
	var old_scale := surface.scale
	var old_pivot := surface.pivot_offset
	var old_pos := surface.position
	var focus := surface.get_global_transform().affine_inverse() * (fx_layer.get_global_transform() * mid)
	surface.pivot_offset = focus
	surface.position += (old_pivot - focus) * (Vector2.ONE - old_scale)
	_zoom_back = func():
		_zoom_back = Callable()
		surface.scale = old_scale
		surface.pivot_offset = old_pivot
		surface.position = old_pos
	var zoom := create_tween()
	_zoom = zoom
	zoom.tween_property(surface, "scale", old_scale * (1.0 + gain * (0.09 + 0.1 * intensity)), hold).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	zoom.tween_property(surface, "scale", old_scale, 0.17).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	zoom.tween_callback(_zoom_back)


func _on_event(type: String, d: Dictionary) -> void:
	_react(type, d)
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
		if type in ["note", "miss"]:
			_refresh_hud()
	match type:
		"flip":
			Audio.play_sfx("flip", -4.0)
			views[d["index"]].flip(true)
			if Session.mode == Session.Mode.VERSUS:
				Net.send({"t": "flip", "i": d["index"]})
		"fever":
			_set_fever(d.active)
		"fever_saved":
			UI.float_text(fx_layer, tr("¡FIEBRE SALVADA!"), SCREEN_CENTER, Palette.GOLD)
		"called":
			# el Sabueso enseña la carta cuya pareja hay que encontrar
			views[d["index"]].highlight = CALLED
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
				_end_zoom()
				UI.shake(_surface(), 7.0, 0.4)
				_flash(Palette.RED, 0.35)
			if d["broken"] >= 2:
				Audio.play_sfx("scratch", -2.0)
				_reset_combo_ui()
			elif d["broken"] > 0:
				_reset_combo_ui()
			get_tree().create_timer(miss_show, false).timeout.connect(engine.hide_miss)
		"miss_hidden":
			if _target_score() != _credited_score:
				_update_score()
			if Session.mode == Session.Mode.VERSUS:
				Net.send({"t": "hide", "a": d["a"], "b": d["b"]})
			Audio.play_sfx("flip", -6.0)
			if not d["keep"]:
				views[d["a"]].flip(false)
			views[d["b"]].flip(false)
			views[d["a"]].seen_mark = _photo()
			views[d["b"]].seen_mark = _photo()
		"bonus":
			_update_score.call_deferred()
			UI.float_text(fx_layer, "+%d %s" % [GameUnits.amount(d["score"]), tr(Catalog.JOKERS.get(d.source, {}).get("name", d.source)).to_upper()], Vector2(535, 170), Palette.ORCHID)
		"combo_banked":
			_add_banked(d)
			if d.get("score", 0) > 0:
				Tutorial.step("combo", _tut_score)
			Progress.add("combos_closed")
			_update_score.call_deferred()
		"single":
			_update_score.call_deferred()
		"combo_capped":
			_reset_combo_ui()
		"combo_protected":
			UI.float_text(fx_layer, tr("COMBO SAVED!"), Vector2(535, 120), Palette.MINT)
			Audio.play_sfx("woah", -4.0)
		"tick", "time_changed":
			_refresh_hud()
			if type == "time_changed" and d["source"] != "pair":
				var col := Palette.MINT if d["delta"] > 0 else Palette.RED
				UI.float_text(fx_layer, ("+" if d.delta > 0 else "") + GameUnits.seconds(d.delta) + "s", Vector2(330, 40), col)
			elif type == "time_changed":
				UI.float_text(fx_layer, "+" + GameUnits.seconds(d.delta) + "s", Vector2(392, 30), Palette.MINT, 20)
		"chips":
			if d.chips > 0 and Session.mode == Session.Mode.RUN:
				_queue_rewards()
			else:
				_refresh_hud()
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
			if not _hits.is_empty():
				_hits.back().combo = d.combo
			else:
				_update_combo_ui(d["combo"])
			Progress.record_max("max_combo", d["combo"])
			UI.float_text(fx_layer, "+1 COMBO", Vector2(535, 150), Palette.STONE)
		"wave":
			tick_timer.stop()  # la espera a las gemas no gasta tiempo
			clock.running = false
			if _collecting:
				await rewards_done
			_on_wave(d)
		"won":
			tick_timer.stop()  # la espera a las gemas no gasta tiempo
			clock.running = false
			if _collecting:
				await rewards_done
			_end(true)
		"lost":
			tick_timer.stop()  # la espera a las gemas no gasta tiempo
			clock.running = false
			if _collecting:
				await rewards_done
			_end(false)


func _on_match(d: Dictionary) -> void:
	var a: int = d["a"]
	var b: int = d["b"]
	var combo: int = d["combo"]
	_queue_rewards()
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
	_hits.append({"a": a, "b": b, "mid": mid, "combo": combo, "left": d.left, "fever": d.fever, "views": [views[a], views[b]], "moved": _rearranged_at})
	_refresh_hud()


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


func _credit_gem(value: int, index: int) -> void:
	_credited_score += value
	_shown_score = _credited_score
	lbl_score.text = str(_shown_score)
	_refresh_goal(_shown_score)
	Audio.play_sfx("score", -10.0, 1.0 + index * 0.06)


func _target_score() -> int:
	var base := engine.wallet + engine.chips_earned if Session.mode == Session.Mode.RUN else 0
	return GameUnits.amount(base + engine.live_score())


## Mesa / mínimo, en verde cuando ya llegas.
func _refresh_goal(displayed := -1) -> void:
	if (_collecting and displayed < 0) or lbl_goal == null or engine == null or Session.run == null:
		return
	var target := GameUnits.amount(Session.run.board_target())
	var total := displayed if displayed >= 0 else _target_score()
	var have := mini(total, GameUnits.amount(engine.wallet + engine.chips_earned + engine.combo_score()))
	var pending := total - have
	_pending_bar.size = Vector2(132 * minf(1, float(have + pending) / target), 5)
	_bank_bar.size = Vector2(132 * minf(1, float(have) / target), 5)
	lbl_goal.text = tr("META %d") % target
	lbl_goal.add_theme_color_override("font_color", Palette.MINT if have + pending >= target else Palette.PARCHMENT)


## La puntuación sube contando, más deprisa cuanto mayor es el salto.
func _update_score() -> void:
	if _collecting:
		return
	_refresh_goal()
	var to := _target_score()
	_credited_score = to
	if _score_tween:
		_score_tween.kill()
	_score_tween = create_tween()
	_score_tween.tween_method(func(x: float):
		_shown_score = int(x)
		lbl_score.text = str(_shown_score), float(_shown_score), float(to), 0.14).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	UI.bump(lbl_score)
	lbl_score.label_settings.font_color = Palette.GOLD
	_score_tween.tween_callback(func(): lbl_score.label_settings.font_color = Palette.CREAM)


# --- Rival ---------------------------------------------------------------------

func _rival_color() -> Color:
	return Rival.ROSTER[_rival_id]["color"] if _rival_id != "" else Palette.CYAN


## Los dos personajes, sentados a los lados de la mesa.
func _build_fighters() -> void:
	_enemy = Cast.of(Session.run.table_enemy())
	me = Fighter.seat(Avatar.current(), false)
	foe = Fighter.seat(_enemy["spec"], true)
	# centrados en el hueco que deja la mesa a cada lado
	var gap := 164.0 if _square else 204.0
	var top := FIGHTER_Y
	if _rise > 0.0:
		gap = 144.0
		top = FIGHTER_Y - _rise + 6.0
	me.position = Vector2(roundf((gap - me.size.x) / 2), top)
	foe.position = Vector2(roundf(640 - (gap + foe.size.x) / 2), top)
	for f: Fighter in [me, foe]:
		_impact.mount(self, f, 0.9)
		Parallax.register(f, 4.0)
		f.z_index = Z_HUD
	foe.mouse_filter = Control.MOUSE_FILTER_PASS
	InfoPopup.attach(foe, _enemy_info)
	me.mouse_filter = Control.MOUSE_FILTER_PASS
	InfoPopup.attach(me, _rules_info)


## Para fases en las que la mesa ocupa toda la pantalla.
func _set_fighters_visible(on: bool) -> void:
	for f in [me, foe]:
		if f:
			f.visible = on


func _enemy_info() -> Array:
	var out := [[tr(_enemy["name"]).to_upper(), _enemy["color"]], [tr(_enemy["style"]), Palette.GOLD]]
	if _enemy["bio"] != "":
		out.append([tr(_enemy["bio"]), Palette.CREAM])
	return out + _rules_info()


func _rules_info() -> Array:
	var out := []
	for r in Session.run.table_rules():
		out.append([r["name"] + ": " + r["text"], Palette.CYAN if r["kind"] == "district" else Palette.CREAM])
	return out


## Comodines en filas solapadas bajo tu personaje: el que señalas pasa delante.
func _build_jokers() -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ids: Array = Session.run.jokers
	var card := JokerView.view_size()
	var per_row := maxi(4 if _square else 3, ceili(ids.size() / 2.0))
	var room := 156.0 if _square else 168.0
	var middle := 82.0 if _square else 102.0
	if _rise > 0.0:
		room = TableFit.SIDE - 8.0
		middle = TableFit.SIDE / 2.0
	var step_y := 42.0 if _square else 48.0
	for i in ids.size():
		var j: String = ids[i]
		var row := i / per_row
		var n := mini(per_row, ids.size() - row * per_row)
		var step := minf(card.x + 6, (room - card.x) / maxi(1, n - 1))
		var jv := JokerView.make("joker", j).set_edition(Session.run.joker_editions.get(j, ""))
		InfoPopup.attach(jv, InfoPopup.joker_info.bind(j, Session.run.joker_editions.get(j, ""), Session.run, true))
		jv.position = Vector2(middle - (step * (n - 1) + card.x) / 2 + step * (i % per_row), row * step_y).round()
		jv.mouse_entered.connect(jv.set.bind("z_index", 1))
		jv.mouse_exited.connect(jv.set.bind("z_index", 0))
		box.add_child(jv)
	return box


## Nombre del enemigo y, debajo, lo que hace.
func _build_enemy_box() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -2)
	var who := UI.title(tr(_enemy["name"]).to_upper(), 20, _enemy["color"])
	if _rise > 0.0:
		who.autowrap_mode = TextServer.AUTOWRAP_WORD
		who.custom_minimum_size.x = _side_w
	box.add_child(who)
	if _rival_id != "":
		lbl_rival = UI.text(tr("PAREJAS SUYAS: %d") % 0, Palette.PARCHMENT)
		box.add_child(lbl_rival)
	elif _enemy["bio"] != "":
		var what := UI.text(tr(_enemy["bio"]), Palette.PARCHMENT)
		what.autowrap_mode = TextServer.AUTOWRAP_WORD
		what.custom_minimum_size = Vector2(_side_w, 0)
		box.add_child(what)
		if _is_final():
			# en vez de su frase, los jefes cuyas reglas trae la mesa que toca
			lbl_stage = what
			what.add_theme_color_override("font_color", Palette.PINK)
			what.mouse_filter = Control.MOUSE_FILTER_PASS
			InfoPopup.attach(what, func():
				return _stage_lines().map(func(l): return [tr(l[0]).to_upper() + ": " + tr(l[1]), Palette.CREAM]))
	else:
		box.add_child(UI.text(tr(_enemy["style"]), Palette.PARCHMENT))
	return box


## Gestos de los dos personajes: lo bueno para uno es malo para el otro.
func _react(type: String, d: Dictionary) -> void:
	if me == null:
		return
	match type:
		"match":
			var streak: bool = d["combo"] >= 4
			me.react("cheer" if streak else "happy", 1.6)
			foe.react("furious" if streak else "angry", 1.6)
		"miss":
			me.react("shock" if d["broken"] >= 4 else "sad", 1.6)
			foe.react("laugh", 1.6)
		"rival_match":
			foe.react("cheer", 1.6)
			me.react("angry", 1.6)
		"rival_miss":
			foe.react("sad", 1.4)
			me.react("smug", 1.4)
		"wave":
			me.react("cheer", 2.2)
			foe.react("furious", 2.6)
		"tick", "time_changed":
			var late: bool = engine.time_left <= TICK_FROM
			me.settle("worried" if late else "idle")
			foe.settle("smug" if late else "idle")
		"won", "lost":
			_settle_end(type == "won")


## Final de la mesa: se quedan celebrando o derrotados. (Limpiarla sin llegar
## al mínimo de puntos también es perder.)
func _settle_end(won: bool) -> void:
	won = won and Session.run.meets_target(engine)
	me.settle("cheer" if won else "beaten")
	foe.settle("beaten" if won else "cheer")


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


func _enemy_says(kind: String) -> void:
	var l := UI.text(tr(_enemy["name"]).to_upper() + ": \"" + tr(_enemy[kind][0]) + "\"", _enemy["color"])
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

## Antes de repartir: en la primera mesa del tutorial se explica la pantalla.
## (Rivales, jefes y mesas difíciles se explican en la pantalla de VS.)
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


const CALLED := Palette.MAGENTA


## Borde de una carta cuando no hay aviso: solo lo lleva la que enseña el Sabueso.
func _idle_highlight(v: CardView) -> Color:
	return CALLED if engine.called and engine.first >= 0 and views.find(v) == engine.first else Color(0, 0, 0, 0)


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
	_end_zoom()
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
			hud_spacer.visible = false
			stats_label.text = tr("PAREJAS  %d/%d\nINTENTOS %d\nPRECISION %d%%") % [engine.pairs, engine.built_pairs * engine.waves, engine.attempts, int(engine.accuracy() * 100)]
		Session.Mode.VERSUS:
			hud_spacer.visible = false
			_send_progress()
			_refresh_rival()
		Session.Mode.ZEN:
			lbl_left.text = tr("ZEN · MESA %d") % (Session.zen["boards"] + 1)
			hud_spacer.visible = false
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
			if _challenge:
				_challenge.text = run.bet_label()
				var met: bool = run.bet_met(engine)
				_challenge.modulate = Palette.MINT if met else (Palette.RED if run.wager in [1, 3] else Palette.GOLD)
	if engine.timed:
		var t := int(ceil(engine.time_left))
		_refresh_clock()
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


func _update_combo_ui(combo: int, mid := Vector2.ZERO, fever_hit := false) -> void:
	var lvl := mini(combo, 8)
	var center := _frame.position + _frame.size / 2
	var at := center if lvl >= 7 or mid == Vector2.ZERO else mid
	var caption := "%s x%d!" % [_combo_label(combo), combo] if combo >= 2 else ""
	if fever_hit:
		caption = tr("FIEBRE") + " ×2"
		lvl = 8
	_impact.hit(combo, at, caption, fever_hit)
	if _table_3d:
		var local := board.get_global_transform().affine_inverse() * (fx_layer.get_global_transform() * at)
		_table_3d.pulse(lvl, _table_3d.unproject(local))
	_flash(Palette.GOLD if lvl == 8 else Palette.CREAM, 0.06 + 0.045 * lvl)
	var gain := Session.fx("shake")
	if not _zoom_back.is_valid() and lvl >= 4 and lvl < 8 and gain > 0.0 and not engine.fever:
		_punch(_surface(), (0.015 + 0.0016 * lvl * lvl) * gain * ComboImpact.TRAVEL)


func _reset_combo_ui() -> void:
	_impact.reset()


func _add_banked(d: Dictionary) -> void:
	var row := UI.text("%s  +%d" % [d["name"], GameUnits.amount(d["score"])], Palette.COMBO_COLORS[mini(d["level"], 8) - 2])
	combo_list.add_child(row)
	combo_list.move_child(row, 0)
	# queue_free no quita el nodo hasta el final del fotograma: hay que sacarlo
	# del contenedor ya, o el bucle no termina nunca (cuelgue en Zen al 7.º combo)
	while combo_list.get_child_count() > (3 if foe else 6):
		var old := combo_list.get_child(combo_list.get_child_count() - 1)
		combo_list.remove_child(old)
		old.queue_free()
	UI.pop_in(row)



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
	_set_fever(false)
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
		if foe:
			_enemy_says("lose")
		var t := UI.title(tr("¡LIMPIO!") if Session.mode != Session.Mode.ZEN else tr("MESA %d") % (Session.zen["boards"] + 1), 40, Palette.GOLD, 6)
		_center_banner(t)
		await get_tree().create_timer(1.3, false).timeout
		t.queue_free()
		_after_board(true)
	else:
		Audio.stop_music()
		Audio.play_sfx("gameover")
		Platform.buzz(120)
		if foe:
			_enemy_says("win")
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
				"combos": engine.banked.duplicate(), "singles": engine.singles_score,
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
			Session.zen["fever"] = engine.fever
			_accumulate_zen()
			_new_board()
		Session.Mode.RUN:
			var run := Session.run
			var boss_fight := run.is_boss_next()
			var boss := run.current_boss()
			var ante := run.ante
			var board := run.board_in_ante
			var score_before := engine.wallet
			if Session.practice:
				Session.end_fight()
				return
			run.finish_board()
			Session.checkpoint()
			if won:
				var earned := engine.combo_score() + RoguelikeRun.BOARD_POINTS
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
	if engine.bonus_score + engine.singles_score > 0:
		points.append(["Bonus", engine.bonus_score + engine.singles_score, Palette.ORCHID])
	points.append(["Mesa superada", RoguelikeRun.BOARD_POINTS, Palette.CREAM])
	var rest := run.score - score_before - engine.combo_score() - RoguelikeRun.BOARD_POINTS
	for bonus in run.last_breakdown:
		rest -= bonus.chips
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
	pause_layer.add_child(ResumeKey.new(_toggle_pause))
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
func _refresh_clock() -> void:
	# Los modificadores y la repetición siguen avanzando por segundos enteros.
	var remaining := engine.time_left
	if not tick_timer.is_stopped() and engine.status == GameEngine.Status.PLAYING:
		var elapsed := clampf(tick_timer.wait_time - tick_timer.time_left, 0.0, 1.0)
		var rate := engine.next_clock_rate()
		remaining -= elapsed * minf(rate, remaining)
	lbl_time.text = GameUnits.seconds(maxf(remaining, 0.01) if remaining > 0 else 0.0)


func _process(delta: float) -> void:
	if engine and engine.timed and not tick_timer.is_stopped() and not tick_timer.paused:
		_refresh_clock()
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
