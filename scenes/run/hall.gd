extends Control
## Hall del modo Run: tienda, mazo y comodines entre mesa y mesa.

const COL_W := 64

var run: RoguelikeRun
var tab := "shop"
var _burn_target: CardData
var _content: Control
var _root: Control
## Partes de la tienda que señala el tutorial.
var _tut_shop: Control
var _tut_cards: Control
var _tut_foot: Control


func _ready() -> void:
	run = Session.run
	# fuera de una tienda del mapa, el hall solo enseña el mazo y los comodines
	if not _in_shop() and tab == "shop":
		tab = "deck"
	# en la tienda, el local del barrio de fondo
	var place := Districts.backdrop(run.ante, "shop") if _in_shop() else null
	if place:
		add_child(PlaceBackdrop.new(place))
	else:
		add_child(BattleBackground.new("ante%d" % ((run.ante - 1) % 3 + 1)))
	Audio.play_music("hall")
	_rebuild()
	UI.pop_in(_root.get_child(0) as Control)
	if _in_shop() and tab == "shop":
		Tutorial.step_later("shop", _tut_shop)
		Tutorial.step_later("shop_cards", _tut_cards)
		Tutorial.step_later("shop_tools", _tut_foot)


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
	if _in_shop() and Districts.backdrop(run.ante, "shop"):
		frame.self_modulate.a = 0.8  # que se vea el local de fondo
	_root.add_child(frame)

	# cabecera
	var head := HBoxContainer.new()
	head.position = Vector2(28, 16)
	head.size = Vector2(584, 28)
	head.add_theme_constant_override("separation", 16)
	_root.add_child(head)
	if run.endless:
		head.add_child(UI.title(tr("BARRIO %d · INFINITO") % run.ante, 20, Palette.MAGENTA))
	else:
		head.add_child(UI.title(tr("BARRIO %d/%d") % [run.ante, run.max_antes], 20, Palette.GOLD))
		head.add_child(UI.title(tr("MESA %d") % run.board_number(), 20, Palette.CREAM))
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
	head.add_child(UI.title(tr("GEMAS") + " " + str(GameUnits.amount(run.score)), 20, Palette.GOLD))
	head.add_child(ClockIcon.new(2))
	var t := GameUnits.seconds(run.available_time()) + " s"
	head.add_child(UI.title(t, 20, Palette.MINT))

	# próxima mesa
	var next := HBoxContainer.new()
	next.position = Vector2(28, 44)
	next.add_theme_constant_override("separation", 6)
	_root.add_child(next)
	if _in_shop():
		next.add_theme_constant_override("separation", 20)
		var targets := run.next_targets()
		var goal := str(GameUnits.amount(targets[0]))
		if targets.size() > 1:
			goal += "–" + str(GameUnits.amount(targets[-1]))
		next.add_child(UI.title(tr("PRÓXIMA META %s") % goal, 20, Palette.CREAM))
		var remaining := run.score - run.time_price()
		var forecast := tr("TRAS +10 S  %d GEMAS") % GameUnits.amount(remaining) if remaining >= 0 else tr("FALTAN %d GEMAS PARA +10 S") % GameUnits.amount(-remaining)
		var color := Palette.RED if remaining < 0 else (Palette.MINT if remaining >= targets[-1] else Palette.GOLD)
		next.add_child(UI.title(forecast, 20, color))
	else:
		next.add_child(UI.title(tr("TU MAZO Y TUS COMODINES"), 20, Palette.CREAM))

	# pestañas
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(28, 80)
	tabs.add_theme_constant_override("separation", 4)
	_root.add_child(tabs)
	var tab_list := [["deck", "MAZO"], ["jokers", "COMODINES"]]
	if _in_shop():
		tab_list.push_front(["shop", "TIENDA"])
		tab_list.append(["tools", tr("OBJETOS") + " %d/2" % run.stock.size()])
	for pair in tab_list:
		var b := UI.button(pair[1], _set_tab.bind(pair[0]))
		b.toggle_mode = true
		b.button_pressed = tab == pair[0]
		tabs.add_child(b)

	_content = Control.new()
	_content.position = Vector2(28, 108)
	_content.size = Vector2(440, 196)
	_root.add_child(_content)
	match tab:
		"tools":
			_build_tools()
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
	_tut_foot = foot
	foot.add_child(UI.button("MENU", Session.to_menu))
	if _in_shop():
		var time_btn := _price_button("+10 S", run.time_price(), func(): _buy(run.buy_time()), true)
		foot.add_child(time_btn)
		foot.add_child(_price_button("REROLL", run.reroll_price(), func(): _buy(run.reroll())))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp2)
	var play := UI.button(tr("VOLVER AL MAPA"), _to_map)
	play.custom_minimum_size = Vector2(170, 0)
	foot.add_child(play)
	UI.display_3d(_root, _root.find_children("*", "Control", true, false))


func _in_shop() -> bool:
	return run.phase == RoguelikeRun.Phase.SHOP


func _to_map() -> void:
	if _in_shop():
		run.leave_shop()
		Session.checkpoint()
	Scenes.go("res://scenes/run/map.tscn")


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


func _price_button(label: String, price: int, cb: Callable, gems := false) -> Button:
	var cost := str(GameUnits.amount(price)) + " " + tr("GEMAS") if gems else "%d s" % price
	var b := UI.button((tr(label) + "  " + cost).strip_edges(), cb)
	b.disabled = run.score < price if gems else not run.can_pay(price)
	return b


func _buy(ok: bool) -> void:
	if ok:
		Session.checkpoint()
		Audio.play_sfx("deal", -2.0, 1.2)
		Audio.play_sfx("score", -6.0)
	else:
		Audio.play_sfx("scratch", -8.0)
	_rebuild()


# --- Tienda ----------------------------------------------------------------------

func _build_tools() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	_content.add_child(grid)
	for id in RoguelikeRun.TOOLS:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 275
		grid.add_child(col)
		var btn := UI.tool_button(id, _purchase_tool.bind(id))
		var cost := run.price(RoguelikeRun.TOOLS[id])
		btn.text += "   %d s" % cost
		btn.disabled = run.stock.size() >= 2 or not run.can_pay(cost)
		col.add_child(btn)
		col.add_child(UI.text(tr(UI.TOOL_HINTS[id]), Palette.PARCHMENT))
	var held := HBoxContainer.new()
	held.position.y = 165
	_content.add_child(held)
	for id in run.stock:
		var tool := UI.tool_button(id, func(): pass)
		tool.disabled = true
		held.add_child(tool)

func _purchase_tool(id: String) -> void:
	_buy(run.buy_tool(id))

func _reserve(index: int, card: bool) -> void:
	_buy(run.reserve_card(index) if card else run.reserve(index))

func _pin(item: Dictionary, index: int) -> Button:
	var pin := UI.button("OK" if run.is_held(item) else "+", _reserve.bind(index, item.has("card")))
	pin.tooltip_text = tr("Reservar para la próxima tienda")
	pin.icon = load("res://assets/art/placeholder/icons/badge_chest.png")
	pin.modulate = Palette.MINT if run.is_held(item) else Palette.PARCHMENT
	return pin

func _build_shop() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	_content.add_child(row)
	_tut_shop = row
	var i := 0
	for item in run.shop_jokers:
		var col := _shop_column()
		var jv := JokerView.make("joker", item["id"]).set_edition(item.get("edition", ""))
		jv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		InfoPopup.attach(jv, InfoPopup.joker_info.bind(item["id"], item.get("edition", ""), run, false))
		col.add_child(jv)
		col.add_child(_shop_button(item, run.price(item["price"]), run.buy_joker.bind(i), not run.can_take(item.id)))
		if not item.sold:
			col.add_child(_pin(item, i))
			if run.jokers.has(item.id):
				col.add_child(UI.text("I".repeat(run.rank_of(item.id)) + " > " + "I".repeat(run.rank_of(item.id) + 1), Palette.GOLD))
		row.add_child(col)
		i += 1
	var sep := VSeparator.new()
	row.add_child(sep)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 5)
	row.add_child(cards)
	_tut_cards = cards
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
		col.add_child(_shop_button(item, run.card_price(item), _buy_card.bind(i), false))
		if not item.sold:
			col.add_child(_pin(item, i))
		cards.add_child(col)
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
	# quemar se descubre al pulsar una carta; solo se confirma
	var msg := ""
	if _burn_target:
		msg = tr("¿QUEMAR %s? · %d s") % [_burn_target.pretty(run.style == CardStyle.SQUARE), run.burn_price()]
	var ml := UI.text(msg, Palette.ORANGE)
	ml.custom_minimum_size = Vector2(0, 12)
	v.add_child(ml)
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
		cv.square = run.style == CardStyle.SQUARE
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
	Audio.ui("select")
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
		if run.rank_of(id) > 1:
			col.add_child(UI.text("I".repeat(run.rank_of(id)), Palette.GOLD))
		var sell := UI.button((tr("VENDER +%d") % run.sell_price(id)) + " s", func():
			var ok := run.sell_joker(id)
			if ok:
				Progress.add("jokers_sold")
			_buy(ok))
		col.add_child(sell)
		row.add_child(col)
	var sets := Catalog.active_sets(run.jokers)
	# solo los sets activos, uno por línea: "SET TIEMPO · +5 s al empezar cada mesa"
	for tg in sets:
		var sl := UI.text("%s %s · %s" % [tr("SET"), tr(Catalog.TAGS[tg]["name"]).to_upper(), tr(Catalog.TAGS[tg]["bonus"])], Palette.MINT)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD
		sl.custom_minimum_size = Vector2(440, 0)
		v.add_child(sl)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 6)
	v.add_child(brow)
	brow.visible = not run.buffs.is_empty()
	brow.add_child(UI.text("MEJORAS:", Palette.PARCHMENT))
	for b in run.buffs:
		var icon := _icon(load("res://assets/art/placeholder/jokers/icons/%s.png" % Catalog.BUFFS[b].get("icon", b)), 0)
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		InfoPopup.attach(icon, InfoPopup.buff_info.bind(b))
		brow.add_child(icon)


## Clic derecho: cancela la quema pendiente o vuelve al menú (la run se guarda).
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _burn_target:
		_burn_target = null
		Audio.ui("back")
		_rebuild()
	elif _in_shop():
		Session.to_menu()
	else:
		Scenes.go("res://scenes/run/map.tscn")
