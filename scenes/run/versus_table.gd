extends Control
## Pantalla de VS antes de cada mesa elegida en el mapa: tu personaje contra
## el rival o jefe, las reglas de la mesa y la apuesta. Todo sale de
## Session.run (table_enemy, table_rules...), así que sirve para cualquier
## mesa, también fuera de una run (ver Session.open_table).

const CHIP: Texture2D = preload("res://assets/art/placeholder/icons/chip.png")
const FIGHTER_PX := 3.0
const KIND_COLORS := {"boss": Palette.RED, "phase": Palette.ORANGE, "extra": Palette.PINK,
	"rival": Palette.GOLD, "district": Palette.CYAN}

var run: RoguelikeRun
var enemy: Dictionary
var me: Fighter
var foe: Fighter
var bets: Array[Button] = []
var play: Button
var _halves: Halves
var _vs: Label
var _bubble: Control
var _rules_box: Control
var _bet_box: Control
var _hint: Label
var _busy := false


func _ready() -> void:
	run = Session.run
	enemy = Cast.of(run.table_enemy())
	var hard := run.is_boss_next() or run.is_elite_next()
	var bg := BattleBackground.new()
	add_child(bg)
	bg.set_preset("boss" if hard else "ante%d" % ((run.ante - 1) % 3 + 1), false)
	Audio.play_music("boss" if run.is_boss_next() else "run")
	_build()
	_enter()
	var kind: String = run.table_enemy()["kind"]
	if kind != "dealer":
		Tutorial.step_later(kind, _rules_box, 1.1)
	Tutorial.step_later("bet", _bet_box, 1.15)


func _build() -> void:
	_halves = Halves.new()
	_halves.left = Color(Avatar.current()["bg"])
	_halves.right = enemy["color"]
	add_child(_halves)

	# cabecera: dónde estás, fichas y tiempo
	var head := HBoxContainer.new()
	head.position = Vector2(16, 4)
	head.size = Vector2(608, 26)
	head.add_theme_constant_override("separation", 8)
	add_child(head)
	head.add_child(UI.title(tr("BARRIO %d") % run.ante, 20, Palette.GOLD))
	head.add_child(UI.title(tr(Districts.place(run.ante, run.map, run.map_row, run.map_col)), 20, Palette.CREAM))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var chip := TextureRect.new()
	chip.texture = CHIP
	chip.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	head.add_child(chip)
	UI.display_3d(chip, [chip])
	head.add_child(UI.title(str(GameUnits.amount(run.chips)), 20, Palette.GOLD))
	head.add_child(ClockIcon.new(2))
	head.add_child(UI.title(GameUnits.seconds(run.carried_time + run.bought_time) + " s", 20, Palette.MINT))

	# los dos personajes
	me = Fighter.seat(Avatar.current(), false, FIGHTER_PX)
	me.position = Vector2(14, 26)
	add_child(me)
	foe = Fighter.seat(enemy["spec"], true, FIGHTER_PX)
	foe.position = Vector2(626 - foe.size.x, 26)
	add_child(foe)
	_plate(tr(Avatar.current()["name"]) if Avatar.current()["name"] != "" else Leaderboard.player_name(), "", Palette.CREAM, me)
	_plate(tr(enemy["name"]).to_upper(), tr(enemy["style"]), enemy["color"], foe)

	_vs = UI.title("VS", 80, Palette.GOLD, 10)
	_vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vs.size = Vector2(120, 80)
	_vs.position = Vector2(260, 34)
	_vs.pivot_offset = _vs.size / 2
	add_child(_vs)
	_build_bubble()
	_build_rules()
	_build_bets()

	# pie
	var away := Session.table_back != ""
	var out := UI.button("VOLVER" if away else "MENU", _leave)
	out.position = Vector2(374, 326)
	out.size = Vector2(76, 28)
	add_child(out)
	play = UI.button("JUGAR", _play)
	play.position = Vector2(456, 326)
	play.size = Vector2(168, 28)
	play.add_to_group("gamepad_first")
	add_child(play)
	_refresh_bets()


## Nombre (y carácter) bajo el personaje, por encima del borde de la mesa.
func _plate(title: String, style: String, color: Color, who: Fighter) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.position = Vector2(who.position.x, 185)
	v.size = Vector2(who.size.x, 30)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	for l: Label in ([UI.title(title, 20, color, 6)] + ([UI.text(style, Palette.GOLD)] if style != "" else [])):
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if l.label_settings == null:
			l.add_theme_constant_override("outline_size", 4)
			l.add_theme_color_override("font_outline_color", Palette.INK)
		v.add_child(l)


func _build_bubble() -> void:
	var hello: Array = enemy["hello"]
	var p := UI.panel()
	p.position = Vector2(222, 118)
	p.custom_minimum_size = Vector2(196, 0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	var line := UI.text("\"" + tr(hello[posmod(run.map_row + run.map_col, hello.size())]) + "\"", Palette.CREAM)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD
	line.custom_minimum_size = Vector2(170, 0)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(line)
	_bubble = p


func _box(at: Vector2, sz: Vector2) -> VBoxContainer:
	var p := UI.panel()
	p.position = at
	p.custom_minimum_size = sz
	p.size = sz
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	return v


func _build_rules() -> void:
	var v := _box(Vector2(16, 218), Vector2(350, 134))
	_rules_box = v.get_parent()
	var dims := run.board_dims()
	var facts := "%dx%d" % [dims.x, dims.y]
	if run.board_waves() > 1:
		facts += "  ·  " + tr("%d MESAS SEGUIDAS") % run.board_waves()
	facts += "  ·  " + tr("MINIMO %d PUNTOS") % GameUnits.amount(run.board_target())
	v.add_child(UI.text(facts, Palette.GOLD))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 1)
	scroll.add_child(list)
	for rule in run.table_rules():
		var l := RichTextLabel.new()
		l.fit_content = true
		l.scroll_active = false
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.add_theme_constant_override("line_separation", -4 if UI.big_text else 0)
		l.push_color(KIND_COLORS.get(rule["kind"], Palette.CREAM))
		l.add_text(CardStyle.words(rule["name"]) + ": ")
		l.pop()
		l.push_color(Palette.CREAM)
		l.add_text(CardStyle.words(rule["text"]))
		l.pop()
		list.add_child(l)


func _build_bets() -> void:
	var v := _box(Vector2(374, 218), Vector2(250, 106))
	_bet_box = v.get_parent()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	v.add_child(row)
	row.add_child(UI.text(tr("APOSTAR"), Palette.GOLD))
	row.add_child(UI.text(str(GameUnits.amount(2)), Palette.GOLD))
	var chip := TextureRect.new()
	chip.texture = CHIP
	chip.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(chip)
	_hint = UI.text("", Palette.STONE)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_hint)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 2)
	v.add_child(grid)
	for i in RoguelikeRun.PRIZES.size():
		var b := UI.button("", _bet.bind(i))
		b.text = run.bet_label(i)
		b.custom_minimum_size = Vector2(88 if i % 2 == 0 else 138, 26)
		grid.add_child(b)
		bets.append(b)


## Elige una apuesta; volver a pulsarla la quita.
func _bet(i: int) -> void:
	if _busy or not run.bet(-1 if run.wager == i else i):
		return
	if Session.table_back == "":
		Session.checkpoint()
	me.react("smug" if run.wager >= 0 else "idle", 1.2)
	if run.wager >= 0:
		foe.react("laugh", 1.0)
	_refresh_bets()


func _refresh_bets() -> void:
	var poor := run.chips < 2
	for i in bets.size():
		bets[i].disabled = poor
		bets[i].modulate = Palette.GOLD if run.wager == i and not poor else Color.WHITE
	var on := run.wager >= 0 and not poor
	_hint.text = tr("FALTAN FICHAS") if poor else (tr("APOSTADO") if on else tr("OPCIONAL"))
	_hint.add_theme_color_override("font_color", Palette.MINT if on else Palette.STONE)
	play.text = CardStyle.words(tr("APOSTAR Y JUGAR") if on else tr("JUGAR"))


# --- Animación ------------------------------------------------------------------

## Entran los dos por los lados, chocan y cae el VS.
func _enter() -> void:
	var panels := [_rules_box, _bet_box, _bubble]
	for p: Control in panels:
		p.modulate.a = 0.0
	_vs.modulate.a = 0.0
	var home := [me.position, foe.position]
	me.position.x -= 260
	foe.position.x += 260
	var tw := create_tween().set_parallel()
	tw.tween_property(me, "position", home[0], 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.3)
	tw.tween_property(foe, "position", home[1], 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.3)
	tw.tween_callback(Audio.play_sfx.bind("woosh", -4.0)).set_delay(0.3)
	_vs.scale = Vector2(3, 3)
	tw.tween_property(_vs, "modulate:a", 1.0, 0.1).set_delay(0.6)
	tw.tween_property(_vs, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.6)
	tw.tween_callback(_clash).set_delay(0.8)
	for i in panels.size():
		tw.tween_property(panels[i], "modulate:a", 1.0, 0.18).set_delay(0.75 + 0.08 * i)


func _clash() -> void:
	Audio.play_sfx("match", -4.0, 0.6)
	UI.shake(_halves, 6.0, 0.3)
	UI.burst(self, _vs.position + _vs.size / 2, [Palette.GOLD, Palette.CREAM, enemy["color"]], 24)
	me.react("happy", 1.0)
	foe.react("angry" if run.is_boss_next() or run.is_elite_next() else "smug", 1.4)


func _play() -> void:
	if _busy:
		return
	_busy = true
	me.react("cheer", 2.0)
	foe.react("furious", 2.0)
	Scenes.go("res://scenes/game/game_screen.tscn")


func _leave() -> void:
	if _busy:
		return
	_busy = true
	if Session.table_back != "":
		Scenes.go(Session.table_back)
	else:
		Session.to_menu()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave()


## La pantalla partida en dos por una diagonal, cada mitad del color de uno.
class Halves extends Control:
	var left := Color.WHITE
	var right := Color.WHITE

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# se sale de 640x360 para cubrir también las pantallas de móvil y la sacudida
		var top := Vector2(384, -200)
		var low := Vector2(256, 560)
		var edge := Vector2(5, 0)
		draw_colored_polygon(PackedVector2Array([Vector2(-300, -200), top, low, Vector2(-300, 560)]), Color(left.darkened(0.45), 0.72))
		draw_colored_polygon(PackedVector2Array([top, Vector2(940, -200), Vector2(940, 560), low]), Color(right.darkened(0.45), 0.72))
		draw_colored_polygon(PackedVector2Array([top - edge, top + edge, low + edge, low - edge]), Palette.INK)
		draw_colored_polygon(PackedVector2Array([top - edge * 0.6, top + edge * 0.6, low + edge * 0.6, low - edge * 0.6]), Palette.CREAM)
