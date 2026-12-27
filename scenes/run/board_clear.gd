extends Control
## Mesa superada: recuento de puntos y fichas ganados antes de elegir
## recompensa. Clic izquierdo acelera el recuento; al terminar, continúa.

const CHIP: Texture2D = preload("res://assets/art/placeholder/icons/chip.png")

## Datos de Session.board_result (los rellena game_screen al ganar la mesa).
var r: Dictionary
var _fast := false
var _done := false
var _points: VBoxContainer
var _coins: VBoxContainer
var _pts_total: Label
var _chip_total: Label
var _run_score: Label
var _next: Button


func _ready() -> void:
	r = Session.board_result
	add_child(BattleBackground.new("win"))
	Audio.play_music("hall")

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	Parallax.register(center, 3.0)
	var panel := UI.panel()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(380, 0)
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)

	var head := UI.text(tr("BARRIO %d · MESA %d") % [r["ante"], r["board"]], Palette.STONE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var title_text: String = tr("JEFE DERROTADO!") if r["boss"] != "" else tr("MESA SUPERADA!")
	var t := UI.title(title_text, 40, Palette.RED if r["boss"] != "" else Palette.GOLD, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if r["boss"] != "":
		var bn := UI.text(tr(Catalog.BOSSES[r["boss"]]["name"]).to_upper(), Palette.PARCHMENT)
		bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(bn)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	v.add_child(cols)
	_points = _column(cols, "PUNTOS", Palette.CYAN)
	_coins = _column(cols, "FICHAS", Palette.GOLD)

	var totals := HBoxContainer.new()
	totals.add_theme_constant_override("separation", 18)
	v.add_child(totals)
	_pts_total = _total_label(totals, Palette.CYAN, null)
	_chip_total = _total_label(totals, Palette.GOLD, CHIP)

	var sep := HSeparator.new()
	v.add_child(sep)
	var foot := HBoxContainer.new()
	v.add_child(foot)
	var rl := UI.text("PUNTUACION DE LA RUN", Palette.PARCHMENT)
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(rl)
	_run_score = UI.title("%d" % GameUnits.amount(r["score_before"]), 40, Palette.CREAM, 6)
	foot.add_child(_run_score)

	_next = UI.button("CONTINUAR", _continue)
	_next.modulate.a = 0.0
	_next.disabled = true
	v.add_child(_next)

	UI.pop_in(panel)
	Audio.play_sfx("applause", -6.0)
	await get_tree().process_frame
	UI.burst(self, Vector2(320, 70), [Palette.GOLD, Palette.CREAM, Palette.MAGENTA], 36)
	if Tutorial.active and not Tutorial.seen("board_clear"):
		await Tutorial.step_later("board_clear", cols, 0.4)
		while Tutorial.is_open():
			await Tutorial.closed
	_count()


func _column(parent: Container, label: String, color: Color) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.0
	col.custom_minimum_size = Vector2(0, 84)
	col.add_theme_constant_override("separation", 2)
	col.add_child(UI.text(label, color))
	parent.add_child(col)
	return col


func _total_label(parent: Container, color: Color, icon: Texture2D) -> Label:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_theme_constant_override("separation", 4)
	var l := UI.title("+0", 40, color, 6)
	h.add_child(l)
	if icon:
		var tr_ := TextureRect.new()
		tr_.texture = icon
		tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr_.custom_minimum_size = Vector2(16, 16)
		tr_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tr_)
		UI.display_3d(tr_, [tr_])
	parent.add_child(h)
	return l


func _row(col: VBoxContainer, label: String, value: String, color := Palette.CREAM) -> void:
	var h := HBoxContainer.new()
	var l := UI.text(label, Palette.PARCHMENT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	h.add_child(l)
	h.add_child(UI.text(value, color))
	col.add_child(h)
	UI.pop_in(h)


func _count() -> void:
	await _wait(0.45)
	var pts := 0
	for s in r["points"]:
		_row(_points, tr(s[0]).to_upper(), "+%d" % GameUnits.amount(s[1]), s[2])
		await _tick(_pts_total, pts, pts + s[1], "+%d")
		pts += s[1]
	UI.bump(_pts_total)
	Audio.play_sfx("wow", -6.0)
	await _wait(0.25)
	var ch := 0
	for s in r["chips"]:
		if s["chips"] == 0:
			_row(_coins, tr(s["label"]).to_upper(), "+1", Palette.MINT)
			continue
		_row(_coins, tr(s["label"]).to_upper(), "+%d" % GameUnits.amount(s["chips"]), Palette.GOLD)
		await _tick(_chip_total, ch, ch + s["chips"], "+%d", "deal")
		ch += s["chips"]
	UI.bump(_chip_total)
	Audio.play_sfx("match", -4.0)
	await _wait(0.25)
	await _tick(_run_score, r["score_before"], r["score_after"], "%d")
	UI.bump(_run_score)
	_done = true
	_next.disabled = false
	create_tween().tween_property(_next, "modulate:a", 1.0, 0.2)
	_next.grab_focus()


func _tick(label: Label, from: int, to: int, fmt: String, sfx := "score") -> void:
	var steps := 2 if _fast else 10
	for i in range(1, steps + 1):
		label.text = fmt % int(lerp(float(GameUnits.amount(from)), float(GameUnits.amount(to)), float(i) / steps))
		if i % 3 == 0:
			Audio.play_sfx(sfx, -14.0, 1.0 + i * 0.04)
		await get_tree().create_timer(0.03).timeout


func _wait(t: float) -> void:
	await get_tree().create_timer(0.05 if _fast else t).timeout


func _continue() -> void:
	if not _done:
		return
	_done = false
	if Session.run.phase == RoguelikeRun.Phase.WON:
		Session.finish_run(true)
	else:
		Session.continue_run()  # mapa, o elección de comodín/mejora


## Clic izquierdo: acelera el recuento; con el recuento hecho, continúa.
## Clic derecho también continúa.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if _done and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and not _next.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
			_continue()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_fast = true
