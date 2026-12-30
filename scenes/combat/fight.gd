extends Control
## El combate: la mesa de parejas en el centro, tú a la izquierda y el enemigo
## a la derecha. Las reglas están en Battle; aquí solo se dibujan.

const ComboImpact := preload("res://src/ui/combo_impact.gd")
const Table3D := preload("res://src/cards/table_3d.gd")
const GAP := Vector2(6, 5)
const BOARD_POS := Vector2(215, 56)
const BOARD_SIZE := Vector2(210, 271)
## Las cartas ilustradas son más bajas: la mesa se acerca para llenar el hueco.
const SQUARE_ZOOM := 1.2
const DROP_HEIGHT := 400.0
const DEAL_DELAY := 0.06
const PREVIEW := 1.0
const MISS_SHOW := 0.6
const FIGHTER_Y := 40.0
var BAR := Vector2(150, 16)
const KIND_SUIT := {"hit": "S", "heal": "H", "guard": "C", "burn": "D"}
const Z_HUD := 10
const Z_FX := 100

var CARD := CardView.SIZE
var table_size := BOARD_SIZE
var run: CombatRun
var battle: Battle
var views: Array[CardView] = []
var board: Control
var fx: Control
var me: Fighter
var foe: Fighter
var flash: ColorRect
var pause_layer: CanvasLayer
var _impact := ComboImpact.new()
var _table_layer: Control
var _frame: NinePatchRect
var _table_3d: Table3D
var _my_hp: CombatBar
var _foe_hp: CombatBar
var _charge: CombatBar
var _my_state: Label
var _foe_state: Label
var _intent: Label
var _combo: Label
var _ending := false
## Consola portátil: lo que sobra por arriba y por abajo (0 en el resto).
var _rise := 0.0
## Cuenta las mesas: lo que quede de la anterior se descarta.
var _round := 0


func _ready() -> void:
	run = Session.combat
	Session.active_style = run.style
	CARD = CardView.view_size()
	table_size = CARD * 4 + GAP * 3
	battle = Battle.new(run)
	battle.event.connect(_on_event)
	_rise = TableFit.rise(self)
	_build_ui()
	Audio.play_music("boss" if run.is_boss() else "run")
	_spawn()
	_refresh()
	_open()


func _spec() -> Dictionary:
	return Cast.BOSSES[run.foe_id()]


func _build_ui() -> void:
	add_child(BattleBackground.new("boss" if run.is_boss() else "ante%d" % (run.district() + 1)))
	_table_layer = Control.new()
	_table_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact.mount(self, _table_layer, 0.79)
	Parallax.register(_table_layer, 1.35)
	_frame = NinePatchRect.new()
	_frame.texture = load("res://assets/art/placeholder/ui/panel.png")
	for side in ["left", "top", "right", "bottom"]:
		_frame.set("patch_margin_" + side, 6)
	_frame.position = BOARD_POS - Vector2(10, 10)
	_frame.size = BOARD_SIZE + Vector2(20, 20)
	_frame.visible = not Session.settings.table_3d
	_table_layer.add_child(_frame)
	board = Control.new()
	board.position = BOARD_POS
	board.size = table_size
	_table_layer.add_child(board)
	if _rise > 0.0:
		BAR.x = TableFit.SIDE - 20.0
		_zoom_table(TableFit.scale(table_size, 640.0 - 2.0 * TableFit.SIDE, _rise), Vector2(320, TableFit.middle(_rise)))
	elif CardStyle.square():
		_zoom_table(SQUARE_ZOOM if Session.settings.table_3d else 1.0, BOARD_POS + BOARD_SIZE / 2)

	var place := UI.title(tr("BARRIO %d · COMBATE %d") % [run.district() + 1, run.step % CombatRun.PER_DISTRICT + 1], 20, Palette.RED if run.is_boss() else Palette.CREAM)
	if run.is_boss():
		place.text = tr("BARRIO %d · JEFE") % (run.district() + 1)
	place.position = Vector2(20, 12 - _rise)
	_hud(place, 0.72, 2.0)
	_combo = UI.title("", 40, Palette.GOLD, 6)
	_combo.size = Vector2(240, 40)
	_combo.position = Vector2(200, 2 - _rise)
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud(_combo, 0.72, 2.0)

	me = Fighter.seat(Avatar.current(), false)
	foe = Fighter.seat(_spec(), true)
	var gap := 144.0 if _rise > 0.0 else 204.0
	var top := FIGHTER_Y - _rise + 6.0 if _rise > 0.0 else FIGHTER_Y
	me.position = Vector2(roundf((gap - me.size.x) / 2), top)
	foe.position = Vector2(roundf(640 - (gap + foe.size.x) / 2), top)
	for f: Fighter in [me, foe]:
		_hud(f, 0.9, 4.0)
		f.mouse_filter = Control.MOUSE_FILTER_PASS
	InfoPopup.attach(me, func():
		var d: Dictionary = CombatRun.DECKS[run.deck_id]
		return [[tr(d["name"]), CombatRun.suit_color(d["suit"])], [tr(d["desc"]), Palette.CREAM], [tr("El escudo aguanta %d como mucho.") % CombatRun.GUARD_CAP, Palette.PARCHMENT]])
	InfoPopup.attach(foe, func():
		var out := [[tr(run.foe()["name"]), Color(_spec()["color"])], [tr(run.foe()["trick"]), Palette.CREAM]]
		for a in run.foe()["acts"]:
			out.append([_act_text(a), Palette.PARCHMENT])
		return out)

	var y := top + me.size.y + 4
	var mine := _column(10 if _rise > 0.0 else 27, y)
	mine.add_child(UI.title("TÚ", 20, Palette.CYAN))
	_my_hp = CombatBar.make(BAR, Palette.RED)
	mine.add_child(_my_hp)
	_my_state = UI.text("", Palette.MINT)
	mine.add_child(_my_state)
	for s in CombatRun.SUIT_LABELS:
		mine.add_child(UI.text(CombatRun.SUIT_LABELS[s], CombatRun.suit_color(s)))

	var theirs := _column(630 - BAR.x if _rise > 0.0 else 463.0, y)
	var who := UI.title(run.foe()["name"], 20, Color(_spec()["color"]))
	theirs.add_child(who)
	_foe_hp = CombatBar.make(BAR, Palette.RED)
	theirs.add_child(_foe_hp)
	_foe_state = UI.text("", Palette.ORANGE)
	theirs.add_child(_foe_state)
	theirs.add_child(UI.text("PRÓXIMO TURNO", Palette.STONE))
	_intent = UI.title("", 20, Palette.GOLD)
	theirs.add_child(_intent)
	if _rise > 0.0:
		for l: Label in [who, _intent]:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
			l.custom_minimum_size.x = BAR.x
	_charge = CombatBar.make(Vector2(BAR.x, 8), Palette.GOLD, false)
	theirs.add_child(_charge)

	if Session.mobile:
		var pb := UI.button("II  PAUSA", _toggle_pause)
		pb.position = Vector2(14, 322)
		add_child(pb)
	else:
		var hint := UI.text("START: PAUSA" if Session.handheld else "CLIC DERECHO: PAUSA", Palette.STONE)
		hint.position = Vector2(20 if _rise == 0.0 else 6, 340 + _rise)
		add_child(hint)

	fx = Control.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = Z_FX
	add_child(fx)
	fx.add_child(_impact)
	flash = ColorRect.new()
	flash.color = Color(Palette.RED, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.z_index = Z_FX + 100
	add_child(flash)


func _zoom_table(k: float, mid: Vector2) -> void:
	board.pivot_offset = table_size / 2
	board.scale = Vector2(k, k)
	board.position = (mid - table_size / 2).round()
	_frame.size = ((table_size + TableFit.RAIL) * k).round()
	_frame.position = (mid - _frame.size / 2).round()


func _hud(c: Control, weight: float, depth: float) -> void:
	_impact.mount(self, c, weight)
	Parallax.register(c, depth)
	c.z_index = Z_HUD


func _column(x: float, y: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.position = Vector2(x, y)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	# fondo oscuro para que se lea encima de los fondos con más color
	v.draw.connect(func(): v.draw_rect(Rect2(Vector2(-8, -4), v.size + Vector2(16, 12)), Color(Palette.INK, 0.72)))
	v.resized.connect(v.queue_redraw)
	_hud(v, 1.0, 5.0)
	return v


# --- Mesa -----------------------------------------------------------------------

func _slot(i: int) -> Vector2:
	return Vector2(i % 4, i / 4) * (CARD + GAP)


func _center(i: int) -> Vector2:
	var p := _slot(i) + CARD / 2
	if is_instance_valid(_table_3d):
		p = _table_3d.project(p)
	return fx.get_global_transform().affine_inverse() * (board.get_global_transform() * p)


func _spawn(seated := false) -> void:
	_round += 1
	views.clear()
	for i in battle.cards.size():
		var v := CombatCards.view(battle.cards[i], run.deck_id, false)
		v.add_to_group("gamepad_first")
		v.position = Vector2(table_size.x / 2 - CARD.x / 2, 340)
		v.pressed.connect(battle.flip.bind(i))
		board.add_child(v)
		views.append(v)
	if Session.settings.table_3d:
		if is_instance_valid(_table_3d):
			_table_3d.queue_free()
		_table_3d = Table3D.new()
		_table_3d.tilt = 1.0 if seated else 0.0
		_table_3d.setup(board, views)


func _open() -> void:
	await _drop_table()
	await _deal()


## La mesa cae, golpea y se inclina, igual que en el juego principal.
func _drop_table() -> void:
	for v in views:
		v.visible = false
	var falling: Array[Control] = [board, _frame]
	var rest: Array[float] = [board.position.y, _frame.position.y]
	for c in falling:
		c.position.y -= DROP_HEIGHT + _rise * 2.0
	await _wait(0.45 if Scenes.is_busy() else 0.1)
	Audio.play_sfx("woosh", -8.0, 0.7)
	var fall := create_tween().set_parallel()
	for i in 2:
		fall.tween_property(falling[i], "position:y", rest[i], 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall.finished
	Audio.play_sfx("boom", -5.0, 1.25)
	_impact.slam()
	foe.react("laugh", 1.4)
	for x in 7:
		UI.burst(fx, Vector2(lerpf(_frame.position.x, _frame.position.x + _frame.size.x, x / 6.0), _frame.position.y + _frame.size.y), [Palette.PARCHMENT, Palette.STONE, Palette.INK], 7)
	await _wait(0.2)
	if is_instance_valid(_table_3d):
		var lean := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		lean.tween_property(_table_3d, "tilt", 1.0, 0.45)
		await lean.finished
	for v in views:
		v.visible = true


## Reparte, enseña las cartas un momento y pone en marcha al enemigo.
func _deal() -> void:
	for i in views.size():
		var tw := views[i].create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(i * DEAL_DELAY)
		tw.tween_callback(Audio.play_sfx.bind("flip", -8.0, randf_range(0.9, 1.1)))
		tw.tween_property(views[i], "position", _slot(i), 0.3)
	await _wait(views.size() * DEAL_DELAY + 0.35)
	for v in views:
		v.flip(true)
	await _wait(PREVIEW)
	for v in views:
		v.flip(false)
	await _wait(0.3)
	battle.start()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, false).timeout


## Mesa limpia y el enemigo sigue en pie: otra ronda con el mazo.
func _next_round() -> void:
	var old := views.duplicate()
	await _wait(0.7)
	for i in old.size():
		var tw: Tween = old[i].create_tween()
		tw.tween_interval(i * 0.015)
		tw.tween_property(old[i], "position:y", old[i].position.y - 260, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(old[i], "modulate:a", 0.0, 0.28)
		tw.tween_callback(old[i].queue_free)
	Audio.play_sfx("woosh", -4.0, 1.1)
	await _wait(0.6)
	_spawn(true)
	await _deal()


func _process(delta: float) -> void:
	battle.advance(delta)
	_charge.show_value(maxf(0.0, battle.every - battle.wait), battle.every)
	var near := battle.wait < 2.5 and battle.status == Battle.Status.PLAYING
	_charge.modulate = Palette.PINK if near and fmod(battle.wait, 0.4) < 0.2 else Color.WHITE


# --- Eventos --------------------------------------------------------------------

func _on_event(type: String, d: Dictionary) -> void:
	match type:
		"flip":
			Audio.play_sfx("flip", -4.0)
			views[d["index"]].flip(true)
		"deal": _next_round()
		"match": _on_match(d)
		"miss":
			Platform.buzz(20)
			_combo.text = ""
			_impact.reset()
			me.react("shock" if d["broken"] >= 4 else "sad", 1.2)
			foe.react("laugh", 1.2)
			if d["broken"] >= 2:
				Audio.play_sfx("scratch", -2.0)
			UI.float_text(fx, "-%d s" % int(Battle.MISS_PUSH), Vector2(600 - _rise / 2, 236), Palette.RED)
			get_tree().create_timer(MISS_SHOW, false).timeout.connect(battle.hide_miss)
		"miss_hidden":
			Audio.play_sfx("flip", -6.0)
			views[d["a"]].flip(false)
			views[d["b"]].flip(false)
		"hit", "reflect":
			_number(foe, d, Palette.CREAM)
			_knock(foe, 1.0, d["n"])
			foe.react("furious" if d["n"] >= 15 else "angry", 1.0)
			Audio.play_sfx("boom", -14.0, 1.7)
		"burn_tick":
			if battle.burn % 3 == 0:
				UI.burst(fx, _spot(foe), [Palette.GOLD, Palette.ORANGE, Palette.RED], 5)
		"burn": _say(foe, tr("+%d FUEGO") % d["n"], Palette.ORANGE)
		"heal": _say(me, "+%d" % d["n"], Palette.PINK)
		"guard": _say(me, tr("+%d ESCUDO") % d["n"], Palette.MINT)
		"delay": UI.float_text(fx, "+%d s" % int(d["n"]), Vector2(600 - _rise / 2, 236), Palette.MINT)
		"peek": _peek(d["indices"])
		"thorns": _number(me, d, Palette.RED)
		"foe_act": _on_foe_act(d["act"])
		"foe_hit":
			_number(me, d, Palette.RED)
			if d["n"] > 0:
				_knock(me, -1.0, d["n"])
				_flash(0.18 + minf(0.25, d["n"] * 0.015))
				UI.shake(board, 3.0 + minf(6.0, d["n"] * 0.4), 0.3)
				Platform.buzz(60)
				me.react("shock", 1.0)
				Audio.play_sfx("boom", -8.0, 1.2)
			else:
				Audio.play_sfx("match", -4.0)
		"foe_guard": _say(foe, tr("+%d ESCUDO") % d["n"], Palette.CYAN)
		"foe_heal": _say(foe, "+%d" % d["n"], Palette.PINK)
		"guard_break":
			if d["n"] > 0:
				_say(me, tr("-%d ESCUDO") % d["n"], Palette.RED)
		"swap": _on_swap(d["a"], d["b"])
		"won", "lost": _end(type == "won")
	_refresh()


func _on_match(d: Dictionary) -> void:
	var a: int = d["a"]
	var b: int = d["b"]
	var combo: int = d["combo"]
	var e: Dictionary = d["effect"]
	var mid := (_center(a) + _center(b)) / 2
	var color: Color = CombatRun.suit_color(KIND_SUIT[e["kind"]])
	Audio.play_sfx("match", -2.0, 1.0 + 0.07 * combo)
	for i in [a, b]:
		UI.burst(fx, _center(i), [color, Palette.GOLD, Palette.CREAM], 8 + combo * 2)
		_dim(views[i])
	me.react("cheer" if combo >= 4 else "happy", 1.2)
	_impact.hit(combo, mid, "%s x%d!" % [GameEngine.combo_name(combo), combo] if combo >= 2 else "")
	if is_instance_valid(_table_3d):
		_table_3d.pulse(combo, _table_3d.unproject(board.get_global_transform().affine_inverse() * (fx.get_global_transform() * mid)))
	_combo.text = "x%s" % str(1.0 + 0.25 * (combo - 1)).replace(".", ",") if combo >= 2 else ""
	UI.bump(_combo)
	_shoot(mid, _spot(foe if e["kind"] in ["hit", "burn"] else me), color, 5 + combo)


## Se apagan cuando ha acabado el giro.
func _dim(v: CardView) -> void:
	await _wait(0.3)
	if is_instance_valid(v):
		v.matched = true


## Chispas del color del palo que van de la pareja a quien recibe el efecto.
func _shoot(from: Vector2, to: Vector2, color: Color, n: int) -> void:
	for i in n:
		var p := ColorRect.new()
		p.color = color if i % 3 else Palette.GOLD
		p.size = Vector2(5, 5)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.position = from
		fx.add_child(p)
		var bend := (from + to) / 2 + Vector2(randf_range(-30, 30), randf_range(-90, 10))
		var tw := p.create_tween()
		tw.tween_interval(i * 0.015)
		tw.tween_method(func(t: float): p.position = from.lerp(bend, t).lerp(bend.lerp(to, t), t).round(), 0.0, 1.0, 0.24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(p.queue_free)


func _spot(f: Fighter) -> Vector2:
	return f.position + f.size * Vector2(0.5, 0.45)


func _say(f: Fighter, t: String, color: Color) -> void:
	UI.float_text(fx, t, _spot(f) + Vector2(randf_range(-22, 22), randf_range(-34, -14)), color)


func _number(f: Fighter, d: Dictionary, color: Color) -> void:
	if d["stopped"] > 0:
		_say(f, tr("PARA %d") % d["stopped"], Palette.CYAN)
	if d["n"] > 0:
		UI.float_text(fx, "-%d" % d["n"], _spot(f) + Vector2(randf_range(-14, 14), -10), color, 40 if d["n"] >= 10 else 20)


## Retroceso al recibir un golpe. Gira sobre su sitio para no pelearse con el parallax.
func _knock(f: Fighter, side: float, n: int) -> void:
	if n <= 0:
		return
	f.pivot_offset = f.size * Vector2(0.5, 1.0)
	var tw := f.create_tween()
	tw.tween_property(f, "rotation", side * minf(0.2, 0.05 + n * 0.008), 0.05)
	tw.tween_property(f, "rotation", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	f.modulate = Color(1.8, 1.5, 1.5)
	f.create_tween().tween_property(f, "modulate", Color.WHITE, 0.2)


func _flash(alpha: float) -> void:
	var k := Session.fx("flashes")
	if k > 0.0:
		flash.color.a = alpha * k
		create_tween().tween_property(flash, "color:a", 0.0, 0.25)


func _on_foe_act(act: Array) -> void:
	foe.pivot_offset = foe.size * Vector2(0.5, 1.0)
	var tw := foe.create_tween()
	tw.tween_property(foe, "scale", Vector2(1.18, 1.18), 0.07)
	tw.tween_property(foe, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	foe.react("furious" if act[0] in ["hit", "bite"] else "smug", 0.9)
	if act[0] in ["hit", "bite"]:
		_shoot(_spot(foe), _spot(me), Palette.RED, 8)
	else:
		Audio.play_sfx("woosh", -4.0, 0.9)


func _act_text(a: Array) -> String:
	match a[0]:
		"hit": return tr("ATACA %d") % a[1] + (" x%d" % a[2] if a.size() > 2 else "")
		"bite": return tr("MUERDE %d") % a[1]
		"guard": return tr("SE CUBRE %d") % a[1]
		"break": return tr("ROMPE TU ESCUDO")
		"swap": return tr("BARAJA %d CARTAS") % (a[1] * 2)
	return ""


func _refresh() -> void:
	if _my_hp == null:
		return
	_my_hp.show_value(battle.hp, battle.max_hp, "%d/%d" % [battle.hp, battle.max_hp])
	_foe_hp.show_value(battle.foe_hp, battle.foe_max, "%d/%d" % [battle.foe_hp, battle.foe_max])
	_my_state.text = tr("ESCUDO %d") % battle.guard if battle.guard > 0 else tr("SIN ESCUDO")
	_my_state.modulate.a = 1.0 if battle.guard > 0 else 0.45
	var state := []
	if battle.foe_guard > 0:
		state.append(tr("ESCUDO %d") % battle.foe_guard)
	if battle.burn > 0:
		state.append(tr("FUEGO %d") % battle.burn)
	_foe_state.text = "  ".join(state) if state else " "
	_intent.text = _act_text(battle.intent())
	_intent.label_settings.font_color = Palette.RED if battle.intent()[0] in ["hit", "bite"] else Palette.CYAN


func _peek(indices: Array) -> void:
	var now := _round
	for i in indices:
		views[i].highlight = Palette.CYAN
		views[i].flip(true)
	await _wait(0.8)
	if now != _round:
		return
	for i in indices:
		if is_instance_valid(views[i]):
			views[i].highlight = Color(0, 0, 0, 0)
			if not battle.face_up[i] and not battle.matched[i]:
				views[i].flip(false)


## Dos cartas tapadas cambian de sitio a la vista: se pueden seguir. Cada carta
## pasa a ser la otra en el acto y viaja desde su sitio, así que tocarla a mitad
## de camino levanta siempre la que toca.
func _on_swap(a: int, b: int) -> void:
	Audio.play_sfx("woosh", -6.0)
	for pair in [[a, b], [b, a]]:
		var v := views[pair[0]]
		v.face_up = false
		v.set_card(battle.cards[pair[0]])
		v.strength = CombatRun.strength(battle.cards[pair[0]], run.deck_id)
		v.position = _slot(pair[1])
		v.highlight = Palette.RED
		var tw := v.create_tween()
		tw.tween_property(v, "position", _slot(pair[0]), 0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_interval(0.35)
		tw.tween_callback(func(): v.highlight = Color(0, 0, 0, 0))


# --- Final y pausa --------------------------------------------------------------

func _end(won: bool) -> void:
	if _ending:
		return
	_ending = true
	_combo.text = ""
	me.settle("cheer" if won else "beaten")
	foe.settle("beaten" if won else "cheer")
	run.finish_fight(won, battle.hp)
	Session.save_combat()
	await _wait(0.5)
	if won:
		Audio.play_sfx("applause", -6.0)
		UI.burst(fx, _spot(foe), [Palette.GOLD, Palette.MAGENTA, Palette.CYAN], 40)
	else:
		Audio.stop_music()
		Audio.play_sfx("gameover")
	var t := UI.title("¡VENCIDO!" if won else "DERROTA", 80, Palette.GOLD if won else Palette.RED, 8)
	fx.add_child(t)
	t.size = t.get_minimum_size()
	t.position = (Vector2(320, 170) - t.size / 2).round()
	UI.pop_in(t)
	await _wait(1.8)
	Session.play_combat()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _ending:
		get_viewport().set_input_as_handled()
		_toggle_pause()


func _toggle_pause() -> void:
	if pause_layer:
		pause_layer.queue_free()
		pause_layer = null
		get_tree().paused = false
		return
	get_tree().paused = true
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 50
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)
	pause_layer.add_child(ResumeKey.new(_toggle_pause))
	var dim := ColorRect.new()
	# tapa la mesa: pausar no sirve para memorizar
	dim.color = Color(Palette.INK, 0.96)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(center)
	var p := UI.panel()
	center.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(170, 0)
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var t := UI.title("PAUSA", 40, Palette.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(UI.button("CONTINUAR", _toggle_pause))
	v.add_child(UI.button("MENU", func():
		get_tree().paused = false
		Session.to_menu()))
	v.add_child(UI.text("El combate volverá a empezar.", Palette.STONE))
