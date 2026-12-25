extends Control
## Mapa del piso: una torre que se sube de abajo (inicio) a arriba (jefe, en
## la azotea). Cada planta es una fila de destinos y solo puedes ir a los
## enlazados con donde estás.

const MID_X := 320.0
const STEP_X := 66.0
const STEP_Y := 40.0
const TOP_PAD := 100.0   # cielo y tejado por encima del jefe
const BASE_PAD := 26.0   # de la puerta al suelo
const VIEW_BOTTOM := 338.0
const NODE := 26.0
const ICONS := "res://assets/art/map/"
const CHIP: Texture2D = preload("res://assets/art/placeholder/icons/chip.png")

const INFO := {
	"board": ["MESA", "UNA MESA NORMAL. FICHAS AL GANARLA."],
	"elite": ["MESA DIFICIL", "LLEVA UN EFECTO DE JEFE. DA MUCHAS MAS FICHAS."],
	"event": ["EVENTO", "ALGO PASA EN EL CAMINO. DECIDE BIEN."],
	"shop": ["TIENDA", "COMODINES, CARTAS, EDICIONES Y TIEMPO."],
	"joker": ["COMODIN", "ELIGE 1 DE 3 COMODINES GRATIS."],
	"card": ["CARTA SORPRESA", "UNA CARTA ESPECIAL NUEVA O UNA EDICION PARA TU MAZO."],
	"upgrade": ["MEJORA", "ELIGE 1 DE 3 MEJORAS PERMANENTES."],
	"mystery": ["MISTERIO", "UN EVENTO, UNA MESA DIFICIL O UN COMODIN. A VECES, ALGO LEGENDARIO."],
	"start": ["INICIO", "AQUI EMPIEZA EL BARRIO."],
}
const RESULT_NAMES := {"event": "UN EVENTO", "elite": "UNA MESA DIFICIL",
	"legend_joker": "¡UN COMODIN LEGENDARIO!", "legend_buff": "¡UNA MEJORA LEGENDARIA!"}

var run: RoguelikeRun
var _links: Control
var _t := 0.0
var _busy := false
var stake: Button
var _world: Control
var _ground := 0.0
var _world_h := 0.0
var _scroll := 0.0
var _dragging := false
var _dragged := 0.0
var _intro := true
## Barrio con mapa ilustrado: se recorre de izquierda a derecha en vez de
## subir una torre.
var _horizontal := false
var _sky: Control
var _zone_name: Label
var _zone_kind: Label
var _tut_rule: Control
## Tu personaje, de pie en el sitio donde estás.
var _walker: Avatar


func _ready() -> void:
	run = Session.run
	_sky = MapSky.new()
	add_child(_sky)
	Audio.play_music("hall")
	_build()
	Tutorial.step_later("map")
	Tutorial.step_later("rule", _tut_rule)
	if Tutorial.seen("buff"):
		Tutorial.step_later("done", null, 0.6)


func _build() -> void:
	for c in get_children():
		if not c is MapSky:
			c.queue_free()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	Parallax.register(root, 3.0)

	# cabecera
	var head := HBoxContainer.new()
	head.position = Vector2(20, 8)
	head.size = Vector2(600, 28)
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	_horizontal = Districts.map_texture(run.ante) != null
	_sky.visible = not _horizontal
	head.add_child(UI.title((tr("BARRIO %d · INFINITO") % run.ante) if run.endless else (tr("BARRIO %d/%d") % [run.ante, run.max_antes]), 20, Palette.GOLD))
	head.add_child(UI.title(tr(Districts.name_of(run.ante)), 20, Palette.CREAM))
	var rule := Districts.rule_of(run.ante)
	var rl := UI.text(tr("REGLA: ") + tr(rule[0]), Palette.CYAN)
	rl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rl.mouse_filter = Control.MOUSE_FILTER_PASS
	InfoPopup.attach(rl, func(): return [[tr(rule[0]), Palette.CYAN], [tr(rule[1]), Palette.CREAM]])
	head.add_child(rl)
	_tut_rule = rl
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var chip := TextureRect.new()
	chip.texture = CHIP
	chip.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	head.add_child(chip)
	UI.display_3d(chip, [chip])
	head.add_child(UI.title(str(run.chips), 20, Palette.GOLD))
	head.add_child(ClockIcon.new(2))
	head.add_child(UI.title("%d s" % int(run.carried_time), 20, Palette.MINT))

	# el mundo que se desplaza: la torre, los caminos y los destinos
	var rows: int = run.map.size() - 1
	_ground = TOP_PAD + (rows + 1) * STEP_Y + BASE_PAD
	_world_h = _ground + 36.0
	_world = Control.new()
	_world.size = Vector2(640, _world_h)
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_world)
	root.move_child(_world, 0)
	if _horizontal:
		_world.size = Vector2(Districts.MAP_W, 360)
		var art := TextureRect.new()
		art.texture = Districts.map_texture(run.ante)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_world.add_child(art)
	else:
		var tower := Tower.new()
		tower.rows = rows
		tower.ground = _ground
		tower.reached = run.map_row + 1
		tower.variant = (run.ante - 1) % 5
		tower.seed_value = hash([run.seed_value, run.ante])
		tower.size = _world.size
		_world.add_child(tower)

	_links = Control.new()
	_links.size = _world.size
	_links.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_links.draw.connect(_draw_links)
	_world.add_child(_links)

	# destinos
	var avail := run.choices()
	_add_node(_world, "start", _pos(-1, 0), "visited" if run.map_row >= 0 else "current", -1, -1)
	for r in run.map.size():
		for c in run.map[r].size():
			var state := "future"
			if r <= run.map_row and run.map_path.has([r, c]):
				state = "current" if r == run.map_row else "visited"
			elif r == run.map_row + 1 and avail.has(c):
				state = "available"
			elif r <= run.map_row:
				state = "skipped"
			_add_node(_world, run.map[r][c]["kind"], _pos(r, c), state, r, c)

	# tu personaje, en el sitio donde estás
	_walker = Avatar.make(Avatar.current(), "walker", 2.0)
	_walker.position = _walker_pos(run.map_row, run.map_col if run.map_row >= 0 else 0)
	_world.add_child(_walker)

	# franja oscura bajo la cabecera para que se lea sobre el cielo
	var band := ColorRect.new()
	band.color = Color(Palette.INK, 0.55)
	band.size = Vector2(640, 34)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(band)
	root.move_child(band, 1)
	_place_camera()

	# el sitio que miras, en grande (como el rótulo de una zona en el mapa)
	if _horizontal:
		var tag := UI.panel()
		tag.position = Vector2(20, 282)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(tag)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tag.add_child(tv)
		_zone_name = UI.title("", 20, Palette.GOLD)
		tv.add_child(_zone_name)
		_zone_kind = UI.text("", Palette.CREAM)
		tv.add_child(_zone_kind)
		_show_zone(-2, 0)

	# pie
	var foot := HBoxContainer.new()
	foot.position = Vector2(20, 330)
	foot.size = Vector2(600, 22)
	foot.add_theme_constant_override("separation", 6)
	root.add_child(foot)
	foot.add_child(UI.button("MENU", Session.to_menu))
	stake = UI.button("", _cycle_bet)
	stake.icon = CHIP
	stake.disabled = run.chips < 2 and run.wager < 0
	_refresh_bet()
	stake.tooltip_text = tr("Próxima mesa · pulsa para cambiar o cancelar")
	foot.add_child(stake)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp2)
	foot.add_child(UI.button("MAZO Y COMODINES", func(): Scenes.go("res://scenes/run/hall.tscn")))


func _refresh_bet() -> void:
	stake.text = tr("Apuesta") + " 2"
	stake.modulate = Color.WHITE
	if run.wager >= 0:
		stake.text += "  " + run.bet_label()
		stake.modulate = Palette.GOLD

func _cycle_bet() -> void:
	if not _busy and run.bet(-1 if run.wager == 3 or run.chips < 2 else run.wager + 1):
		Session.checkpoint()
		_refresh_bet()

func _walker_pos(r: int, c: int) -> Vector2:
	return _pos(r, c) + Vector2(-12 - NODE / 2, -34)


func _pos(r: int, c: int) -> Vector2:
	var n: int = 1 if r < 0 else run.map[r].size()
	if _horizontal:
		# a lo largo del paseo, de la estación (izquierda) al jefe (derecha)
		var x := 70.0 + (r + 1) * (Districts.MAP_W - 160.0) / run.map.size()
		var y := Districts.path_y(x) + (c - (n - 1) / 2.0) * 50.0
		return Vector2(x, clampf(y, 72.0, 270.0)).round()
	return Vector2(MID_X + (c - (n - 1) / 2.0) * STEP_X, _ground - BASE_PAD - (r + 1) * STEP_Y).round()


## Límites del desplazamiento: si la torre cabe, queda apoyada abajo.
func _scroll_range() -> Vector2:
	if _horizontal:
		return Vector2(640.0 - Districts.MAP_W, 0.0)
	var lo := VIEW_BOTTOM - _world_h
	return Vector2(lo, maxf(lo, 0.0))


func _set_scroll(v: float) -> void:
	var lim := _scroll_range()
	_scroll = clampf(v, lim.x, lim.y)
	if _world and _horizontal:
		_world.position = Vector2(round(_scroll), 0)
	elif _world:
		_world.position.y = round(_scroll)


## El mando pide ver un destino que queda fuera: se desplaza la torre.
func gamepad_reveal(c: Control) -> void:
	if _horizontal:
		var x := c.get_global_rect().get_center().x
		if x < 80.0 or x > 560.0:
			_set_scroll(_scroll + (320.0 - x))
		return
	var y := c.get_global_rect().get_center().y
	if y < 60.0 or y > 300.0:
		_set_scroll(_scroll + (180.0 - y))


## Al entrar en una torre nueva la cámara baja del jefe a la puerta; si no,
## se centra en la planta donde estás.
func _place_camera() -> void:
	var here := _pos(run.map_row, run.map_col if run.map_row >= 0 else 0)
	var target := (260.0 - here.x) if _horizontal else (190.0 - here.y)
	if _intro and run.map_row < 0 and _scroll_range().x < _scroll_range().y:
		# al llegar al barrio, la cámara va del jefe (al fondo) a la salida
		_set_scroll(_scroll_range().x if _horizontal else _scroll_range().y)
		var tw := create_tween()
		tw.tween_interval(0.35)
		tw.tween_method(_set_scroll, _scroll, target, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_set_scroll(target)
	_intro = false


func _add_node(root: Control, kind: String, at: Vector2, state: String, r: int, c: int) -> void:
	var n := MapNode.new()
	n.kind = kind
	n.state = state
	n.icon = load(ICONS + kind + ".png")
	n.position = at - Vector2(NODE, NODE) / 2
	root.add_child(n)
	InfoPopup.attach(n, func(): return _info(kind, state, r, c))
	if _horizontal:
		n.mouse_entered.connect(_show_zone.bind(r, c))
		n.focus_entered.connect(_show_zone.bind(r, c))
		n.mouse_exited.connect(_show_zone.bind(-2, 0))
		if state in ["available", "current"] or kind == "boss" or r < 0:
			var l := UI.text(tr(Districts.place(run.ante, run.map, r, c)), Palette.CREAM if state != "current" else Palette.GOLD)
			l.add_theme_constant_override("outline_size", 4)
			l.add_theme_color_override("font_outline_color", Palette.INK)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size = Vector2(120, 10)
			l.position = at + Vector2(-60, NODE / 2 + 1)
			root.add_child(l)
	if state == "available":
		if kind in ["board", "elite", "boss"]:
			var reward := UI.text("+%d" % (RoguelikeRun.BOARD_CHIPS + (0 if kind == "board" else 5)), Palette.GOLD)
			reward.position = Vector2(NODE - 5, -4)
			reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
			n.add_child(reward)
		n.pressed.connect(_choose.bind(c))
		n.add_to_group("gamepad_first")


## Rótulo grande del sitio que miras; sin ninguno, dónde estás.
func _show_zone(r: int, c: int) -> void:
	if _zone_name == null:
		return
	if r == -2:
		r = run.map_row
		c = run.map_col if r >= 0 else 0
	var kind := "start" if r < 0 else String(run.map[r][c]["kind"])
	_zone_name.text = tr(Districts.place(run.ante, run.map, r, c))
	var what := tr("JEFE") if kind == "boss" else tr(INFO[kind][0])
	var rv := run.rival_at(r, c)
	if rv != "":
		what += "  ·  VS " + Rival.ROSTER[rv]["name"]
	if r == run.map_row and (r < 0 or c == run.map_col):
		what = tr("ESTAS AQUI")
	_zone_kind.text = what
	UI.bump(_zone_name)


func _info(kind: String, state: String, r := -1, c := 0) -> Array:
	var lines: Array
	if kind == "boss":
		var b := run.current_boss()
		lines = [[tr("JEFE: ") + tr(Catalog.BOSSES[b]["name"]).to_upper(), Palette.RED], [tr(Catalog.BOSSES[b]["desc"]), Palette.CREAM]]
		var extra := run.current_boss_extra()
		if extra != "":
			lines.append([tr("Y ADEMAS: ") + tr(Catalog.BOSSES[extra]["desc"]), Palette.PINK])
	else:
		lines = [[tr(INFO[kind][0]), Palette.GOLD], [tr(INFO[kind][1]), Palette.CREAM]]
	if _horizontal:
		lines.push_front([tr(Districts.place(run.ante, run.map, r, c)), Palette.CYAN])
	var rv := run.rival_at(r, c)
	if rv != "":
		var rd: Dictionary = Rival.ROSTER[rv]
		lines.append([tr("RIVAL: ") + rd["name"] + " (" + tr(rd["style"]) + ")", rd["color"]])
		lines.append([tr("JUEGA EN TU MESA Y SE LLEVA LAS PAREJAS QUE ACIERTE. MINIMO DE PUNTOS MAS BAJO."), Palette.PARCHMENT])
	if state == "available":
		lines.append([tr("CLIC PARA IR") if not Session.mobile else tr("TOCA PARA IR"), Palette.MINT])
	return lines


func _choose(c: int) -> void:
	if _dragged > 6.0:
		return
	if _busy or not run.choose_node(c):
		return
	_busy = true
	Session.checkpoint()
	InfoPopup.hide_for(InfoPopup._target, true)
	Audio.play_sfx("deal", -4.0)
	# tu personaje camina hasta allí
	if _walker:
		_walker.walking = true
		var tw := _walker.create_tween()
		tw.tween_property(_walker, "position", _walker_pos(run.map_row, c), 0.55).set_trans(Tween.TRANS_SINE)
		await tw.finished
		_walker.walking = false
	if run.mystery_result != "":
		# la interrogación se destapa antes de llevarte a su destino
		Audio.play_sfx("woah", -6.0)
		await _banner(tr("LA ? ERA ") + tr(RESULT_NAMES[run.mystery_result]), Palette.ORCHID)
	if run.phase == RoguelikeRun.Phase.MAP and not run.reveal.is_empty():
		_show_reveal()
		return
	Session.continue_run()


func _banner(text: String, col: Color) -> void:
	var t := UI.title(text, 40, col, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size = Vector2(640, 0)
	t.position = Vector2(0, 150)
	t.pivot_offset = Vector2(320, 20)
	add_child(t)
	UI.pop_in(t)
	await get_tree().create_timer(1.1).timeout


## Carta sorpresa: se enseña aquí mismo y se sigue en el mapa.
func _show_reveal() -> void:
	var dim := ColorRect.new()
	dim.color = Color(Palette.INK, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(300, 0)
	panel.add_child(v)
	var t := UI.title("¡CARTA SORPRESA!", 40, Palette.MINT, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(96, 128)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(holder)
	var cv := CardView.from_data(run.reveal["card"], true)
	cv.scale = Vector2(2, 2)
	cv.position = cv.card_size() / 2.0  # escala sobre el centro
	cv.interactive = false
	holder.add_child(cv)
	InfoPopup.attach(cv, InfoPopup.deck_card_info.bind(run.reveal["card"]))
	var l := UI.text(run.reveal["text"].to_upper(), Palette.CREAM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(l)
	var ok := UI.button("CONTINUAR", func():
		_busy = false
		_build())
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ok)
	UI.pop_in(panel)
	Audio.play_sfx("wow", -4.0)


func _process(delta: float) -> void:
	_t += delta
	if _links:
		_links.queue_redraw()


func _draw_links() -> void:
	var path: Array = [[-1, 0]]
	path.append_array(run.map_path)
	var avail := run.choices()
	for r in range(-1, run.map.size() - 1):
		var count: int = 1 if r < 0 else run.map[r].size()
		for c in count:
			var links: Array = range(run.map[0].size()) if r < 0 else run.map[r][c]["links"]
			for l in links:
				var a := _pos(r, c)
				var b := _pos(r + 1, l)
				var walked := path.has([r, c]) and path.has([r + 1, l]) and path.find([r + 1, l]) == path.find([r, c]) + 1
				var here: bool = r == run.map_row and c == (run.map_col if r >= 0 else 0) and avail.has(l)
				if walked:
					_links.draw_line(a, b, Palette.GOLD, 2.0)
				elif here:
					# caminos que puedes tomar: rayas que avanzan
					var dir := (b - a).normalized()
					var len := a.distance_to(b)
					var off := fmod(_t * 18.0, 8.0)
					var s := off
					while s < len:
						_links.draw_line(a + dir * s, a + dir * minf(s + 4.0, len), Palette.CREAM, 2.0)
						s += 8.0
				else:
					_links.draw_line(a, b, Color(Palette.PARCHMENT, 0.28), 2.0)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Session.to_menu()
		return
	# subir y bajar por la torre: rueda o arrastrar
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
			_set_scroll(_scroll + 24.0)
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
			_set_scroll(_scroll - 24.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed:
				_dragged = 0.0
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var dy := mm.relative.x if _horizontal else mm.relative.y
		_dragged += absf(dy)
		_set_scroll(_scroll + dy)


## Un destino del mapa: disco con su icono. Los disponibles laten.
class MapNode extends Control:
	signal pressed
	var kind := ""
	var state := "future"
	var icon: Texture2D
	var _t := randf() * TAU
	var _hover := false

	func _init() -> void:
		size = Vector2(26, 26)
		custom_minimum_size = size
		pivot_offset = size / 2
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _ready() -> void:
		mouse_entered.connect(func():
			_hover = true
			if state == "available" and not Session.mobile:
				Audio.ui("hover"))
		mouse_exited.connect(func(): _hover = false)
		if state == "future" or state == "skipped":
			modulate = Color(1, 1, 1, 0.45 if state == "skipped" else 0.7)

	func _process(delta: float) -> void:
		_t += delta
		if state == "available":
			var s := 1.0 + (0.18 if _hover else 0.08 * (0.5 + 0.5 * sin(_t * 5.0)))
			scale = Vector2(s, s)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if state == "available" and event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit()

	func _draw() -> void:
		var c := size / 2
		var boss := kind == "boss"
		var r := 13.0 if not boss else 15.0
		var fill := Palette.NIGHT
		var ring := Palette.DUSK
		match state:
			"available":
				fill = Palette.PLUM
				ring = Palette.CREAM
			"current":
				fill = Palette.PLUM
				ring = Palette.GOLD
			"visited":
				fill = Palette.INK
				ring = Palette.AMBER
		if boss:
			ring = Palette.RED if state != "visited" else ring
		draw_circle(c, r + 1.0, Palette.INK)
		draw_circle(c, r, ring)
		draw_circle(c, r - 2.0, fill)
		if icon:
			draw_texture(icon, (c - icon.get_size() / 2).round())
		if state == "current":
			# marcador: un rombo dorado encima
			var y: float = -4.0 + round(sin(_t * 4.0) * 1.5)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r + y - 6), c + Vector2(3, -r + y - 3), c + Vector2(0, -r + y), c + Vector2(-3, -r + y - 3)]), Palette.GOLD)



## Cielo de día con nubes, montes y pinos al fondo (fijo, no se desplaza).
class MapSky extends Control:
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var top := Color("#7d9fa8")
		var low := Color("#c8d5c6")
		for y in range(0, 360, 4):
			draw_rect(Rect2(0, y, 640, 4), top.lerp(low, clampf(y / 280.0, 0.0, 1.0)))
		var r := RandomNumberGenerator.new()
		r.seed = 7
		for i in 7:  # nubes: montones de círculos
			var c := Vector2(r.randf_range(0, 640), r.randf_range(40, 190))
			var w := r.randf_range(30, 70)
			for j in 6:
				var o := Vector2(r.randf_range(-w, w), r.randf_range(-6, 4))
				var rad := r.randf_range(8, 16)
				draw_circle(c + o + Vector2(0, 3), rad, Color("#a9bcbc", 0.5))
				draw_circle(c + o, rad, Color("#eef2e6", 0.75))
		_hills(250.0, Color("#8fa5a6"), 3, 40.0, r)
		_hills(282.0, Color("#6f8c6a"), 5, 26.0, r)
		for i in 18:  # pinos
			var x := r.randf_range(0, 640)
			if x > 180 and x < 460:
				continue
			_pine(Vector2(x, r.randf_range(282, 300)), r.randf_range(14, 26), Color("#3f5f45"))
		draw_rect(Rect2(0, 300, 640, 60), Color("#5d7d50"))

	func _hills(base: float, col: Color, n: int, amp: float, r: RandomNumberGenerator) -> void:
		var pts := PackedVector2Array([Vector2(0, 360)])
		var ph := r.randf() * TAU
		for x in range(0, 644, 4):
			pts.append(Vector2(x, base - amp * (0.5 + 0.5 * sin(x / 640.0 * TAU * n * 0.5 + ph)) * (0.6 + 0.4 * sin(x * 0.031 + ph))))
		pts.append(Vector2(640, 360))
		draw_colored_polygon(pts, col)

	func _pine(at: Vector2, h: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -h), at + Vector2(h * 0.32, 0), at + Vector2(-h * 0.32, 0)]), col)
		draw_rect(Rect2(at.x - 1, at.y, 2, 3), Color("#4a3b2c"))


## La torre de frente, en pixel art: sillares de piedra de varios tonos,
## hiedra, ventanas con arco (encendidas en las plantas que ya has subido),
## cornisas, puerta de madera con herrajes y una azotea distinta en cada torre.
class Tower extends Control:
	const LEFT := 212.0
	const RIGHT := 428.0
	const STONES := ["#9c9584", "#a8a08c", "#8d877a", "#b3a88f", "#958c78", "#a39a86", "#877f70"]
	const MORTAR := Color("#4b4640")
	const OUTLINE := Color("#2a2420")
	const LEAF := [Color("#3e6b2e"), Color("#58873a"), Color("#77a34a"), Color("#2f5226")]
	var rows := 3
	var ground := 300.0
	var reached := 0
	var variant := 0
	var seed_value := 1
	var _r := RandomNumberGenerator.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func level_y(l: int) -> float:  # 0 = puerta, rows + 1 = azotea
		return ground - BASE_PAD - l * STEP_Y

	func _draw() -> void:
		_r.seed = seed_value
		var boss_y := level_y(rows + 1)
		var wall_top := boss_y + 16.0
		_ground_strip()
		# muro
		draw_rect(Rect2(LEFT - 1, wall_top, RIGHT - LEFT + 2, ground - wall_top), OUTLINE)
		_bricks(Rect2(LEFT, wall_top, RIGHT - LEFT, ground - wall_top))
		# volumen: luz a la izquierda, sombra a la derecha
		draw_rect(Rect2(LEFT, wall_top, 3, ground - wall_top), Color(1, 1, 0.9, 0.10))
		for i in 4:
			draw_rect(Rect2(RIGHT - 6 * (i + 1), wall_top, 6, ground - wall_top), Color(0.1, 0.05, 0.1, 0.07))
		_cracks(wall_top)
		# cornisas entre plantas
		for l in rows + 1:
			var cy := level_y(l) - STEP_Y / 2.0
			_ledge(cy, LEFT - 4, RIGHT + 4)
		# ventanas
		for l in range(1, rows + 1):
			var y := level_y(l) - 11
			var lit := l <= reached
			var side := _r.randi_range(0, 2)
			if side != 1:
				_window(Vector2(LEFT + 10, y), lit, _r.randi_range(0, 2))
			if side != 0:
				_window(Vector2(RIGHT - 22, y), lit, _r.randi_range(0, 2))
		_door()
		_top(wall_top)
		_ivy(wall_top)

	# --- piezas ---

	func _stone_col() -> Color:
		return Color(STONES[_r.randi_range(0, STONES.size() - 1)]).darkened(_r.randf_range(0.0, 0.08))

	func _bricks(area: Rect2) -> void:
		draw_rect(area, MORTAR)
		var y := area.position.y
		var row := 0
		while y < area.end.y:
			var h := minf(8.0, area.end.y - y)
			var x := area.position.x - (0.0 if row % 2 == 0 else 7.0)
			while x < area.end.x:
				var w := float(_r.randi_range(10, 20))
				var bx := maxf(x, area.position.x)
				var bw := minf(x + w, area.end.x) - bx - 1.0
				if bw > 1.0:
					var col := _stone_col()
					draw_rect(Rect2(bx, y, bw, h - 1.0), col)
					draw_rect(Rect2(bx, y, bw, 1), col.lightened(0.18))
					draw_rect(Rect2(bx, y + h - 2.0, bw, 1), col.darkened(0.18))
					if _r.randf() < 0.08:  # musgo
						draw_rect(Rect2(bx + _r.randi_range(0, int(bw) - 1), y + h - 3.0, 3, 2), LEAF[3].lightened(0.1))
				x += w
			y += 8.0
			row += 1

	func _cracks(wall_top: float) -> void:
		for i in 2 + variant:
			var p := Vector2(_r.randf_range(LEFT + 30, RIGHT - 30), _r.randf_range(wall_top + 10, ground - 40))
			for j in _r.randi_range(6, 12):
				var q := p + Vector2(_r.randi_range(-3, 3), _r.randi_range(2, 5))
				draw_line(p, q, OUTLINE, 1.0)
				p = q

	func _ledge(y: float, x0: float, x1: float) -> void:
		draw_rect(Rect2(x0, y - 1, x1 - x0, 6), OUTLINE)
		var x := x0 + 1
		while x < x1 - 1:
			var w := minf(float(_r.randi_range(12, 22)), x1 - 1 - x)
			var col := Color(STONES[3]).lightened(_r.randf_range(0.0, 0.12))
			draw_rect(Rect2(x, y, w - 1, 4), col)
			draw_rect(Rect2(x, y, w - 1, 1), col.lightened(0.2))
			x += w
		draw_rect(Rect2(x0 + 1, y + 5, x1 - x0 - 2, 2), Color(0, 0, 0, 0.22))

	func _arch(c: Vector2, w: float, h: float, col: Color) -> void:
		draw_rect(Rect2(c.x - w / 2, c.y, w, h), col)
		draw_circle(Vector2(c.x, c.y), w / 2, col)

	func _window(at: Vector2, lit: bool, kind: int) -> void:
		var c := at + Vector2(6, 4)
		# marco de piedra
		_arch(c, 16, 14, Color(STONES[3]).lightened(0.05))
		_arch(c, 14, 13, OUTLINE)
		var glass := Color("#ffcf6b") if lit else Color("#1b1622")
		_arch(c + Vector2(0, 1), 10, 11, glass)
		if lit:
			_arch(c + Vector2(0, 3), 6, 8, Color("#fff0b8"))
		match kind:
			0:  # rejas
				for i in 3:
					draw_line(Vector2(c.x - 3 + i * 3, c.y - 4), Vector2(c.x - 3 + i * 3, c.y + 12), Color("#3a3530"), 1.0)
				draw_line(Vector2(c.x - 5, c.y + 4), Vector2(c.x + 5, c.y + 4), Color("#3a3530"), 1.0)
			1:  # contraventana de madera medio abierta
				draw_rect(Rect2(c.x - 5, c.y - 2, 4, 14), Color("#6b4a2c"))
				draw_line(Vector2(c.x - 4, c.y - 1), Vector2(c.x - 4, c.y + 11), Color("#4f341d"), 1.0)
			_:
				draw_line(Vector2(c.x, c.y - 5), Vector2(c.x, c.y + 12), OUTLINE, 1.0)
		draw_rect(Rect2(c.x - 9, c.y + 13, 18, 3), Color(STONES[3]).lightened(0.1))
		draw_rect(Rect2(c.x - 9, c.y + 16, 18, 1), Color(0, 0, 0, 0.3))

	func _door() -> void:
		var c := Vector2(MID_X, ground - 28)
		_arch(c, 38, 28, OUTLINE)
		# dovelas del arco
		for i in 9:
			var a := PI + PI * i / 8.0
			var p := c + Vector2(cos(a), sin(a)) * 17.0
			draw_rect(Rect2(p.x - 3, p.y - 3, 6, 6), Color(STONES[i % STONES.size()]).lightened(0.08))
			draw_rect(Rect2(p.x - 3, p.y - 3, 6, 6), OUTLINE, false, 1.0)
		var wood := Color("#7a5232")
		_arch(c + Vector2(0, 1), 28, 27, wood)
		for i in 4:
			draw_line(Vector2(c.x - 10 + i * 7, c.y - 12), Vector2(c.x - 10 + i * 7, ground), Color("#5a3a20"), 1.0)
		for hy in [c.y - 4, c.y + 16]:
			draw_rect(Rect2(c.x - 14, hy, 22, 3), Color("#3b3838"))
			draw_rect(Rect2(c.x - 14, hy, 22, 1), Color("#5b5856"))
		draw_arc(Vector2(c.x + 8, c.y + 8), 2.5, 0, TAU, 10, Color("#3b3838"), 1.0)
		# escalones
		draw_rect(Rect2(c.x - 24, ground - 2, 48, 4), Color(STONES[1]))
		draw_rect(Rect2(c.x - 28, ground + 2, 56, 4), Color(STONES[4]))
		draw_rect(Rect2(c.x - 28, ground + 6, 56, 1), Color(0, 0, 0, 0.25))

	func _ground_strip() -> void:
		var g := ground
		draw_rect(Rect2(0, g, 640, 36), Color("#5d7d50"))
		draw_rect(Rect2(0, g, 640, 3), Color("#77a34a"))
		# camino de losas desde la puerta
		for i in 6:
			var y := g + 8 + i * 5
			var w := 14 + i * 3
			draw_rect(Rect2(MID_X - w / 2.0 + _r.randi_range(-2, 2), y, w, 4), Color("#b8ad95").darkened(_r.randf_range(0, 0.15)))
		# hierba y piedras
		for i in 70:
			var x := _r.randf_range(0, 640)
			draw_rect(Rect2(x, g - _r.randi_range(1, 5), 1, 5), LEAF[_r.randi_range(0, 3)])
		for i in 10:
			var x := _r.randf_range(LEFT - 70, RIGHT + 70)
			if absf(x - MID_X) < 34:
				continue
			var rr := _r.randf_range(4, 9)
			var p := Vector2(x, g + _r.randf_range(-2, 6))
			var rc := Color(STONES[_r.randi_range(0, 6)]).darkened(0.1)
			var box := Rect2(p.x - rr, p.y - rr * 0.7, rr * 2, rr * 1.2).abs()
			draw_rect(box.grow(1), OUTLINE)
			draw_rect(box, rc)
			draw_rect(Rect2(box.position.x + 1, box.position.y, box.size.x - 2, 2), rc.lightened(0.2))
			draw_rect(Rect2(box.position.x + 2, box.position.y, box.size.x * 0.5, 2), LEAF[1])
			draw_rect(Rect2(box.position.x, box.end.y - 2, box.size.x, 2), rc.darkened(0.25))

	func _merlons(x0: float, x1: float, y: float, h: float) -> void:
		var w := 14.0
		var x := x0
		var i := 0
		while x + w <= x1 + 0.5:
			if i % 2 == 0:
				draw_rect(Rect2(x - 1, y - h - 1, w + 2, h + 1), OUTLINE)
				_bricks(Rect2(x, y - h, w, h))
			x += w
			i += 1

	func _top(wall_top: float) -> void:
		var x0 := LEFT - 10
		var x1 := RIGHT + 10
		# matacanes: ménsulas bajo el parapeto
		var x := x0 + 4
		while x < x1 - 8:
			draw_rect(Rect2(x - 1, wall_top - 1, 8, 9), OUTLINE)
			draw_rect(Rect2(x, wall_top, 6, 7), Color(STONES[2]))
			draw_rect(Rect2(x, wall_top, 6, 1), Color(STONES[3]))
			x += 14
		# parapeto
		draw_rect(Rect2(x0 - 1, wall_top - 13, x1 - x0 + 2, 14), OUTLINE)
		_bricks(Rect2(x0, wall_top - 12, x1 - x0, 12))
		match variant:
			0:  # sin tejado: solo almenas
				_merlons(x0, x1, wall_top - 12, 10)
			1:  # almenas y torrecilla en la esquina
				_merlons(x0, x1, wall_top - 12, 10)
				var tx := LEFT + 4
				draw_rect(Rect2(tx - 1, wall_top - 52, 46, 41), OUTLINE)
				_bricks(Rect2(tx, wall_top - 51, 44, 40))
				_window(Vector2(tx + 16, wall_top - 44), reached > rows, 2)
				_merlons(tx - 4, tx + 48, wall_top - 52, 9)
			2:  # tejado cónico
				_roof(Vector2(MID_X, wall_top - 12), 210.0, 78.0, Color("#7a3f2a"), false)
			3:  # almenas con bandera
				_merlons(x0, x1, wall_top - 12, 10)
				draw_rect(Rect2(RIGHT - 30, wall_top - 74, 2, 62), Color("#4a3b2c"))
				var fy := wall_top - 74 + sin(Time.get_ticks_msec() * 0.0) * 0.0
				draw_colored_polygon(PackedVector2Array([Vector2(RIGHT - 28, fy), Vector2(RIGHT + 4, fy + 6), Vector2(RIGHT - 28, fy + 14)]), Palette.RED)
				draw_rect(Rect2(RIGHT - 28, fy + 6, 10, 2), Palette.GOLD)
			_:  # torre del final: cono de pizarra con aguja dorada
				_roof(Vector2(MID_X, wall_top - 12), 214.0, 96.0, Color("#3d4757"), false)
				draw_rect(Rect2(MID_X - 1, wall_top - 124, 2, 18), Palette.GOLD)
				draw_circle(Vector2(MID_X, wall_top - 125), 2.5, Palette.GOLD)

	## Tejado de tejas. Si "broken", la mitad derecha deja ver las vigas.
	func _roof(base: Vector2, w: float, h: float, col: Color, broken: bool) -> void:
		var apex := Vector2(base.x, base.y - h)
		var l := Vector2(base.x - w / 2, base.y)
		var rr := Vector2(base.x + w / 2, base.y)
		draw_colored_polygon(PackedVector2Array([apex + Vector2(0, -2), l + Vector2(-3, 1), rr + Vector2(3, 1)]), OUTLINE)
		draw_colored_polygon(PackedVector2Array([apex, l, rr]), col.darkened(0.35))
		# hileras de tejas
		var rows_n := int(h / 5)
		for i in rows_n:
			var t := float(i + 1) / rows_n
			var y := apex.y + h * t
			var half := w / 2 * t
			var x := base.x - half
			var off := 0.0 if i % 2 == 0 else 3.0
			x += off
			while x < base.x + half - 2:
				if broken and x > base.x + 6 and _r.randf() < 0.55 + 0.4 * (1.0 - t):
					x += 6
					continue
				var c := col.darkened(_r.randf_range(0.0, 0.2)).lightened(0.12 * (1.0 - t))
				draw_rect(Rect2(x, y - 4, 5, 4), c)
				draw_rect(Rect2(x, y - 1, 5, 1), c.darkened(0.3))
				x += 6
		if broken:  # vigas a la vista
			var beam := Color("#6b4a2c")
			for i in 4:
				var t := 0.3 + i * 0.22
				draw_line(apex.lerp(rr, t * 0.2), Vector2(base.x + w * 0.12 * (i + 1), base.y), beam, 2.0)
			draw_line(apex, rr, beam, 3.0)
			draw_line(apex + Vector2(4, 14), apex + Vector2(46, 4), beam, 2.0)
		draw_line(apex, l, col.darkened(0.5), 2.0)
		draw_rect(Rect2(apex.x - 3, apex.y - 6, 6, 6), Color("#5a5a5a"))

	func _ivy(wall_top: float) -> void:
		for i in 4 + variant:
			var x := _r.randf_range(LEFT + 4, RIGHT - 4)
			var from_top := _r.randf() < 0.6
			var y := wall_top - 8 if from_top else ground
			var len := _r.randf_range(50, 150)
			var step := 3.0 if from_top else -3.0
			var walked := 0.0
			while walked < len:
				var nx := clampf(x + _r.randi_range(-1, 1), LEFT + 2, RIGHT - 2)
				draw_line(Vector2(x, y), Vector2(nx, y + step), LEAF[3], 1.0)
				for k in 2:
					if _r.randf() < 0.8:
						var lc: Color = LEAF[_r.randi_range(0, 2)]
						var side := -4.0 if k == 0 else 1.0
						draw_rect(Rect2(nx + side, y - 1, 3, 3), lc)
						draw_rect(Rect2(nx + side, y - 1, 1, 1), lc.lightened(0.25))
				x = nx
				y += step
				walked += 3.0
