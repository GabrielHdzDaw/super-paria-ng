extends Control
## Elegir 1 de 3 comodines (tras una mesa normal) o mejoras (tras un jefe).

var run: RoguelikeRun


func _ready() -> void:
	run = Session.run
	var buff := run.phase == RoguelikeRun.Phase.PICK_BUFF
	add_child(BattleBackground.new("win" if buff else "ante%d" % run.ante))
	Audio.play_music("hall")

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	Parallax.register(center, 3.0)
	var panel := UI.panel()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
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
	var t := UI.title(title, 40, tcol, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := UI.text(subtitle, Palette.PARCHMENT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var hint := UI.text("TOCA UNA CARTA PARA VER QUE HACE" if Session.mobile else "PASA EL RATON POR UNA CARTA PARA VER QUE HACE", Palette.STONE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var full := not buff and run.jokers.size() >= run.slots()
	var i := 0
	for id in run.offer:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(120, 0)
		col.add_theme_constant_override("separation", 4)
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(96, 128)
		holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var ed: String = "" if buff else run.offer_editions.get(id, "")
		var jv := JokerView.make("buff" if buff else "joker", id).set_edition(ed)
		jv.scale = Vector2(2, 2)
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
		UI.pop_in(col, 0.12 * i)
		i += 1
	if full:
		var f := UI.text("NO TE QUEDAN HUECOS DE COMODIN", Palette.RED)
		f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(f)
	if not buff:
		var skip := UI.button("SALTAR  +2 FICHAS", func():
			run.skip_joker()
			Audio.play_sfx("score")
			Session.continue_run())
		skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(skip)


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
