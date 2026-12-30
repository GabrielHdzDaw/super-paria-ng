extends Control
## Colección: comodines, cartas especiales, mejoras y jefes, con lo que falta
## por desbloquear y cuánto llevas.

var tab := "jokers"
var board_idx := 0
var _root: Control
var _info_title: Label
var _info_desc: Label
var _info_unlock: Label
var _bar: ProgressBar


func _ready() -> void:
	add_child(BattleBackground.new("collection"))
	Audio.play_music("menu")
	_rebuild()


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

	var head := HBoxContainer.new()
	head.position = Vector2(28, 14)
	head.add_theme_constant_override("separation", 10)
	_root.add_child(head)
	head.add_child(UI.title("COLECCION", 40, Palette.GOLD, 6))
	var total := Catalog.UNLOCKS.size()
	var got := 0
	for id in Catalog.UNLOCKS:
		if Progress.is_unlocked(id):
			got += 1
	var c := UI.text(tr("DESBLOQUEADO %d/%d") % [got, total], Palette.MINT)
	c.custom_minimum_size = Vector2(130, 0)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(c)

	var tabs := HBoxContainer.new()
	tabs.position = Vector2(28, 58)
	tabs.add_theme_constant_override("separation", 4)
	_root.add_child(tabs)
	for pair in [["jokers", "COMODINES"], ["cards", "CARTAS"], ["decks", "MAZOS"], ["buffs", "MEJORAS"], ["bosses", "JEFES"], ["achievements", "LOGROS"], ["ranking", "RANKING"], ["history", "HISTORIAL"]]:
		var b := UI.button(pair[1], func(): tab = pair[0]; _rebuild())
		b.toggle_mode = true
		b.button_pressed = tab == pair[0]
		tabs.add_child(b)
	UI.tight(tabs)

	var grid := GridContainer.new()
	grid.position = Vector2(28, 80)
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	_root.add_child(grid)
	match tab:
		"jokers":
			grid.columns = 11
			for id in Catalog.JOKERS:
				var v: JokerView = JokerView.make("joker", id) if Progress.is_unlocked(id) else JokerView.make_locked(id)
				v.floating = false
				v.mouse_entered.connect(_show_info.bind("joker", id))
				grid.add_child(v)
		"cards":
			# solo las de la modalidad elegida (la ilustrada tiene muchas más)
			var sq := CardStyle.square()
			grid.columns = 11 if sq else 7
			for id in Catalog.SPECIAL_CARDS:
				if not Catalog.special_in_style(id, CardStyle.SQUARE if sq else CardStyle.CLASSIC):
					continue
				var node: Control
				if Progress.is_unlocked(id):
					var cv := CardView.from_data(CardData.new("H", "7", id), true)
					cv.interactive = false
					node = cv
				else:
					node = JokerView.make_locked(id)
				node.mouse_entered.connect(_show_info.bind("special", id))
				grid.add_child(node)
		"history":
			grid.columns = 1
			_build_history(grid)
			UI.tight(grid)
		"achievements":
			grid.columns = 3
			_build_achievements(grid)
			UI.tight(grid)
		"ranking":
			grid.columns = 1
			_build_ranking(grid)
		"decks":
			grid.columns = 4
			for id in Catalog.DECKS:
				var node: Control
				if Progress.is_unlocked(id):
					var tr := TextureRect.new()
					tr.texture = load("res://assets/art/placeholder/cards/back_%s.png" % id)
					tr.mouse_filter = Control.MOUSE_FILTER_STOP
					node = tr
				else:
					node = JokerView.make_locked(id)
				node.mouse_entered.connect(_show_info.bind("deck", id))
				grid.add_child(node)
		"buffs":
			grid.columns = 7
			for id in Catalog.BUFFS:
				var v := JokerView.make("buff", id)
				v.floating = false
				v.mouse_entered.connect(_show_info.bind("buff", id))
				grid.add_child(v)
		"bosses":
			grid.columns = 5
			for id in Catalog.BOSSES:
				var box := VBoxContainer.new()
				box.custom_minimum_size = Vector2(64, 0)
				var icon := TextureRect.new()
				icon.texture = load(Catalog.boss_icon(id))
				icon.custom_minimum_size = Vector2(60, 52)
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.mouse_filter = Control.MOUSE_FILTER_STOP
				icon.mouse_entered.connect(_show_info.bind("boss", id))
				box.add_child(icon)
				var n := UI.text("x%d" % Progress.stats.get("boss_" + id, 0), Palette.PARCHMENT)
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				box.add_child(n)
				grid.add_child(box)

	# panel de información a la derecha
	UI.display_3d(_root, grid.get_children())
	var info := VBoxContainer.new()
	info.position = Vector2(28, 270)
	info.custom_minimum_size = Vector2(470, 0)
	info.add_theme_constant_override("separation", -1)
	_root.add_child(info)
	_info_title = UI.title("", 20, Palette.GOLD)
	info.add_child(_info_title)
	_info_desc = UI.text("", Palette.CREAM)
	_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info_desc.custom_minimum_size = Vector2(470, 0)
	info.add_child(_info_desc)
	_info_unlock = UI.text("", Palette.PARCHMENT)
	_info_unlock.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info_unlock.custom_minimum_size = Vector2(470, 0)
	info.add_child(_info_unlock)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(200, 6)
	_bar.show_percentage = false
	_bar.visible = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Palette.MINT
	var bgsb := StyleBoxFlat.new()
	bgsb.bg_color = Palette.INK
	bgsb.border_color = Palette.DUSK
	bgsb.set_border_width_all(1)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", bgsb)
	info.add_child(_bar)

	var st := Progress.stats
	var foot := UI.text(tr("RUNS GANADAS %d   JEFES %d   MEJOR COMBO x%d   COMBOS %d") % [st["runs_won"], st["bosses_beaten"], st["max_combo"], st["combos_closed"]], Palette.STONE)
	UI.tight(foot)
	foot.position = Vector2(300, 30)
	_root.add_child(foot)
	var back := UI.button("VOLVER", Session.to_menu)
	back.position = Vector2(540, 318)
	_root.add_child(back)


func _build_achievements(grid: GridContainer) -> void:
	grid.add_theme_constant_override("h_separation", 10)
	for id in Catalog.ACHIEVEMENTS:
		var a: Dictionary = Catalog.ACHIEVEMENTS[id]
		var got := Progress.achievements.has(id)
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(180, 0)
		box.size_flags_horizontal = Control.SIZE_FILL
		box.add_theme_constant_override("separation", 0)
		box.add_child(UI.text(("★ " if got else "· ") + tr(a["name"]).to_upper(), Palette.GOLD if got else Palette.STONE))
		var d := UI.text(tr(a["desc"]), Palette.PARCHMENT if got else Palette.STONE)
		d.clip_text = true
		d.custom_minimum_size = Vector2(180, 0)
		box.add_child(d)
		# la descripción completa sale abajo al pasar el ratón
		box.mouse_filter = Control.MOUSE_FILTER_STOP
		box.mouse_entered.connect(func():
			_info_title.text = tr(a["name"]).to_upper()
			_info_title.label_settings.font_color = Palette.GOLD if got else Palette.PARCHMENT
			_info_desc.text = tr(a["desc"])
			_info_unlock.text = tr("CONSEGUIDO") if got else "%d%%" % int(Progress.achievement_progress(id) * 100))
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(160, 3)
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.value = Progress.achievement_progress(id)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Palette.GOLD if got else Palette.MINT
		var bgsb := StyleBoxFlat.new()
		bgsb.bg_color = Palette.INK
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bgsb)
		box.add_child(bar)
		grid.add_child(box)


func _boards() -> Array:
	var out := [["daily_" + Session.today(), "DIARIA DE HOY"]]
	for i in RoguelikeRun.MAX_ASCENSION + 1:
		out.append(["ascension_%d" % i, tr("ASCENSION %d") % i])
	out.append(["endless", "MODO INFINITO"])
	return out


func _build_ranking(grid: GridContainer) -> void:
	var boards := _boards()
	board_idx = posmod(board_idx, boards.size())
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	grid.add_child(head)
	head.add_child(UI.button("<", func(): board_idx -= 1; _rebuild()))
	var t := UI.title(boards[board_idx][1], 20, Palette.GOLD)
	t.custom_minimum_size = Vector2(160, 0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(t)
	head.add_child(UI.button(">", func(): board_idx += 1; _rebuild()))
	head.add_child(UI.text("  " + ("STEAM" if Platform.backend() == "steam" else tr("LOCAL (SIN STEAM)")), Palette.STONE))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 1)
	grid.add_child(list)
	list.add_child(UI.text("CARGANDO...", Palette.STONE))
	var board: String = boards[board_idx][0]
	Platform.leaderboard_loaded.connect(func(b: String, entries: Array):
		if b != board or not is_instance_valid(list):
			return
		for c in list.get_children():
			c.queue_free()
		if entries.is_empty():
			list.add_child(UI.text("TODAVIA NO HAY PUNTUACIONES.", Palette.STONE))
		var n := 1
		for e in entries:
			var row := HBoxContainer.new()
			var cells := [["%d." % e.get("rank", n), 30, Palette.STONE], [tr(str(e.get("name", "?"))).to_upper(), 200, Palette.CREAM], [str(GameUnits.amount(e["score"])), 90, Palette.GOLD]]
			for c in cells:
				var l := UI.text(c[0], c[2])
				l.custom_minimum_size = Vector2(c[1], 0)
				row.add_child(l)
			list.add_child(row)
			n += 1, CONNECT_ONE_SHOT)
	Platform.load_board(board)


func _build_history(grid: GridContainer) -> void:
	if Progress.history.is_empty():
		grid.add_child(UI.text("TODAVIA NO HAS TERMINADO NINGUNA RUN.", Palette.STONE))
		return
	var st := Progress.stats
	grid.add_child(UI.text(tr("ASCENSION MAXIMA A%d   ·   MEJOR BARRIO INFINITO %d") % [st["ascension"], st["endless_best_ante"]], Palette.ORCHID))
	for h in Progress.history.slice(0, 10):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var res := tr("GANADA") if h["won"] else tr("PERDIDA")
		if h.get("endless", false):
			res = tr("INFINITO A%d") % h["ante"]
		var col := Palette.MINT if h["won"] or h.get("endless", false) else Palette.PINK
		var cells := [
			[h["date"], 70, Palette.STONE],
			[(tr("DIARIA ") if h.get("daily", false) else "") + tr(Catalog.DECKS.get(h["deck"], {"name": "?"})["name"]).to_upper() + " A%d" % h["ascension"], 110, Palette.PARCHMENT],
			[res, 80, col],
			[tr("%d PTS") % GameUnits.amount(h["score"]), 85, Palette.GOLD],
			[tr("%d MESAS") % h["boards"], 56, Palette.CREAM],
		]
		for c in cells:
			var l := UI.text(c[0], c[2])
			l.custom_minimum_size = Vector2(c[1], 0)
			l.clip_text = true
			row.add_child(l)
		var names := []
		for j in h.get("jokers", []):
			if Catalog.JOKERS.has(j):
				names.append(tr(Catalog.JOKERS[j]["name"]))
		var again := UI.button("REPETIR", Session.start_run.bind(h["seed"], h["deck"], mini(h["ascension"], st["ascension"])))
		again.tooltip_text = tr("Semilla %d\nComodines: %s") % [h["seed"], ", ".join(names) if not names.is_empty() else tr("ninguno")]
		row.add_child(again)
		grid.add_child(row)


func _show_info(kind: String, id: String) -> void:
	var data: Dictionary
	match kind:
		"joker":
			data = Catalog.JOKERS[id]
		"special":
			data = Catalog.SPECIAL_CARDS[id]
		"buff":
			data = Catalog.BUFFS[id]
		"boss":
			data = Catalog.BOSSES[id]
		"deck":
			data = Catalog.DECKS[id]
	_info_title.text = tr(data["name"]).to_upper()
	_info_desc.text = tr(data["desc"])
	if kind == "joker":
		_info_title.label_settings.font_color = Palette.RARITY[data["rarity"]]
		if data["tag"] == "leyenda":
			_info_desc.text += tr("  (LEGENDARIO: SOLO UNO POR RUN)")
		else:
			_info_desc.text += tr("  (ETIQUETA %s)") % tr(Catalog.TAGS[data["tag"]]["name"]).to_upper()
	else:
		_info_title.label_settings.font_color = Palette.GOLD
	if Catalog.UNLOCKS.has(id):
		var u: Dictionary = Catalog.UNLOCKS[id]
		var have: int = mini(Progress.stats.get(u["stat"], 0), u["goal"])
		if Progress.is_unlocked(id):
			_info_unlock.text = tr("DESBLOQUEADO: ") + tr(u["text"])
			_info_unlock.add_theme_color_override("font_color", Palette.MINT)
		else:
			_info_unlock.text = "%s\n%d / %d" % [tr(u["text"]), GameUnits.stat(u.stat, have), GameUnits.stat(u.stat, u.goal)]
			_info_unlock.add_theme_color_override("font_color", Palette.PINK)
			_info_desc.text = "???"
		_bar.visible = true
		_bar.max_value = u["goal"]
		_bar.value = have
	else:
		_info_unlock.text = tr("DISPONIBLE DESDE EL PRINCIPIO") if kind in ["joker", "special", "deck"] else ""
		_info_unlock.add_theme_color_override("font_color", Palette.STONE)
		_bar.visible = false
	Audio.ui("hover")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Session.to_menu()
