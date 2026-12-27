extends Control
## Récords: los tuyos en este dispositivo, los de tu país y los mundiales,
## para Arcade y Run.

const ROWS := 10

var _mode := "arcade"
var _scope := "local"
var _list: VBoxContainer
var _status: Label
var _mode_btns := {}
var _scope_btns := {}
var _me: Label


func _ready() -> void:
	var bg := MistBackground.new()
	add_child(bg)
	bg.show_look(5, "royal", 0.0)
	Audio.play_music("menu")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	Parallax.register(root, 3.0)

	var title := UI.title("RECORDS", 40, Palette.GOLD, 6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(640, 40)
	title.position = Vector2(0, 6)
	root.add_child(title)

	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 6)
	modes.position = Vector2(170, 52)
	modes.size = Vector2(300, 22)
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(modes)
	for m in ["arcade", "run"]:
		var b := UI.button(m.to_upper(), _set_mode.bind(m))
		b.custom_minimum_size = Vector2(90, 0)
		modes.add_child(b)
		_mode_btns[m] = b
		if m == "arcade":
			b.add_to_group("gamepad_first")

	var scopes := HBoxContainer.new()
	scopes.add_theme_constant_override("separation", 4)
	scopes.position = Vector2(120, 80)
	scopes.size = Vector2(400, 22)
	scopes.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(scopes)
	for sc in ["local", "country", "world"]:
		var b := UI.button(_scope_label(sc), _set_scope.bind(sc))
		b.set_meta("sfx", "tab")
		b.custom_minimum_size = Vector2(110, 0)
		scopes.add_child(b)
		_scope_btns[sc] = b

	var panel := UI.panel()
	panel.position = Vector2(150, 108)
	panel.custom_minimum_size = Vector2(340, 196)
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 1)
	_list.custom_minimum_size = Vector2(330, 170)
	v.add_child(_list)
	_me = UI.text("", Palette.MINT)
	_me.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_me)
	_status = UI.text("", Palette.STONE)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.position = Vector2(150, 200)
	_status.size = Vector2(340, 12)
	root.add_child(_status)

	# pie: tu nombre y volver
	var name_edit := LineEdit.new()
	name_edit.text = Session.settings.get("player_name", "")
	name_edit.placeholder_text = tr("TU NOMBRE")
	name_edit.max_length = 12
	name_edit.custom_minimum_size = Vector2(130, 0)
	name_edit.position = Vector2(20, 326)
	name_edit.text_changed.connect(func(t: String):
		Session.settings["player_name"] = t.to_upper()
		Session.save_settings())
	root.add_child(name_edit)
	var back := UI.button("VOLVER", Session.to_menu)
	back.position = Vector2(520, 326)
	back.custom_minimum_size = Vector2(100, 0)
	root.add_child(back)

	Leaderboard.fetched.connect(_on_fetched)
	_refresh()


func _scope_label(sc: String) -> String:
	match sc:
		"local": return tr("TUYOS")
		"country": return tr("TU PAIS") + ("  " + Leaderboard.country if Leaderboard.country != "" else "")
	return tr("MUNDIAL")


func _set_mode(m: String) -> void:
	_mode = m
	_refresh()


func _set_scope(sc: String) -> void:
	_scope = sc
	_refresh()


func _refresh() -> void:
	for m in _mode_btns:
		(_mode_btns[m] as Button).modulate = Color.WHITE if m == _mode else Color(1, 1, 1, 0.55)
	for sc in _scope_btns:
		(_scope_btns[sc] as Button).modulate = Color.WHITE if sc == _scope else Color(1, 1, 1, 0.55)
		(_scope_btns[sc] as Button).text = _scope_label(sc)
	for c in _list.get_children():
		c.queue_free()
	_me.text = ""
	_status.text = ""
	if _scope == "local":
		var rows: Array = Leaderboard.local[_mode]
		if rows.is_empty():
			_status.text = tr("AUN NADA")
		for i in rows.size():
			_row(i + 1, rows[i].get("date", ""), "", int(rows[i]["score"]), false)
		return
	if not Leaderboard.online():
		_status.text = tr("SIN CONEXION")
		return
	_status.text = "..."
	Leaderboard.fetch(_scope, _mode)


func _on_fetched(scope: String, mode: String, data: Dictionary) -> void:
	if scope != _scope or mode != _mode or not is_inside_tree():
		return
	for c in _list.get_children():
		c.queue_free()
	if data.is_empty():
		_status.text = tr("SIN CONEXION")
		return
	var entries: Array = data.get("entries", [])
	_status.text = tr("AUN NADA") if entries.is_empty() else ""
	for e in entries.slice(0, ROWS):
		_row(int(e["rank"]), String(e.get("country", "")), String(e["name"]), int(e["score"]), e.get("player_id", "") == Leaderboard.player_id)
	var me: Dictionary = data.get("me", {})
	if me.get("best", 0) > 0:
		var rank: int = me.get("world" if scope == "world" else "local", 0)
		_me.text = tr("TU PUESTO #%d  ·  %d") % [rank, GameUnits.amount(me["best"])]
	_scope_btns["country"].text = _scope_label("country")


func _row(rank: int, tag: String, who: String, score: int, mine: bool) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var col := Palette.GOLD if rank == 1 else (Palette.CREAM if rank <= 3 else Palette.PARCHMENT)
	if mine:
		col = Palette.MINT
	var r := UI.text("#%d" % rank, col)
	r.custom_minimum_size = Vector2(30, 0)
	h.add_child(r)
	var t := UI.text(tag, Palette.STONE)
	t.custom_minimum_size = Vector2(70 if who == "" else 22, 0)
	h.add_child(t)
	if who != "":
		var n := UI.text(who, col)
		n.custom_minimum_size = Vector2(130, 0)
		h.add_child(n)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	h.add_child(UI.text(str(GameUnits.amount(score)), col))
	_list.add_child(h)
	UI.pop_in(h, 0.02 * rank)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Session.to_menu()
