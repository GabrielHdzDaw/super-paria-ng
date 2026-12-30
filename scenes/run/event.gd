extends Control
## Evento entre mesas: una escena, dos decisiones y su consecuencia.

var run: RoguelikeRun
var _box: VBoxContainer
var _done := false


func _ready() -> void:
	run = Session.run
	var place := Districts.backdrop(run.ante, "event")
	if place:
		add_child(PlaceBackdrop.new(place))
	else:
		add_child(BattleBackground.new("ante%d" % ((run.ante - 1) % 3 + 1)))
	Audio.play_music("hall")
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	Parallax.register(center, 3.0)
	var panel := UI.panel()
	center.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)

	# retrato del evento a 3x
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(96, 84)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var art := TextureRect.new()
	art.texture = load("res://assets/art/placeholder/events/%s.png" % run.event_id)
	art.scale = Vector2(3, 3)
	art.position = Vector2(3, 3)
	holder.add_child(art)
	row.add_child(holder)

	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(300, 0)
	_box.add_theme_constant_override("separation", 6)
	row.add_child(_box)
	var ev: Dictionary = Catalog.EVENTS[run.event_id]
	_box.add_child(UI.text("EVENTO", Palette.STONE))
	_box.add_child(UI.title(tr(ev["name"]).to_upper(), 40, Palette.GOLD, 6))
	var txt := UI.text(tr(ev["text"]), Palette.CREAM)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD
	txt.custom_minimum_size = Vector2(300, 0)
	_box.add_child(txt)
	var i := 0
	for opt in ev["options"]:
		var b := UI.button("%s  ·  %s" % [tr(opt[0]).to_upper(), tr(opt[1])], _choose.bind(i))
		b.disabled = not run.event_option_ok(i)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_box.add_child(b)
		UI.pop_in(b, 0.1 * (i + 1))
		i += 1
	var info := UI.text(tr("GEMAS %d   TIEMPO %s s   COMODINES %d/%d") % [GameUnits.amount(run.score), GameUnits.seconds(run.available_time()), run.jokers.size(), run.slots()], Palette.PARCHMENT)
	_box.add_child(info)
	UI.pop_in(panel)
	Tutorial.step_later("event", _box)


func _choose(i: int) -> void:
	if _done or not run.resolve_event(i):
		return
	_done = true
	Session.checkpoint()
	Progress.add("events_seen")
	for c in _box.get_children():
		if c is Button:
			c.disabled = true
	Audio.play_sfx("wow" if i == 0 else "score", -4.0)
	var res := UI.title(run.event_result.to_upper(), 20, Palette.MINT)
	res.autowrap_mode = TextServer.AUTOWRAP_WORD
	res.custom_minimum_size = Vector2(300, 0)
	_box.add_child(res)
	UI.pop_in(res)
	var go := UI.button("CONTINUAR", func(): Session.continue_run())
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	_box.add_child(go)


## Clic derecho: tras decidir, continúa. Antes no hace nada: hay que elegir.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _done:
			Session.continue_run()
