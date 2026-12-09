extends Control
## Elegir 1 de 3 comodines (tras una mesa normal) o mejoras (tras un jefe).

var run: RoguelikeRun


var _root: CenterContainer
var _first := true


func _ready() -> void:
	run = Session.run
	var buff := run.phase == RoguelikeRun.Phase.PICK_BUFF
	add_child(BattleBackground.new("win" if buff else "ante%d" % run.ante))
	Audio.play_music("hall")
	_build()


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
	var subtitle := tr("GRATIS. O SALTA Y COBRA +2 FICHAS.")
	var tcol := Palette.GOLD
	match run.mystery_result:
		"legend_joker":
			title = tr("¡COMODIN LEGENDARIO!")
			subtitle = tr("LA INTERROGACION ESCONDIA UN TESORO. O SALTA Y COBRA +2 FICHAS.")
			tcol = Palette.ORCHID
		"legend_buff":
			title = tr("¡MEJORA LEGENDARIA!")
			subtitle = tr("LA QUE ELIJAS CUENTA DOBLE.")
			tcol = Palette.ORCHID
		_:
			if buff:
				subtitle = tr("JEFE DERROTADO: LA MEJORA ES PERMANENTE") if run.map_row < 0 else tr("LA MEJORA ES PERMANENTE")
			elif run.map_row >= 0 and run.map[run.map_row][run.map_col]["kind"] == "elite":
				subtitle = tr("MESA DIFICIL SUPERADA. O SALTA Y COBRA +2 FICHAS.")
	var t := UI.title(title, 40 if buff else 24, tcol, 5)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := UI.text(subtitle, Palette.PARCHMENT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	if buff:
		var hint := UI.text("TOCA UNA CARTA PARA VER QUE HACE" if Session.mobile else "PASA EL RATON POR UNA CARTA PARA VER QUE HACE", Palette.STONE)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(hint)

	# comodines (o mejoras) que se ofrecen; más pequeños al elegir comodín
	# para que quepan debajo los que ya tienes
	var sc := 2.0 if buff else 1.25
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var full := not buff and run.jokers.size() >= run.slots()
	var i := 0
	for id in run.offer:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(120, 0)
		col.add_theme_constant_override("separation", 3)
		var holder := Control.new()
		holder.custom_minimum_size = JokerView.SIZE * sc
		holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var ed: String = "" if buff else run.offer_editions.get(id, "")
		var jv := JokerView.make("buff" if buff else "joker", id).set_edition(ed)
		jv.scale = Vector2(sc, sc)
		InfoPopup.attach(jv, InfoPopup.buff_info.bind(id) if buff else InfoPopup.joker_info.bind(id, ed, run, false))
		holder.add_child(jv)
		col.add_child(holder)
		var data: Dictionary = Catalog.BUFFS[id] if buff else Catalog.JOKERS[id]
		var name := UI.text(tr(data["name"]).to_upper(), Palette.GOLD if buff else Palette.RARITY[data["rarity"]])
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(name)
		if not buff:
			col.add_child(_tag_label(id))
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


## Debajo, los comodines que ya llevas: se pueden vender para dejar hueco.
func _build_owned(v: VBoxContainer, full: bool) -> void:
	var sep := HSeparator.new()
	v.add_child(sep)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	var htxt := tr("TUS COMODINES (%d/%d)") % [run.jokers.size(), run.slots()]
	if full:
		htxt += "  ·  " + tr("VENDE UNO PARA HACER HUECO")
	head.add_child(UI.text(htxt, Palette.RED if full else Palette.PARCHMENT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var skip := UI.button("SALTAR  +2 FICHAS", func():
		run.skip_joker()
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
		var sell := UI.button(tr("VENDER +%d") % run.sell_price(id), func():
			if run.sell_joker(id):
				Progress.add("jokers_sold")
				Audio.play_sfx("score", -6.0)
				_build())
		col.add_child(sell)
		row.add_child(col)


func _pick(id: String, buff: bool) -> void:
	var ok := run.pick_buff(id) if buff else run.pick_joker(id)
	if ok:
		Audio.play_sfx("wow", -4.0)
		Session.continue_run()


## Etiqueta del comodín y cuánto le falta para el set.
func _tag_label(id: String) -> Label:
	var tag: String = Catalog.JOKERS[id]["tag"]
	var l: Label
	if tag == "leyenda":
		l = UI.text("LEGENDARIO · SOLO UNO", Palette.GOLD)
	else:
		var have: int = Catalog.tag_counts(run.jokers).get(tag, 0)
		l = UI.text("%s %d/%d" % [tr(Catalog.TAGS[tag]["name"]).to_upper(), mini(have + 1, Catalog.SET_SIZE), Catalog.SET_SIZE],
			Palette.MINT if have + 1 >= Catalog.SET_SIZE else Palette.CYAN)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
