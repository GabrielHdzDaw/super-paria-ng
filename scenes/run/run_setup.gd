extends Control
## Preparación de la run: mazo inicial, nivel de Ascensión y run diaria.

var deck := "classic"
var ascension := 0
var _root: Control


func _ready() -> void:
	add_child(BattleBackground.new("ante1"))
	Audio.play_music("menu")
	deck = Session.settings.get("last_deck", "classic")
	if not Catalog.DECKS.has(deck) or not Progress.is_unlocked(deck):
		deck = "classic"
	ascension = clampi(Session.settings.get("last_ascension", 0), 0, Progress.stats["ascension"])
	_rebuild()


func _rebuild(confirm := "") -> void:
	if _root:
		_root.queue_free()
	_root = CenterContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	Parallax.register(_root, 3.0)
	var panel := UI.panel()
	_root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size = Vector2(440, 0)
	panel.add_child(v)
	var t := UI.title("ELIGE TU MAZO", 40, Palette.GOLD, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	for id in Catalog.DECKS:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(92, 0)
		col.add_theme_constant_override("separation", 3)
		var open := Progress.is_unlocked(id)
		var back := TextureButton.new()
		back.texture_normal = load("res://assets/art/placeholder/cards/back_%s.png" % id) if open else load("res://assets/art/placeholder/jokers/locked.png")
		back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		back.disabled = not open
		back.pressed.connect(_pick.bind(id))
		col.add_child(back)
		if id == deck:
			UI.pop_in(back)
		if id != deck:
			back.modulate = Color(1, 1, 1, 0.55 if open else 0.4)
		InfoPopup.attach(back, _deck_lines.bind(id))
		row.add_child(col)
	# Ascensión
	var asc_row := HBoxContainer.new()
	asc_row.alignment = BoxContainer.ALIGNMENT_CENTER
	asc_row.add_theme_constant_override("separation", 6)
	v.add_child(asc_row)
	var top: int = mini(Progress.stats["ascension"], 1) if Session.demo else Progress.stats["ascension"]
	asc_row.add_child(UI.text("ASCENSION", Palette.PARCHMENT))
	var minus := UI.button("<", _asc.bind(-1))
	minus.disabled = ascension <= 0
	asc_row.add_child(minus)
	var lvl := UI.title("A%d" % ascension, 20, Palette.ORCHID if ascension > 0 else Palette.CREAM)
	lvl.custom_minimum_size = Vector2(28, 0)
	lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	asc_row.add_child(lvl)
	var plus := UI.button(">", _asc.bind(1))
	plus.disabled = ascension >= top
	asc_row.add_child(plus)
	var asc_desc := tr("MAXIMO DESBLOQUEADO: A%d") % top
	if ascension > 0:
		asc_desc = "A%d: %s" % [ascension, tr(Catalog.ASCENSION[ascension])] + (tr("  (Y LAS ANTERIORES)") if ascension > 1 else "")
	var ad := UI.text(asc_desc, Palette.ORCHID if ascension > 0 else Palette.STONE)
	ad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ad.tooltip_text = _all_ascensions()
	ad.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(ad)

	# run diaria
	var d := Session.daily_setup(Session.today())
	var daily := HBoxContainer.new()
	daily.alignment = BoxContainer.ALIGNMENT_CENTER
	daily.add_theme_constant_override("separation", 8)
	v.add_child(daily)
	daily.add_child(UI.text(tr("DIARIA %s · MAZO %s · A%d") % [d["date"], tr(Catalog.DECKS[d["deck"]]["name"]).to_upper(), d["ascension"]], Palette.CYAN))
	if Session.demo:
		daily.add_child(UI.text("SOLO EN EL JUEGO COMPLETO", Palette.STONE))
	elif Progress.daily_played(d["date"]):
		var sc: int = Progress.daily[d["date"]]
		daily.add_child(UI.text(tr("HOY: %s") % (str(GameUnits.amount(sc)) + tr(" PTS") if sc >= 0 else tr("SIN TERMINAR")), Palette.GOLD))
	else:
		daily.add_child(UI.button("JUGAR DIARIA", _request_start.bind("daily")))
		daily.visible = confirm == ""

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 10)
	v.add_child(foot)
	if confirm != "":
		foot.add_child(UI.text("¿REEMPLAZAR PARTIDA?", Palette.GOLD))
		foot.add_child(UI.button("VOLVER", _rebuild))
		if confirm == "daily":
			foot.add_child(UI.button("JUGAR DIARIA", Session.start_daily))
		else:
			foot.add_child(UI.button("EMPEZAR", _start))
		return
	foot.add_child(UI.button("VOLVER", Session.to_menu))
	var me := Avatar.make(Avatar.current(), "portrait", 0.5)
	me.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(me)
	foot.add_child(UI.button("TU PERSONAJE", func():
		AvatarEditor.back_to = "res://scenes/run/run_setup.tscn"
		Scenes.go("res://scenes/avatar/avatar_editor.tscn")))
	var go := UI.button("EMPEZAR", _request_start.bind("run"))
	go.custom_minimum_size = Vector2(140, 0)
	foot.add_child(go)


func _request_start(kind: String) -> void:
	if Session.has_run():
		_rebuild(kind)
	elif kind == "daily":
		Session.start_daily()
	else:
		_start()


## La primera vez se pregunta si quiere tutorial; desde Opciones se puede
## pedir para la siguiente run.
func _start() -> void:
	if Tutorial.pending():
		Session.start_run(-1, deck, ascension, true)
	elif Tutorial.should_ask():
		Tutorial.ask(func(yes: bool): Session.start_run(-1, deck, ascension, yes))
	else:
		Session.start_run(-1, deck, ascension)


func _unlock_text(id: String) -> String:
	var u: Dictionary = Catalog.UNLOCKS[id]
	return "%s (%d/%d)" % [tr(u["text"]), GameUnits.stat(u.stat, mini(Progress.stats.get(u.stat, 0), u.goal)), GameUnits.stat(u.stat, u.goal)]


func _asc(delta: int) -> void:
	ascension = clampi(ascension + delta, 0, mini(Progress.stats["ascension"], 1) if Session.demo else Progress.stats["ascension"])
	Audio.play_sfx("deal", -6.0, 1.0 + ascension * 0.05)
	_rebuild()


func _all_ascensions() -> String:
	var lines := []
	for i in range(1, Catalog.ASCENSION.size()):
		lines.append("A%d: %s" % [i, tr(Catalog.ASCENSION[i])])
	return "\n".join(lines)


func _pick(id: String) -> void:
	deck = id
	Audio.play_sfx("deal", -4.0)
	_rebuild()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Session.to_menu()



## Cuadro de info del mazo: nombre, efecto o cómo se desbloquea.
func _deck_lines(id: String) -> Array:
	var lines: Array = [[tr(Catalog.DECKS[id]["name"]).to_upper(), Palette.GOLD if id == deck else Palette.CREAM]]
	if Progress.is_unlocked(id):
		lines.append([tr(Catalog.DECKS[id]["desc"]), Palette.CREAM])
		if id == deck:
			lines.append([tr("ELEGIDO"), Palette.MINT])
	else:
		lines.append([_unlock_text(id), Palette.PINK])
	return lines
