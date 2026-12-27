extends Control
## Resumen final: puntuación de Arcade con recuento animado, run ganada o
## perdida, o sesión de Zen.

var r: Dictionary
var _fast := false
## La run se suelta de Session al empezar el recuento; se guarda aquí por si
## el jugador elige seguir en modo infinito.
var _run: RoguelikeRun
var _total: Label
var _rows: VBoxContainer


func _ready() -> void:
	r = Session.result
	_run = Session.run
	var won: bool = r.get("won", true)
	add_child(BattleBackground.new("win" if won else "lose"))
	Audio.stop_music()

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	Parallax.register(center, 3.0)
	var panel := UI.panel()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(300, 0)
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	UI.pop_in(panel)

	var title := ""
	match r.get("kind", "arcade"):
		"arcade":
			title = tr("PUNTUACION") if won else tr("TIME UP!")
		"run":
			title = tr("RUN GANADA!") if won else (tr("FIN DEL INFINITO") if r.get("endless", false) else tr("RUN PERDIDA"))
			if r.get("daily", "") != "":
				title = tr("DIARIA ") + title
			if r.get("demo_end", false):
				title = tr("FIN DE LA DEMO!")
		"zen":
			title = tr("SESION ZEN")
	var t := UI.title(title, 40, Palette.GOLD if won else Palette.RED, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	v.add_child(_rows)
	_total = UI.title("", 40, Palette.CREAM, 6)
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_total)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 6)
	v.add_child(buttons)
	match r.get("kind"):
		"arcade":
			buttons.add_child(UI.button("REINTENTAR", Session.start_arcade))
		"run":
			if r.get("demo_end", false):
				var wl := UI.button("LISTA DE DESEADOS", func(): OS.shell_open(Session.STEAM_URL))
				wl.tooltip_text = tr("Gracias por jugar. El juego completo tiene 5 barrios, Ascension, diaria y modo infinito.")
				buttons.add_child(wl)
			if r.get("can_endless", false) and _run:
				var inf := UI.button("MODO INFINITO", _go_endless)
				inf.tooltip_text = tr("Sigue jugando barrios cada vez más difíciles hasta perder")
				buttons.add_child(inf)
			if r.get("souls", 0) > 0:
				buttons.add_child(UI.button("MEJORAS", func(): Scenes.go("res://scenes/meta/upgrades.tscn")))
			buttons.add_child(UI.button("NUEVA RUN", Session.setup_run))
		"zen":
			buttons.add_child(UI.button("OTRA SESION", Session.start_zen))
	buttons.add_child(UI.button("MENU", Session.to_menu))
	_count()


func _row(label: String, value: String, color := Palette.CREAM) -> void:
	var h := HBoxContainer.new()
	var l := UI.text(label, Palette.PARCHMENT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UI.text(value, color))
	_rows.add_child(h)
	UI.pop_in(h)


func _count() -> void:
	var kind: String = r.get("kind", "arcade")
	var total := 0
	var steps: Array = []
	if kind == "arcade":
		if r["won"]:
			steps.append([tr("TIEMPO %d x 10000") % r["time"], r["time"] * 1000, Palette.MINT])
		if r.get("singles", 0) > 0:
			steps.append([tr("PAREJAS"), r.singles, Palette.CYAN])
		for c in r["combos"]:
			steps.append([c["name"], c["score"], Palette.COMBO_COLORS[c["level"] - 2]])
	await get_tree().create_timer(0.4).timeout
	Session.run = null if kind == "run" else Session.run
	for s in steps:
		_row(s[0], "+%d" % GameUnits.amount(s[1]), s[2])
		await _count_to(total, total + s[1])
		total += s[1]
	if kind == "arcade":
		_row("PRECISION", "%d%%" % int(r["accuracy"] * 100))
		_row("MESA", r.get("size", "4x4"), Palette.CYAN)
		_total.text = "%d" % GameUnits.amount(r["score"])
	elif kind == "run":
		if r.get("endless", false):
			_row("BARRIO ALCANZADO", str(r["ante"]), Palette.GOLD)
			_row("MESAS", str(r["boards"]))
		else:
			_row("MESAS", str(r["boards"]))
		if r.get("ascension", 0) > 0:
			_row("ASCENSION", str(r["ascension"]), Palette.ORCHID)
		if r.get("won", false) and r.get("daily", "") == "" and not r.get("endless", false) and r.get("ascension", 0) < RoguelikeRun.MAX_ASCENSION:
			_row("DESBLOQUEADA", tr("ASCENSION %d") % (r["ascension"] + 1), Palette.MINT)
		_row("PAREJAS", str(r["pairs"]))
		_row("PRECISION", "%d%%" % int(r["accuracy"] * 100))
		_row("MEJOR COMBO", "x%d" % r["best_combo"], Palette.GOLD)
		if _run and not _run.highlights.is_empty():
			var top := _run.highlights.keys()
			top.sort_custom(func(a, b): return _run.highlights[a] > _run.highlights[b])
			for key in top.slice(0, 2):
				var source: String = Catalog.JOKERS.get(key, {}).get("name", key)
				_row(tr(source), "+%d" % GameUnits.amount(_run.highlights[key]), Palette.MINT)
		_row("SEMILLA", str(r["seed"]), Palette.STONE)
		if r.get("souls", 0) > 0:
			_row("ALMAS", "+%d" % GameUnits.amount(r["souls"]), Palette.SKY)
		await _count_to(0, r["score"])
	else:
		_row("MESAS", str(r["boards"]))
		_row("PAREJAS", str(r["pairs"]))
		_row("PRECISION", "%d%%" % int(r["accuracy"] * 100))
		_row("MEJOR COMBO", "x%d" % r["best_combo"], Palette.GOLD)
		_total.text = " "
	if kind != "zen":
		UI.bump(_total)
		Audio.play_sfx("wow", -4.0)
		if r.get("record", false):
			Audio.play_music("record")
			var rec := UI.title("NUEVO RECORD!", 20, Palette.MAGENTA)
			rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_rows.add_child(rec)
			UI.pop_in(rec)
			UI.burst(self, Vector2(320, 180), [Palette.GOLD, Palette.MAGENTA, Palette.CYAN], 40)
		else:
			var key: String = Session.arcade_key(r.get("size", "4x4")) if kind == "arcade" else kind
			_row("RECORD", str(GameUnits.amount(Session.records.get(key, 0))), Palette.STONE)


## Clic izquierdo: acelera el recuento. Clic derecho: menú.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Session.to_menu()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_fast = true


func _go_endless() -> void:
	if not _run.go_endless():
		return
	Session.run = _run
	Session.checkpoint()
	Session.mode = Session.Mode.RUN
	Audio.play_sfx("wow", -2.0)
	Scenes.go("res://scenes/run/picker.tscn")


func _count_to(from: int, to: int) -> void:
	var steps := 2 if _fast else 12
	for i in range(1, steps + 1):
		_total.text = "%d" % int(lerp(float(GameUnits.amount(from)), float(GameUnits.amount(to)), float(i) / steps))
		if i % 3 == 0:
			Audio.play_sfx("score", -14.0, 1.0 + i * 0.03)
		await get_tree().create_timer(0.03).timeout
