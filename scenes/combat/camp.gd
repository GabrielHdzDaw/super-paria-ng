extends Control
## Entre combates: elegir una carta, comprar en la tienda o ver el final.

var run: CombatRun
var _root: Control


func _ready() -> void:
	run = Session.combat
	Session.active_style = CardStyle.CLASSIC
	var ended := not run.alive()
	add_child(BattleBackground.new(("win" if run.phase == CombatRun.Phase.WON else "lose") if ended else "ante%d" % (run.district() + 1)))
	Audio.play_music("menu" if ended else "hall")
	_build()


func _build() -> void:
	if _root:
		InfoPopup.hide_for(InfoPopup._target, true)
		_root.queue_free()
	_root = CenterContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	Parallax.register(_root, 3.0)
	var panel := UI.panel()
	_root.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(440, 0)
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)
	match run.phase:
		CombatRun.Phase.REWARD: _reward(v)
		CombatRun.Phase.SHOP: _shop(v)
		_: _end(v)


func _head(v: Control, text: String, color := Palette.GOLD) -> void:
	v.add_child(_mid(UI.title(text, 40, color, 6)))
	v.add_child(_mid(UI.text(tr("VIDA %d/%d     GEMAS %d") % [run.hp, run.max_hp, run.gems], Palette.MINT)))


func _reward(v: Control) -> void:
	_head(v, "ELIGE UNA CARTA")
	var row := _row(v, 14)
	for i in run.offer.size():
		var c := CombatRun.card(run.offer[i])
		var col := _card_column(c)
		var b := UI.button("ELEGIR", _take.bind(i))
		if i == 0:
			b.add_to_group("gamepad_first")
		col.add_child(b)
		row.add_child(col)
	_deck_strip(v)
	var foot := _row(v, 10)
	foot.add_child(UI.button(tr("SALTAR  +%d VIDA") % CombatRun.SKIP_HEAL, _take.bind(-1)))


func _shop(v: Control) -> void:
	_head(v, "TIENDA")
	var row := _row(v, 14)
	for i in run.shop.size():
		var item: Dictionary = run.shop[i]
		var col := _card_column(CombatRun.card(item["card"]))
		var b := UI.button(tr("VENDIDA") if item["sold"] else tr("%d GEMAS") % item["price"], func():
			if run.buy(i):
				_changed())
		b.disabled = item["sold"] or run.gems < item["price"]
		if item["sold"]:
			col.modulate.a = 0.5
		col.add_child(b)
		row.add_child(col)
	_deck_strip(v)
	var foot := _row(v, 10)
	var h := UI.button(tr("CURAR %d: %d GEMAS") % [CombatRun.HEAL, CombatRun.HEAL_PRICE], func():
		if run.buy_heal():
			_changed())
	h.disabled = run.shop_healed or run.gems < CombatRun.HEAL_PRICE or run.hp >= run.max_hp
	foot.add_child(h)
	var go := UI.button("IR A POR EL JEFE", func():
		run.leave_shop()
		_go_on())
	go.add_to_group("gamepad_first")
	foot.add_child(go)


## Tu mazo en pequeño. En la tienda se puede quitar una carta tocándola.
func _deck_strip(v: Control) -> void:
	var text := tr("TU MAZO (%d)") % run.deck.size()
	if run.phase == CombatRun.Phase.SHOP:
		if run.can_remove():
			text += ". " + tr("TOCA UNA CARTA PARA QUITARLA: %d GEMAS") % CombatRun.REMOVE_PRICE
		elif run.deck.size() <= CombatRun.MIN_DECK:
			text += ". " + tr("NO PUEDE TENER MENOS DE %d") % CombatRun.MIN_DECK
	v.add_child(_mid(UI.text(text, Palette.PARCHMENT)))
	var row := _row(v, 3)
	for i in run.deck.size():
		var c := run.deck[i]
		var cv := CardView.from_data(c)
		cv.mini = true
		InfoPopup.attach(cv, _info.bind(c))
		if run.can_remove():
			cv.pressed.connect(func():
				if run.remove(i):
					_changed())
		row.add_child(cv)


func _end(v: Control) -> void:
	var won := run.phase == CombatRun.Phase.WON
	_head(v, "¡HAS VENCIDO A LA CASA!" if won else "TE HAN DERROTADO", Palette.GOLD if won else Palette.RED)
	var row := _row(v, 0)
	var me := Fighter.seat(Avatar.current())
	me.settle("cheer" if won else "beaten")
	row.add_child(me)
	v.add_child(_mid(UI.text(tr("ENEMIGOS VENCIDOS: %d DE %d. MAZO: %s") % [run.beaten, CombatRun.ROUTE.size(), tr(CombatRun.DECKS[run.deck_id]["name"])], Palette.CREAM)))
	_deck_strip(v)
	var foot := _row(v, 10)
	foot.add_child(UI.button("MENU", Session.to_menu))
	var again := UI.button("OTRA RUN", Session.setup_combat)
	again.add_to_group("gamepad_first")
	foot.add_child(again)


func _card_column(c: CardData) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(132, 0)
	col.add_theme_constant_override("separation", 3)
	var cv := CardView.from_data(c)
	cv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(cv)
	var d := _mid(UI.text(CombatRun.describe(c, run.deck_id), Palette.CREAM))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.custom_minimum_size = Vector2(132, 42)
	col.add_child(d)
	return col


func _info(c: CardData) -> Array:
	return [[c.pretty(), CombatRun.SUIT_COLORS[c.suit]], [CombatRun.describe(c, run.deck_id), Palette.CREAM]]


func _row(v: Control, gap: int) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", gap)
	v.add_child(r)
	return r


static func _mid(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _take(i: int) -> void:
	if run.take(i):
		Audio.play_sfx("wow", -4.0)
		_go_on()


func _changed() -> void:
	Audio.play_sfx("score", -6.0)
	Session.save_combat()
	_build()


func _go_on() -> void:
	Session.save_combat()
	Session.play_combat()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Session.to_menu()
