extends Control
## Hall del modo Run: tienda, mazo y comodines entre mesa y mesa.

const COL_W := 64
const CHIP: Texture2D = preload("res://assets/art/placeholder/icons/chip.png")

var run: RoguelikeRun
var tab := "shop"
var _burn_target: CardData
var _content: Control
var _root: Control


func _ready() -> void:
	run = Session.run
	var bg := BattleBackground.new("boss" if run.is_boss_next() else "ante%d" % run.ante)
	add_child(bg)
	Audio.play_music("hall")
	_rebuild()
	UI.pop_in(_root.get_child(0) as Control)


func _rebuild() -> void:
	if _root:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	Parallax.register(_root, 3.0)

	var frame := NinePatchRect.new()
	frame.texture = load("res://assets/art/placeholder/ui/panel.png")
	for m in ["patch_margin_left", "patch_margin_top", "patch_margin_right", "patch_margin_bottom"]:
		frame.set(m, 6)
	frame.position = Vector2(12, 8)
	frame.size = Vector2(616, 344)
	_root.add_child(frame)

	# cabecera
	var head := HBoxContainer.new()
	head.position = Vector2(28, 16)
	head.size = Vector2(584, 28)
	head.add_theme_constant_override("separation", 16)
	_root.add_child(head)
	if run.endless:
		head.add_child(UI.title(tr("ANTE %d · INFINITO") % run.ante, 20, Palette.MAGENTA))
	else:
		head.add_child(UI.title("ANTE %d/%d" % [run.ante, run.max_antes], 20, Palette.GOLD))
		head.add_child(UI.title(tr("MESA %d/%d") % [run.board_number(), run.max_antes * RoguelikeRun.BOARDS_PER_ANTE], 20, Palette.CREAM))
	if run.daily != "":
		head.add_child(UI.title("DIARIA", 20, Palette.CYAN))
	if run.ascension > 0:
		var a := UI.title("A%d" % run.ascension, 20, Palette.ORCHID)
		a.tooltip_text = _ascension_text(run.ascension)
		a.mouse_filter = Control.MOUSE_FILTER_PASS
		head.add_child(a)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_icon(CHIP, 18))
	head.add_child(UI.title(str(run.chips), 20, Palette.GOLD))
	head.add_child(ClockIcon.new(2))
	var t := "%d s" % int(run.carried_time)
	if run.bought_time > 0:
		t += " +%d" % int(run.bought_time)
	head.add_child(UI.title(t, 20, Palette.MINT))

	# próxima mesa
	var next := HBoxContainer.new()
	next.position = Vector2(28, 44)
	next.add_theme_constant_override("separation", 6)
	_root.add_child(next)
	if run.is_boss_next():
		var boss := run.current_boss()
		next.add_child(_icon(load("res://assets/art/placeholder/bosses/%s.png" % boss), 0))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(UI.title(tr("PROXIMA: JEFE ") + tr(Catalog.BOSSES[boss]["name"]).to_upper(), 20, Palette.RED))
		var desc: String = tr(Catalog.BOSSES[boss]["desc"])
		var extra := run.current_boss_extra()
		if extra != "":
			desc += "  + " + tr(Catalog.BOSSES[extra]["name"]).to_upper()
		var dl := UI.text(desc, Palette.PINK)
		if extra != "":
			dl.tooltip_text = "%s: %s" % [tr(Catalog.BOSSES[extra]["name"]).to_upper(), tr(Catalog.BOSSES[extra]["desc"])]
			dl.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(dl)
		next.add_child(v)
	else:
		next.add_child(UI.title(tr("PROXIMA: MESA %d DEL ANTE %d") % [run.board_in_ante, run.ante], 20, Palette.CREAM))
		var boss_hint := UI.text(tr("   JEFE DEL ANTE: ") + tr(Catalog.BOSSES[run.current_boss()]["name"]).to_upper(), Palette.STONE)
		boss_hint.tooltip_text = tr(Catalog.BOSSES[run.current_boss()]["desc"])
		boss_hint.mouse_filter = Control.MOUSE_FILTER_PASS
		boss_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		next.add_child(boss_hint)

	# desglose de la última mesa
	var side := VBoxContainer.new()
	side.position = Vector2(478, 84)
	side.size = Vector2(136, 200)
	side.add_theme_constant_override("separation", 2)
	_root.add_child(side)
	if not run.last_breakdown.is_empty():
		side.add_child(UI.text("ULTIMA MESA", Palette.PARCHMENT))
		var total := 0
		for e in run.last_breakdown:
			var row := HBoxContainer.new()
			var l := UI.text(tr(e["label"]).to_upper())
			l.custom_minimum_size = Vector2(104, 0)
			l.clip_text = true
			row.add_child(l)
			row.add_child(UI.text("+%d" % e["chips"], Palette.GOLD))
			side.add_child(row)
			total += e["chips"]
		side.add_child(UI.text(tr("TOTAL      +%d") % total, Palette.GOLD))
	side.add_child(UI.text(" ", Palette.CREAM))
	side.add_child(UI.text(tr("MAZO %s: %d") % [tr(Catalog.DECKS[run.deck_id]["name"]).to_upper(), run.deck.size()], Palette.PARCHMENT))
	side.add_child(UI.text(tr("COMODINES: %d/%d") % [run.jokers.size(), run.slots()], Palette.PARCHMENT))
	side.add_child(UI.text(tr("PUNTOS: %d") % run.score, Palette.PARCHMENT))
	# progreso de sets por etiqueta
	var counts := Catalog.tag_counts(run.jokers)
	for tag in counts:
		var full: bool = counts[tag] >= Catalog.SET_SIZE
		var l := UI.text(tr("SET %s %d/%d") % [tr(Catalog.TAGS[tag]["name"]).to_upper(), mini(counts[tag], Catalog.SET_SIZE), Catalog.SET_SIZE], Palette.MINT if full else Palette.CYAN)
		l.tooltip_text = tr(Catalog.TAGS[tag]["bonus"])
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		side.add_child(l)

	# pestañas
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(28, 80)
	tabs.add_theme_constant_override("separation", 4)
	_root.add_child(tabs)
	for pair in [["shop", "TIENDA"], ["deck", "MAZO"], ["jokers", "COMODINES"]]:
		var b := UI.button(pair[1], _set_tab.bind(pair[0]))
		b.toggle_mode = true
		b.button_pressed = tab == pair[0]
		tabs.add_child(b)

	_content = Control.new()
	_content.position = Vector2(28, 108)
	_content.size = Vector2(440, 196)
	_root.add_child(_content)
	match tab:
		"shop":
			_build_shop()
		"deck":
			_build_deck()
		"jokers":
			_build_jokers()

	# pie
	var foot := HBoxContainer.new()
	foot.position = Vector2(28, 316)
	foot.size = Vector2(584, 24)
	foot.add_theme_constant_override("separation", 6)
	_root.add_child(foot)
	foot.add_child(UI.button("MENU", Session.to_menu))
	var time_btn := _price_button("+10 S", run.time_price(), func(): _buy(run.buy_time()))
	foot.add_child(time_btn)
	foot.add_child(_price_button("REROLL", run.reroll_price(), func(): _buy(run.reroll())))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp2)
	var play := UI.button(tr("LUCHAR CONTRA EL JEFE") if run.is_boss_next() else tr("JUGAR MESA %d") % run.board_number(), Session.play_run_board)
	play.custom_minimum_size = Vector2(170, 0)
	foot.add_child(play)


func _ascension_text(level: int) -> String:
	var lines := []
	for i in range(1, level + 1):
		lines.append("A%d: %s" % [i, tr(Catalog.ASCENSION[i])])
	return "\n".join(lines)


func _set_tab(t: String) -> void:
	tab = t
	_burn_target = null
	_rebuild()


func _icon(tex: Texture2D, size: int) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	if size > 0:
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.custom_minimum_size = Vector2(size, size)
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


func _price_button(label: String, price: int, cb: Callable) -> Button:
	var b := UI.button("%s  %d" % [label, price], cb)
	b.icon = CHIP
	b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.disabled = run.chips < price
	return b


func _buy(ok: bool) -> void:
	if ok:
		Audio.play_sfx("deal", -2.0, 1.2)
		Audio.play_sfx("score", -6.0)
	else:
		Audio.play_sfx("scratch", -8.0)
	_rebuild()


# --- Tienda ----------------------------------------------------------------------

func _build_shop() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	_content.add_child(row)
	var i := 0
	for item in run.shop_jokers:
		var col := _shop_column()
		var jv := JokerView.make("joker", item["id"]).set_edition(item.get("edition", ""))
		jv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		InfoPopup.attach(jv, InfoPopup.joker_info.bind(item["id"], item.get("edition", ""), run, false))
		col.add_child(jv)
		if item.get("edition", "") != "":
			var ed := UI.text(tr(Catalog.JOKER_EDITIONS[item["edition"]]["name"]).to_upper(), Palette.ORCHID)
			ed.tooltip_text = tr(Catalog.JOKER_EDITIONS[item["edition"]]["desc"])
			ed.mouse_filter = Control.MOUSE_FILTER_PASS
			_wrap(ed)
			col.add_child(ed)
		var name := UI.text(Catalog.JOKERS[item["id"]]["name"].to_upper(), Palette.RARITY[Catalog.JOKERS[item["id"]]["rarity"]])
		_wrap(name)
		col.add_child(name)
		col.add_child(_shop_button(item, run.price(item["price"]), run.buy_joker.bind(i), run.jokers.size() >= run.slots()))
		row.add_child(col)
		i += 1
	var sep := VSeparator.new()
	row.add_child(sep)
	i = 0
	for item in run.shop_cards:
		var col := _shop_column()
		var cv := CardView.from_data(item["card"], true)
		if item["kind"] == "upgrade":
			cv.special = item["special"]
		elif item["kind"] == "edition":
			cv.edition = item["edition"]
		cv.interactive = false
		cv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		InfoPopup.attach(cv, InfoPopup.shop_card_info.bind(item))
		col.add_child(cv)
		var info: Dictionary
		var label: String
		if item["kind"] == "edition":
			info = Catalog.EDITIONS[item["edition"]]
			label = "%s %s" % [tr(info["name"]).to_upper(), (item["card"] as CardData).pretty()]
		else:
			info = Catalog.SPECIAL_CARDS[item["special"]]
			label = (tr("NUEVA ") if item["kind"] == "new" else tr("MEJORA ")) + tr(info["name"]).to_upper()
		var name := UI.text(label, Palette.ORCHID if item["kind"] == "edition" else Palette.CYAN)
		_wrap(name)
		col.add_child(name)
		col.add_child(_shop_button(item, run.card_price(item), _buy_card.bind(i), false))
		row.add_child(col)
		i += 1
	if run.discount() > 0:
		var d := UI.text(tr("DESCUENTO -%d%%") % int(run.discount() * 100), Palette.MINT)
		d.position = Vector2(0, 186)
		_content.add_child(d)


func _buy_card(i: int) -> bool:
	var ok := run.buy_card(i)
	if ok:
		Progress.add("specials_bought")
	return ok


func _shop_column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(COL_W, 0)
	col.add_theme_constant_override("separation", 2)
	return col


func _wrap(l: Label) -> void:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(COL_W, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _shop_button(item: Dictionary, price: int, buy: Callable, blocked: bool) -> Button:
	if item["sold"]:
		var b := Button.new()
		b.text = tr("VENDIDO")
		b.disabled = true
		return b
	var b := _price_button("", price, func(): _buy(buy.call()))
	if blocked:
		b.disabled = true
		b.tooltip_text = tr("Sin huecos de comodín")
	return b


# --- Mazo ----------------------------------------------------------------------

func _build_deck() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_content.add_child(v)
	var msg := tr("TOCA UNA CARTA PARA QUEMARLA (%d FICHAS). MINIMO %d CARTAS." if Session.mobile else "CLIC EN UNA CARTA PARA QUEMARLA (%d FICHAS). MINIMO %d CARTAS.") % [run.burn_price(), RoguelikeRun.MIN_DECK]
	if _burn_target:
		msg = tr("TOCA OTRA VEZ %s PARA QUEMARLA" if Session.mobile else "CLIC OTRA VEZ EN %s PARA QUEMARLA") % _burn_target.key()
	v.add_child(UI.text(msg, Palette.PARCHMENT))
	var grid := GridContainer.new()
	grid.columns = 13
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	v.add_child(grid)
	var sorted := run.deck.duplicate()
	sorted.sort_custom(func(a: CardData, b: CardData):
		var sa := CardData.SUITS.find(a.suit)
		var sb := CardData.SUITS.find(b.suit)
		if sa != sb:
			return sa < sb
		return CardData.VALUES.find(a.value) < CardData.VALUES.find(b.value))
	for c: CardData in sorted:
		var cv := CardView.from_data(c, true)
		cv.mini = true
		InfoPopup.attach(cv, InfoPopup.deck_card_info.bind(c))
		if c == _burn_target:
			cv.highlight = Palette.RED
		cv.pressed.connect(_on_deck_card.bind(c))
		grid.add_child(cv)


func _on_deck_card(c: CardData) -> void:
	if _burn_target == c:
		_burn_target = null
		_buy(run.burn(c))
		return
	if not run.can_burn():
		Audio.play_sfx("scratch", -8.0)
		return
	_burn_target = c
	Audio.play_sfx("click")
	_rebuild()


# --- Comodines -------------------------------------------------------------------

func _build_jokers() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_content.add_child(v)
	v.add_child(UI.text(tr("TUS COMODINES (%d/%d)") % [run.jokers.size(), run.slots()], Palette.PARCHMENT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for id in run.jokers:
		var col := _shop_column()
		var jv := JokerView.make("joker", id).set_edition(run.joker_editions.get(id, ""))
		InfoPopup.attach(jv, InfoPopup.joker_info.bind(id, run.joker_editions.get(id, ""), run, true))
		jv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(jv)
		var n := UI.text(tr(Catalog.JOKERS[id]["name"]).to_upper(), Palette.RARITY[Catalog.JOKERS[id]["rarity"]])
		_wrap(n)
		col.add_child(n)
		var sell := UI.button(tr("VENDER +%d") % run.sell_price(id), func():
			var ok := run.sell_joker(id)
			if ok:
				Progress.add("jokers_sold")
			_buy(ok))
		col.add_child(sell)
		row.add_child(col)
	if run.jokers.is_empty():
		row.add_child(UI.text("TODAVIA NINGUNO. COMPRALOS EN LA TIENDA.", Palette.STONE))
	var sets := Catalog.active_sets(run.jokers)
	var set_txt := tr("SETS (%d DE LA MISMA ETIQUETA): ") % Catalog.SET_SIZE
	if sets.is_empty():
		set_txt += tr("NINGUNO ACTIVO")
	else:
		var parts := []
		for t in sets:
			parts.append("%s: %s" % [tr(Catalog.TAGS[t]["name"]).to_upper(), tr(Catalog.TAGS[t]["bonus"])])
		set_txt += " · ".join(parts)
	var sl := UI.text(set_txt, Palette.MINT if not sets.is_empty() else Palette.STONE)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD
	sl.custom_minimum_size = Vector2(440, 0)
	v.add_child(sl)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 6)
	v.add_child(brow)
	brow.add_child(UI.text("MEJORAS:", Palette.PARCHMENT))
	for b in run.buffs:
		var icon := _icon(load("res://assets/art/placeholder/jokers/icons/%s.png" % b), 0)
		icon.tooltip_text = "%s: %s" % [tr(Catalog.BUFFS[b]["name"]).to_upper(), tr(Catalog.BUFFS[b]["desc"])]
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		brow.add_child(icon)
	if run.buffs.is_empty():
		brow.add_child(UI.text("SE CONSIGUEN AL DERROTAR A UN JEFE.", Palette.STONE))


## Clic derecho: cancela la quema pendiente o vuelve al menú (la run se guarda).
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _burn_target:
		_burn_target = null
		Audio.play_sfx("click", -6.0)
		_rebuild()
	else:
		Session.to_menu()
