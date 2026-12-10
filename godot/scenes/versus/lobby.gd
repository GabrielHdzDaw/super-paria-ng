extends Control
## Sala del versus online: crear partida o unirse por IP, y empezar.

var _name_edit: LineEdit
var _ip_edit: LineEdit
var _status: Label
var _start: Button
var _host_btn: Button
var _join_btn: Button


func _ready() -> void:
	add_child(BattleBackground.new("arcade"))
	Audio.play_music("menu")
	Net.rival_ready.connect(_on_ready)
	Net.rival_left.connect(func(): _set_status(tr("EL RIVAL SE HA IDO"), Palette.RED); _refresh())
	Net.failed.connect(func(r: String): _set_status(tr(r), Palette.RED); _refresh())
	Net.message.connect(_on_net)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	Parallax.register(center, 3.0)
	var panel := UI.panel()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(360, 0)
	panel.add_child(v)
	var t := UI.title("VERSUS ONLINE", 40, Palette.GOLD, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := UI.text("LAS MISMAS CARTAS A LA VEZ. GANA QUIEN MAS PAREJAS HAGA.", Palette.PARCHMENT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	v.add_child(name_row)
	name_row.add_child(_label("TU NOMBRE"))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 12
	_name_edit.text = Session.settings.get("player_name", "")
	_name_edit.placeholder_text = "JUGADOR"
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_name_edit)

	_host_btn = UI.button("CREAR PARTIDA", _host)
	v.add_child(_host_btn)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	v.add_child(join_row)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = tr("IP DEL RIVAL")
	_ip_edit.text = Session.settings.get("last_ip", "")
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_ip_edit)
	_join_btn = UI.button("UNIRSE", _join)
	join_row.add_child(_join_btn)

	_status = UI.text("", Palette.STONE)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.custom_minimum_size = Vector2(360, 30)
	v.add_child(_status)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(foot)
	foot.add_child(UI.button("VOLVER", _back))
	_start = UI.button("EMPEZAR", _begin)
	foot.add_child(_start)
	_refresh()
	if Net.connected():
		_on_ready()


func _label(t: String) -> Label:
	var l := UI.text(t, Palette.PARCHMENT)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _player_name() -> String:
	var n := _name_edit.text.strip_edges().to_upper()
	return n if n != "" else "JUGADOR"


func _save() -> void:
	Session.settings["player_name"] = _name_edit.text.strip_edges()
	Session.settings["last_ip"] = _ip_edit.text.strip_edges()
	Session.save_settings()
	Net.my_name = _player_name()


func _host() -> void:
	_save()
	if Net.host() != OK:
		_set_status(tr("NO SE PUDO CREAR LA PARTIDA (¿PUERTO %d OCUPADO?)") % Net.PORT, Palette.RED)
		return
	var ips := Net.local_ips()
	_set_status(tr("ESPERANDO RIVAL… DILE TU IP: %s  ·  PUERTO %d") % [", ".join(ips) if not ips.is_empty() else "?", Net.PORT], Palette.CYAN)
	_refresh()


func _join() -> void:
	_save()
	if _ip_edit.text.strip_edges() == "":
		_set_status(tr("ESCRIBE LA IP DEL RIVAL"), Palette.RED)
		return
	if Net.join(_ip_edit.text) != OK:
		_set_status(tr("NO SE PUDO CONECTAR"), Palette.RED)
		return
	_set_status(tr("CONECTANDO…"), Palette.CYAN)
	_refresh()


func _on_ready() -> void:
	if Net.is_host:
		_set_status(tr("RIVAL: %s. ¡PULSA EMPEZAR!") % Net.rival_name, Palette.MINT)
	else:
		_set_status(tr("RIVAL: %s. ESPERANDO A QUE EMPIECE…") % Net.rival_name, Palette.MINT)
	Audio.ui("select")
	_refresh()


func _begin() -> void:
	if not (Net.is_host and Net.connected()):
		return
	var seed_value := randi()
	Net.send({"t": "start", "seed": seed_value})
	Session.start_versus(seed_value)


func _on_net(msg: Dictionary) -> void:
	if msg.get("t", "") == "start" and is_inside_tree():
		Session.start_versus(int(msg["seed"]))


func _back() -> void:
	Net.close()
	Session.to_menu()


func _set_status(t: String, c: Color) -> void:
	_status.text = t
	_status.add_theme_color_override("font_color", c)


func _refresh() -> void:
	var busy := Net.online()
	_host_btn.disabled = busy
	_join_btn.disabled = busy
	_name_edit.editable = not busy
	_ip_edit.editable = not busy
	_start.visible = Net.is_host and busy
	_start.disabled = not Net.connected()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
