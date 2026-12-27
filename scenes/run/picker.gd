extends Control
## Elegir 1 de 3 comodines (tras una mesa normal) o mejoras (tras un jefe).

var run: RoguelikeRun


var _root: CenterContainer
var _first := true
## Fila de lo que se ofrece (la señala el tutorial).
var _tut_row: Control


func _ready() -> void:
	run = Session.run
	var buff := run.phase == RoguelikeRun.Phase.PICK_BUFF
	add_child(BattleBackground.new("win" if buff else "ante%d" % ((run.ante - 1) % 3 + 1)))
	Audio.play_music("hall")
	_build()
	Tutorial.step_later("buff" if buff else "picker", _tut_row)


func _build() -> void:
	var buff := run.phase == RoguelikeRun.Phase.PICK_BUFF
	if _root:
		InfoPopup.hide_for(InfoPopup._target, true)
		_root.queue_free()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_root = center
	Parallax.register(center, 3.0)
	var panel := UI.panel()
	center.add_child(panel)
	if not buff:
		# margen más justo: abajo van también tus comodines
		var sb := panel.get_theme_stylebox("panel").duplicate() as StyleBox
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4 if not buff else 8)
	v.custom_minimum_size = Vector2(420, 0)
	panel.add_child(v)
	var title := tr("ELIGE UNA MEJORA") if buff else tr("ELIGE UN COMODIN")
	var subtitle := ""  # solo cuando cambia algo que no se ve
	var tcol := Palette.GOLD
	match run.mystery_result:
		"legend_joker":
			title = tr("¡COMODIN LEGENDARIO!")
			tcol = Palette.ORCHID
		"legend_buff":
			title = tr("¡MEJORA LEGENDARIA!")
			subtitle = tr("LA QUE ELIJAS CUENTA DOBLE.")
			tcol = Palette.ORCHID
	var t := UI.title(title, 40 if buff else 24, tcol, 5)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if subtitle != "":
		var sub := UI.text(subtitle, Palette.PARCHMENT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sub)

	# comodines (o mejoras) que se ofrecen; más pequeños al elegir comodín
	# para que quepan debajo los que ya tienes
	var sc := 2.0 if buff else 1.25
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	_tut_row = row
	var full := not buff and run.jokers.size() >= run.slots()
	var i := 0
	for id in run.offer:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(120, 0)
		col.add_theme_constant_override("separation", 3)
		var holder := Control.new()
		holder.custom_minimum_size = JokerView.view_size() * sc
		holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var ed: String = "" if buff else run.offer_editions.get(id, "")
		var jv := JokerView.make("buff" if buff else "joker", id).set_edition(ed)
		jv.scale = Vector2(sc, sc)
		InfoPopup.attach(jv, InfoPopup.buff_info.bind(id) if buff else InfoPopup.joker_info.bind(id, ed, run, false))
		holder.add_child(jv)
		col.add_child(holder)
		var b := UI.button("ELEGIR", _pick.bind(id, buff))
		b.disabled = full
		col.add_child(b)
		row.add_child(col)
		if _first:
			UI.pop_in(col, 0.12 * i)
		i += 1
	if not buff:
		_build_owned(v, full)
	_first = false
	UI.display_3d(_root, _root.find_children("*", "Control", true, false))


## Debajo, los comodines que ya llevas: se pueden vender para dejar hueco.
func _build_owned(v: VBoxContainer, full: bool) -> void:
	var sep := HSeparator.new()
	v.add_child(sep)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	var htxt := tr("TUS COMODINES (%d/%d)") % [run.jokers.size(), run.slots()]
	head.add_child(UI.text(htxt, Palette.RED if full else Palette.PARCHMENT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var skip := UI.button("SALTAR  +10 FICHAS", func():
		run.skip_joker()
		Session.checkpoint()
		Audio.play_sfx("score")
		Session.continue_run())
	head.add_child(skip)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	if run.jokers.is_empty():
		var none := UI.text("TODAVIA NINGUNO", Palette.STONE)
		none.custom_minimum_size = Vector2(0, 40)
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(none)
	for id in run.jokers:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		var ed: String = run.joker_editions.get(id, "")
		var jv := JokerView.make("joker", id).set_edition(ed)
		jv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		InfoPopup.attach(jv, InfoPopup.joker_info.bind(id, ed, run, true))
		col.add_child(jv)
		var sell := UI.button(tr("VENDER +%d") % GameUnits.amount(run.sell_price(id)), func():
			if run.sell_joker(id):
				Session.checkpoint()
				Progress.add("jokers_sold")
				Audio.play_sfx("score", -6.0)
				_build())
		col.add_child(sell)
		row.add_child(col)


func _pick(id: String, buff: bool) -> void:
	var ok := run.pick_buff(id) if buff else run.pick_joker(id)
	if ok:
		Session.checkpoint()
		Audio.play_sfx("wow", -4.0)
		Session.continue_run()
