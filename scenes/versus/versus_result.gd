extends Control
## Resultado del versus: espera a que el rival termine, dice quién gana
## (más parejas; desempata la puntuación y luego el tiempo sobrante) y
## deja pedir la revancha (empieza cuando los dos la piden).

var _box: VBoxContainer
var _rematch_me := false
var _rematch_rival := false
var _rematch_btn: Button
var _note: Label


func _ready() -> void:
	add_child(BattleBackground.new("win"))
	Audio.play_music("hall")
	Net.message.connect(_on_net)
	Net.rival_left.connect(func():
		Session.versus["rival"]["left"] = true
		_build())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel()
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	_box.custom_minimum_size = Vector2(380, 0)
	panel.add_child(_box)
	_build()


## -1 pierdes, 0 empate, 1 ganas, 2 todavía no se sabe.
func outcome() -> int:
	var me: Dictionary = Session.versus["me"]
	var r: Dictionary = Session.versus["rival"]
	if r.get("left", false) and not r.get("done", false):
		return 1
	if not r.get("done", false):
		return 2
	# gana quien más parejas haga; si empatan a parejas, más puntos y luego más tiempo
	for k in ["pairs", "score", "time"]:
		var a: int = int(me.get(k, 0))
		var b: int = int(r.get(k, 0))
		if a != b:
			return 1 if a > b else -1
	return 0


func _build() -> void:
	for c in _box.get_children():
		c.queue_free()
	var o := outcome()
	var head: String = {1: "¡GANAS!", -1: "PIERDES", 0: "EMPATE", 2: "ESPERANDO AL RIVAL…"}[o]
	var col: Color = {1: Palette.GOLD, -1: Palette.RED, 0: Palette.CREAM, 2: Palette.CYAN}[o]
	var t := UI.title(tr(head), 40, col, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(t)
	if o == 1:
		Audio.play_sfx("applause", -6.0)
		UI.burst(self, Vector2(320, 120), [Palette.GOLD, Palette.MAGENTA, Palette.CYAN], 30)

	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 40)
	_box.add_child(cols)
	cols.add_child(_column(Net.my_name, Session.versus["me"], Palette.CYAN))
	cols.add_child(UI.title("VS", 20, Palette.STONE))
	cols.add_child(_column(Net.rival_name if Net.rival_name != "" else tr("RIVAL"), Session.versus["rival"], Palette.PINK))

	_note = UI.text("", Palette.STONE)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_note)
	if Session.versus["rival"].get("left", false):
		_note.text = tr("EL RIVAL SE HA DESCONECTADO")
	elif _rematch_rival and not _rematch_me:
		_note.text = tr("%s QUIERE LA REVANCHA") % Net.rival_name

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 8)
	_box.add_child(foot)
	foot.add_child(UI.button("MENU", func(): Session.to_menu()))
	_rematch_btn = UI.button("REVANCHA", _ask_rematch)
	_rematch_btn.disabled = o == 2 or _rematch_me or not Net.connected()
	if _rematch_me:
		_rematch_btn.text = tr("ESPERANDO…")
	foot.add_child(_rematch_btn)


func _column(who: String, d: Dictionary, col: Color) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var n := UI.title(who, 20, col)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var s := UI.title(str(GameUnits.amount(d.get("score", 0))), 20, Palette.CREAM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	var lines := tr("PAREJAS %d/8") % d.get("pairs", 0)
	if d.get("done", false):
		lines += "\n" + (tr("LIMPIA · %d s") % d.get("time", 0) if d.get("won", false) else tr("SIN TIEMPO"))
	else:
		lines += "\n" + tr("JUGANDO…")
	var l := UI.text(lines, Palette.PARCHMENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v


func _on_net(msg: Dictionary) -> void:
	if not is_inside_tree():
		return
	var r: Dictionary = Session.versus["rival"]
	match msg.get("t", ""):
		"progress":
			r["pairs"] = int(msg.get("pairs", 0))
			r["score"] = int(msg.get("score", 0))
		"done":
			for k in ["pairs", "score", "time", "won", "best_combo"]:
				r[k] = msg.get(k, r.get(k, 0))
			r["done"] = true
		"rematch":
			_rematch_rival = true
			_maybe_start()
		"start":
			Session.start_versus(int(msg["seed"]))
			return
	_build()


func _ask_rematch() -> void:
	_rematch_me = true
	Net.send({"t": "rematch"})
	_maybe_start()
	_build()


## Quien creó la partida elige la nueva semilla cuando los dos la han pedido.
func _maybe_start() -> void:
	if _rematch_me and _rematch_rival and Net.is_host:
		var seed_value := randi()
		Net.send({"t": "start", "seed": seed_value})
		Session.start_versus(seed_value)
