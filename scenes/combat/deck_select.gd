extends Control
## Antes de la run de combate: elegir uno de los cuatro mazos.

var deck := "blade"
var _asking := false
var _root: Control


func _ready() -> void:
	add_child(BattleBackground.new("ante1"))
	Audio.play_music("menu")
	Session.use_chosen_style()
	deck = Session.settings.get("combat_deck", "blade")
	if not CombatRun.DECKS.has(deck):
		deck = "blade"
	_build()


func _build() -> void:
	if _root:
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
	v.add_child(_centered(UI.title("ELIGE TU MAZO", 40, Palette.GOLD, 6)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	for id in CombatRun.DECKS:
		var d: Dictionary = CombatRun.DECKS[id]
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(92, 0)
		var back := _cover(d)
		back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		back.modulate = Color.WHITE if id == deck else Color(1, 1, 1, 0.45)
		back.connect("pressed", func():
			deck = id
			_asking = false
			Audio.play_sfx("deal", -4.0)
			_build())
		if id == deck:
			back.add_to_group("gamepad_first")
		col.add_child(back)
		col.add_child(_centered(UI.text(d["name"], CombatRun.suit_color(d["suit"]) if id == deck else Palette.STONE)))
		row.add_child(col)
	var info: Dictionary = CombatRun.DECKS[deck]
	v.add_child(_centered(UI.text(tr("VIDA %d") % info["hp"] + ". " + tr(info["desc"]), Palette.CREAM)))
	var hand := HBoxContainer.new()
	hand.alignment = BoxContainer.ALIGNMENT_CENTER
	hand.add_theme_constant_override("separation", 6)
	v.add_child(hand)
	for k in info["cards"]:
		var c := CombatRun.card(k)
		var cv := CombatCards.view(c, deck)
		InfoPopup.attach(cv, func(): return CombatRun.info(c, deck))
		hand.add_child(cv)
	var legend := HBoxContainer.new()
	legend.alignment = BoxContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("separation", 18)
	v.add_child(legend)
	for s in CombatRun.SUIT_LABELS:
		legend.add_child(UI.text(CombatRun.SUIT_LABELS[s], CombatRun.suit_color(s)))
	v.add_child(_centered(UI.text("EL ENEMIGO ACTÚA CUANDO SE LLENA SU BARRA. CADA FALLO LO ADELANTA 1 S.", Palette.STONE)))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 10)
	v.add_child(foot)
	if _asking:
		foot.add_child(UI.text("¿REEMPLAZAR PARTIDA?", Palette.GOLD))
	foot.add_child(UI.button("VOLVER", Session.to_menu))
	if Session.has_combat() and not _asking:
		foot.add_child(UI.button(tr("CONTINUAR") + "  %d/%d" % [Session.combat.step + 1, CombatRun.ROUTE.size()], Session.play_combat))
	var go := UI.button("EMPEZAR", _start)
	go.custom_minimum_size = Vector2(140, 0)
	foot.add_child(go)


## La cara de un mazo: su dorso o, en la modalidad ilustrada, su carta más fuerte.
func _cover(d: Dictionary) -> Control:
	if CardStyle.square():
		var best := CombatRun.card(d["cards"][0])
		for k in d["cards"]:
			var c := CombatRun.card(k)
			if c.suit == d["suit"] and CombatRun.points(c.value) >= CombatRun.points(best.value):
				best = c
		return CardView.from_data(best)
	var back := TextureButton.new()
	back.texture_normal = load("res://assets/art/placeholder/cards/back_%s.png" % d["back"])
	return back


func _start() -> void:
	if Session.has_combat() and not _asking:
		_asking = true
		_build()
		return
	Session.start_combat(deck)


static func _centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Session.to_menu()
