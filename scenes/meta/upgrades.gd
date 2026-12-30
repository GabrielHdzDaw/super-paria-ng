extends Control
## Mejoras permanentes: se compran con las almas que dejan las runs.
## Cada una tiene varios niveles; la descripción sale al pasar el ratón.

var _souls: Label
var _grid: GridContainer


func _ready() -> void:
	var bg := MistBackground.new()
	add_child(bg)
	bg.show_look(3, "grape", 0.0)
	Audio.play_music("menu")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	Parallax.register(root, 3.0)

	var title := UI.title("MEJORAS", 40, Palette.GOLD, 6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(640, 40)
	title.position = Vector2(0, 6)
	root.add_child(title)

	var sbox := HBoxContainer.new()
	sbox.alignment = BoxContainer.ALIGNMENT_CENTER
	sbox.position = Vector2(220, 52)
	sbox.size = Vector2(200, 24)
	sbox.add_theme_constant_override("separation", 6)
	root.add_child(sbox)
	sbox.add_child(SoulIcon.new())
	_souls = UI.title("", 20, Palette.SKY, 4)
	sbox.add_child(_souls)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.position = Vector2(28, 86)
	root.add_child(_grid)

	var back := UI.button("VOLVER", Session.to_menu)
	back.position = Vector2(8, 326)
	back.custom_minimum_size = Vector2(90, 0)
	root.add_child(back)
	_rebuild()


func _rebuild() -> void:
	_souls.text = str(GameUnits.amount(Progress.stats["souls"]))
	for c in _grid.get_children():
		c.queue_free()
	var first := true
	for id in Catalog.META_UPGRADES:
		var cell := _cell(id)
		_grid.add_child(cell)
		if first:
			first = false


func _cell(id: String) -> Control:
	var d: Dictionary = Catalog.META_UPGRADES[id]
	var max_l: int = d["cost"].size()
	var l := Progress.meta_level(id)
	var cost := Progress.meta_cost(id)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(140, 112)
	v.add_theme_constant_override("separation", 3)
	var icon := UpgradeIcon.new()
	icon.kind = id
	icon.level = l
	icon.custom_minimum_size = Vector2(140, 44)
	v.add_child(icon)
	var name_l := UI.text(tr(d["name"]).to_upper(), Palette.GOLD if l > 0 else Palette.CREAM)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var pips := Pips.new()
	pips.total = max_l
	pips.filled = l
	pips.custom_minimum_size = Vector2(140, 8)
	v.add_child(pips)
	var b: Button
	if cost < 0:
		b = UI.button("MAX", func(): pass)
		b.disabled = true
	else:
		b = UI.button(str(GameUnits.amount(cost)), _buy.bind(id))
		b.disabled = Progress.stats["souls"] < cost
	b.custom_minimum_size = Vector2(80, 0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if _grid.get_child_count() == 0:
		b.add_to_group("gamepad_first")
	v.add_child(b)
	for c in [icon, b]:
		InfoPopup.attach(c, func(): return [[tr(d["name"]).to_upper(), Palette.GOLD],
			[tr("NIVEL %d/%d") % [Progress.meta_level(id), max_l], Palette.STONE], [tr(d["desc"]), Palette.CREAM]])
	return v


func _buy(id: String) -> void:
	if Progress.buy_meta(id):
		Audio.play_sfx("wow", -6.0, 1.2)
		_rebuild()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Session.to_menu()


## Llama azul de las almas.
class SoulIcon extends Control:
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(16, 20)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(8, 12)
		var f := sin(_t * 6.0) * 1.5
		draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 2), c + Vector2(0, -11 + f), c + Vector2(6, 2), c + Vector2(0, 7)]), Color("#2a6fd8"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 2), c + Vector2(0, -6 + f), c + Vector2(3, 2), c + Vector2(0, 5)]), Color("#9fe6ff"))


## Puntitos de nivel.
class Pips extends Control:
	var total := 1
	var filled := 0

	func _draw() -> void:
		var w := total * 10 - 2
		var x0 := (size.x - w) / 2
		for i in total:
			var r := Rect2(x0 + i * 10, 0, 8, 6)
			draw_rect(r, Palette.INK)
			draw_rect(r.grow(-1), Palette.SKY if i < filled else Color(0.2, 0.2, 0.28))


## Dibujo sencillo para cada mejora; brilla más cuanto más nivel tiene.
class UpgradeIcon extends Control:
	var kind := ""
	var level := 0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x / 2, size.y / 2)
		if level > 0:
			for r in [20.0, 15.0]:
				draw_circle(c, r + sin(_t * 2.0) * 1.5, Color(0.4, 0.8, 1.0, 0.06 * level))
		var gold := Color("#ffcf4d")
		var ink := Palette.INK
		match kind:
			"start_time", "pair_time":
				draw_circle(c, 13, ink)
				draw_circle(c, 11, Palette.CREAM)
				var a := _t * (1.0 if kind == "start_time" else 3.0)
				draw_line(c, c + Vector2(cos(a), sin(a)) * 8, ink, 2.0)
				draw_line(c, c + Vector2(0, -6), ink, 2.0)
				if kind == "pair_time":
					draw_string(ThemeDB.fallback_font, c + Vector2(10, -6), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.MINT)
			"start_chips", "interest":
				for i in 3:
					var p := c + Vector2(-6 + i * 6, 6 - i * 5)
					draw_circle(p, 7, ink)
					draw_circle(p, 6, gold)
					draw_circle(p, 3, Color("#c08a1e"))
				if kind == "interest":
					draw_rect(Rect2(c.x + 10, c.y - 10, 8, 14), Color("#ff8fb8"))
			"miss_guard":
				var pts := PackedVector2Array([c + Vector2(-11, -12), c + Vector2(11, -12), c + Vector2(11, 0), c + Vector2(0, 13), c + Vector2(-11, 0)])
				draw_colored_polygon(pts, ink)
				var inner := PackedVector2Array([c + Vector2(-9, -10), c + Vector2(9, -10), c + Vector2(9, 0), c + Vector2(0, 10), c + Vector2(-9, 0)])
				draw_colored_polygon(inner, Palette.SKY)
			"shop_discount":
				draw_rect(Rect2(c.x - 12, c.y - 8, 24, 16), ink)
				draw_rect(Rect2(c.x - 11, c.y - 7, 22, 14), Palette.MINT)
				draw_string(ThemeDB.fallback_font, c + Vector2(-7, 5), "%", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
			"start_joker":
				draw_rect(Rect2(c.x - 10, c.y - 14, 20, 28), ink)
				draw_rect(Rect2(c.x - 9, c.y - 13, 18, 26), Color("#7b4fd8"))
				draw_circle(c, 5 + sin(_t * 3.0), gold)
			"joker_slot":
				for i in 2:
					var r := Rect2(c.x - 18 + i * 20, c.y - 12, 16, 24)
					draw_rect(r, ink)
					draw_rect(r.grow(-1), Color(0.25, 0.25, 0.35) if i == 1 else Color("#7b4fd8"))
				draw_string(ThemeDB.fallback_font, Vector2(c.x + 6, c.y + 5), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.MINT)
