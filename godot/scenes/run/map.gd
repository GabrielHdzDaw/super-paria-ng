extends Control
## Mapa del ante: de izquierda a derecha, del inicio al jefe. Cada columna es
## una fila de destinos y solo puedes ir a los enlazados con donde estás.

const X0 := 46.0
const STEP_X := 91.0
const MID_Y := 178.0
const STEP_Y := 70.0
const NODE := 26.0
const ICONS := "res://assets/art/map/"
const CHIP: Texture2D = preload("res://assets/art/placeholder/icons/chip.png")

const INFO := {
	"board": ["MESA", "UNA MESA NORMAL. FICHAS AL GANARLA."],
	"elite": ["MESA DIFICIL", "LLEVA UN EFECTO DE JEFE. MAS FICHAS Y ELIGES UN COMODIN."],
	"event": ["EVENTO", "ALGO PASA EN EL CAMINO. DECIDE BIEN."],
	"shop": ["TIENDA", "COMODINES, CARTAS, EDICIONES Y TIEMPO."],
	"joker": ["COMODIN", "ELIGE 1 DE 3 COMODINES GRATIS."],
	"card": ["CARTA SORPRESA", "UNA CARTA ESPECIAL NUEVA O UNA EDICION PARA TU MAZO."],
	"upgrade": ["MEJORA", "ELIGE 1 DE 3 MEJORAS PERMANENTES."],
	"mystery": ["MISTERIO", "CASI SIEMPRE UN EVENTO O UNA MESA DIFICIL. A VECES, UN COMODIN O UNA MEJORA LEGENDARIOS."],
	"start": ["INICIO", "AQUI EMPIEZA EL ANTE."],
}
const RESULT_NAMES := {"event": "UN EVENTO", "elite": "UNA MESA DIFICIL",
	"legend_joker": "¡UN COMODIN LEGENDARIO!", "legend_buff": "¡UNA MEJORA LEGENDARIA!"}

var run: RoguelikeRun
var _links: Control
var _t := 0.0
var _busy := false


func _ready() -> void:
	run = Session.run
	add_child(BattleBackground.new("ante%d" % mini(run.ante, 3)))
	Audio.play_music("hall")
	_build()


func _build() -> void:
	for c in get_children():
		if not c is BattleBackground:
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
	head.add_child(UI.title((tr("ANTE %d · INFINITO") % run.ante) if run.endless else ("ANTE %d/%d" % [run.ante, run.max_antes]), 20, Palette.GOLD))
	head.add_child(UI.title("ELIGE TU CAMINO", 20, Palette.CREAM))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var chip := TextureRect.new()
	chip.texture = CHIP
	chip.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	head.add_child(chip)
	head.add_child(UI.title(str(run.chips), 20, Palette.GOLD))
	head.add_child(ClockIcon.new(2))
	head.add_child(UI.title("%d s" % int(run.carried_time), 20, Palette.MINT))

	# tablero oscuro detras del mapa para que se lean los destinos
	var board := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Palette.INK, 0.82)
	sb.border_color = Color(Palette.PARCHMENT, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	board.add_theme_stylebox_override("panel", sb)
	board.position = Vector2(14, 40)
	board.size = Vector2(612, 254)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(board)

	_links = Control.new()
	_links.set_anchors_preset(Control.PRESET_FULL_RECT)
	_links.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_links.draw.connect(_draw_links)
	root.add_child(_links)

	# destinos
	var avail := run.choices()
	_add_node(root, "start", _pos(-1, 0), "visited" if run.map_row >= 0 else "current", -1, -1)
	for r in run.map.size():
		for c in run.map[r].size():
			var state := "future"
			if r <= run.map_row and run.map_path.has([r, c]):
				state = "current" if r == run.map_row else "visited"
			elif r == run.map_row + 1 and avail.has(c):
				state = "available"
			elif r <= run.map_row:
				state = "skipped"
			_add_node(root, run.map[r][c]["kind"], _pos(r, c), state, r, c)

	# leyenda
	var legend := HFlowContainer.new()
	legend.position = Vector2(14, 300)
	legend.size = Vector2(616, 0)
	legend.add_theme_constant_override("h_separation", 5)
	legend.add_theme_constant_override("v_separation", 2)
	root.add_child(legend)
	for k in ["board", "elite", "event", "shop", "joker", "card", "upgrade", "mystery"]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 3)
		var ic := TextureRect.new()
		ic.texture = load(ICONS + k + ".png")
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		h.add_child(ic)
		var l := UI.text(INFO[k][0], Palette.PARCHMENT)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		legend.add_child(h)

	# pie
	var foot := HBoxContainer.new()
	foot.position = Vector2(20, 330)
	foot.size = Vector2(600, 22)
	foot.add_theme_constant_override("separation", 6)
	root.add_child(foot)
	foot.add_child(UI.button("MENU", Session.to_menu))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp2)
	var boss := run.current_boss()
	var bl := UI.text(tr("JEFE DEL ANTE: ") + tr(Catalog.BOSSES[boss]["name"]).to_upper(), Palette.PINK)
	bl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(bl)
	foot.add_child(UI.button("MAZO Y COMODINES", func(): Scenes.go("res://scenes/run/hall.tscn")))


func _pos(r: int, c: int) -> Vector2:
	var n: int = 1 if r < 0 else run.map[r].size()
	return Vector2(X0 + (r + 1) * STEP_X, MID_Y + (c - (n - 1) / 2.0) * STEP_Y).round()


func _add_node(root: Control, kind: String, at: Vector2, state: String, r: int, c: int) -> void:
	var n := MapNode.new()
	n.kind = kind
	n.state = state
	n.icon = load(ICONS + kind + ".png")
	n.position = at - Vector2(NODE, NODE) / 2
	root.add_child(n)
	InfoPopup.attach(n, func(): return _info(kind, state))
	if state == "available":
		n.pressed.connect(_choose.bind(c))


func _info(kind: String, state: String) -> Array:
	var lines: Array
	if kind == "boss":
		var b := run.current_boss()
		lines = [[tr("JEFE: ") + tr(Catalog.BOSSES[b]["name"]).to_upper(), Palette.RED], [tr(Catalog.BOSSES[b]["desc"]), Palette.CREAM]]
		var extra := run.current_boss_extra()
		if extra != "":
			lines.append([tr("Y ADEMAS: ") + tr(Catalog.BOSSES[extra]["desc"]), Palette.PINK])
	else:
		lines = [[tr(INFO[kind][0]), Palette.GOLD], [tr(INFO[kind][1]), Palette.CREAM]]
	if state == "available":
		lines.append([tr("CLIC PARA IR") if not Session.mobile else tr("TOCA PARA IR"), Palette.MINT])
	return lines


func _choose(c: int) -> void:
	if _busy or not run.choose_node(c):
		return
	_busy = true
	InfoPopup.hide_for(InfoPopup._target, true)
	Audio.play_sfx("deal", -4.0)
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
	cv.position = CardView.SIZE / 2.0  # escala sobre el centro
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
		if state == "available" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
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
