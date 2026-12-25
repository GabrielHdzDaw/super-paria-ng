class_name MenuCard
extends Control
## Una opción del carrusel del menú: marco del color del modo, una pequeña
## escena animada que lo representa y su nombre. Se pulsa entera.

signal pressed

const SIZE := Vector2(208, 124)
const TITLE_FONT: FontFile = preload("res://assets/fonts/Jersey10-Regular.ttf")
const ART_H := 84.0

const THEMES := {
	"run": {"title": "RUN", "color": "#e0a82e", "dark": "#1f2a1a"},
	"arcade": {"title": "ARCADE", "color": "#ff5fae", "dark": "#2a0f2e"},
	"zen": {"title": "ZEN", "color": "#6fd8b0", "dark": "#0d2a2a"},
	"versus": {"title": "VERSUS", "color": "#ff6b4b", "dark": "#2a0d12"},
	"upgrades": {"title": "MEJORAS", "color": "#6fc8ff", "dark": "#0d1a30"},
	"records": {"title": "RECORDS", "color": "#ffcc4d", "dark": "#231a0a"},
	"collection": {"title": "COLECCION", "color": "#b98cff", "dark": "#1a1030"},
	"gallery": {"title": "GALERIA (DEV)", "color": "#6fd6ff", "dark": "#0c1a2e"},
	# segundo paso: modalidad de cartas
	"classic": {"title": "CLASICA", "color": "#e8d3a8", "dark": "#231a0a"},
	"square": {"title": "ILUSTRADA", "color": "#8af0c8", "dark": "#0d2a2a"},
	# tercer paso (Arcade): tamaño de mesa
	"size_4x4": {"title": "4x4", "color": "#ff86b0", "dark": "#2a0f2e"},
	"size_5x4": {"title": "5x4", "color": "#ff86b0", "dark": "#2a0f2e"},
	"size_6x4": {"title": "6x4", "color": "#ff86b0", "dark": "#2a0f2e"},
	"size_6x5": {"title": "6x5", "color": "#ff86b0", "dark": "#2a0f2e"},
}

var kind := "run"
var _t := 0.0
var _hover := false
var spatial := false
var _cards: Array[CardView] = []
var _title: Label


func _init(p_kind := "run") -> void:
	kind = p_kind
	size = SIZE
	custom_minimum_size = SIZE
	pivot_offset = SIZE / 2
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true


func _ready() -> void:
	var th: Dictionary = THEMES[kind]
	_title = UI.title(tr(th["title"]), 26, Color(th["color"]).lightened(0.35), 5)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size = Vector2(SIZE.x, 30)
	_title.position = Vector2(0, ART_H + 4)
	add_child(_title)
	mouse_entered.connect(func():
		_hover = true
		if not Session.mobile:
			Audio.ui("hover"))
	mouse_exited.connect(func(): _hover = false)
	if kind.begins_with("size_"):
		_title.text = "%s  ·  %d S" % [th["title"], int(Session.ARCADE_SIZES[kind.trim_prefix("size_")])]
	match kind:
		"classic", "square":
			# tres cartas en abanico de la modalidad
			var sq := kind == "square"
			var vals := ["Q", "A", "7"] if not sq else ["J", "A", "10"]
			var suits := ["H", "S", "D"] if not sq else ["S", "H", "C"]
			for i in 3:
				var c := _add_card(vals[i], suits[i], Vector2(SIZE.x / 2 - 24 + (i - 1) * 38, 12 if not sq else 22), (i - 1) * 0.2)
				c.square = sq
				c.position.x = SIZE.x / 2 - c.size.x / 2 + (i - 1) * 38
				c.set_meta("home", c.position)
		"arcade":
			for i in 2:
				_add_card(["A", "K"][i], ["H", "S"][i], Vector2(56 + i * 50, 10), deg_to_rad(-8 + i * 16))
		"versus":
			_add_card("Q", "H", Vector2(34, 12), -0.25)
			_add_card("J", "S", Vector2(126, 12), 0.25)
			var vs := UI.title("VS", 26, Palette.GOLD, 6)
			vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vs.size = Vector2(SIZE.x, 30)
			vs.position = Vector2(0, 26)
			vs.pivot_offset = Vector2(SIZE.x / 2, 15)
			vs.name = "VS"
			add_child(vs)
		"collection":
			var vals := ["A", "7", "Q", "3", "K"]
			var suits := ["H", "S", "D", "C", "H"]
			for i in 5:
				var c := _add_card(vals[i], suits[i], Vector2(80, 16), 0.0)
				c.pivot_offset = Vector2(24, 80)


func _add_card(v: String, s: String, at: Vector2, rot: float) -> CardView:
	var c := CardView.new()
	c.value = v
	c.suit = s
	c.position = at
	c.rotation = rot
	c.interactive = false
	c.tilt_enabled = false
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("home", at)
	c.set_meta("rot", rot)
	add_child(c)
	move_child(c, 0)
	_cards.append(c)
	return c


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		accept_event()
		pressed.emit()


func _process(delta: float) -> void:
	_t += delta
	var s := 1.0 + (0.03 if _hover else 0.0)
	scale = scale.lerp(Vector2(s, s), minf(1.0, delta * 12.0))
	if spatial:
		return
	match kind:
		"classic", "square":
			for i in _cards.size():
				var c := _cards[i]
				var home: Vector2 = c.get_meta("home")
				c.position.y = home.y + sin(_t * 2.0 + i * 0.9) * 2.0
		"arcade":
			# se dan la vuelta a la vez y "emparejan" con un saltito
			var cyc := fmod(_t, 2.4)
			for i in _cards.size():
				var c := _cards[i]
				var up := cyc < 1.6
				if c.face_up != up:
					c.flip(up)
				var home: Vector2 = c.get_meta("home")
				c.position.y = home.y - (6.0 * sin((cyc - 0.4) / 0.5 * PI) if cyc > 0.4 and cyc < 0.9 else 0.0)
		"versus":
			# se acercan, chocan y rebotan
			var k := 0.5 + 0.5 * sin(_t * 2.4)
			for i in _cards.size():
				var c := _cards[i]
				var home: Vector2 = c.get_meta("home")
				c.position.x = home.x + (k * 18.0 if i == 0 else -k * 18.0)
				c.rotation = float(c.get_meta("rot")) * (1.0 - k * 0.6)
		"collection":
			# abanico que respira
			var spread := 0.22 + 0.05 * sin(_t * 1.4)
			for i in _cards.size():
				_cards[i].rotation = (i - 2) * spread
	queue_redraw()


func _draw() -> void:
	var th: Dictionary = THEMES[kind]
	var col := Color(th["color"])
	# sin marco: solo el dibujo sobre el fondo, con un halo muy suave al señalarlo
	if _hover:
		for r in [64.0, 48.0, 32.0]:
			draw_circle(Vector2(SIZE.x / 2, ART_H / 2), r, Color(col, 0.05))
	_art(col)


func _art(col: Color) -> void:
	var cx := SIZE.x / 2
	match kind:
		"run":
			_draw_tower(Vector2(cx, ART_H - 6))
		"arcade":
			_draw_clock(Vector2(cx + 76, 22), col)
			_draw_clock_glow(Vector2(cx - 78, 60), col)
		"zen":
			_draw_zen(Vector2(cx, 62), col)
		"versus":
			var k := 0.5 + 0.5 * sin(_t * 2.4)
			if k > 0.85:
				_star(Vector2(cx, 40), 10.0 + (k - 0.85) * 60.0, Palette.GOLD)
			var vs := get_node_or_null("VS")
			if vs:
				var pop := 1.0 + maxf(0.0, k - 0.85) * 3.0
				vs.scale = Vector2(pop, pop)
		"records":
			_draw_trophy(Vector2(cx, 12), col)
		"upgrades":
			_draw_souls(Vector2(cx, 56))
		"gallery":
			_draw_frame(Vector2(cx - 38, 10), col)
		_:
			if kind.begins_with("size_"):
				_draw_board_size(kind.trim_prefix("size_"), col)


func _draw_tower(base: Vector2) -> void:
	var w := 34.0
	var h := 56.0
	var stone := Color("#a8a08c")
	draw_rect(Rect2(base.x - w / 2 - 1, base.y - h - 1, w + 2, h + 1), Palette.INK)
	draw_rect(Rect2(base.x - w / 2, base.y - h, w, h), stone)
	for row in int(h / 6):
		var y := base.y - h + row * 6
		draw_line(Vector2(base.x - w / 2, y), Vector2(base.x + w / 2, y), Color("#6b6458"), 1.0)
		var off := 0.0 if row % 2 == 0 else 5.0
		var x := base.x - w / 2 + off
		while x < base.x + w / 2:
			draw_line(Vector2(x, y), Vector2(x, y + 6), Color("#6b6458"), 1.0)
			x += 10.0
	for i in 4:  # almenas
		draw_rect(Rect2(base.x - w / 2 + i * 10 - 1, base.y - h - 7, 7, 7), Palette.INK)
		draw_rect(Rect2(base.x - w / 2 + i * 10, base.y - h - 6, 5, 6), stone)
	draw_rect(Rect2(base.x - 5, base.y - 12, 10, 12), Color("#5a3a20"))
	draw_circle(Vector2(base.x, base.y - 12), 5.0, Color("#5a3a20"))
	# ventanas que se encienden de abajo arriba
	var lit := int(fmod(_t * 1.5, 5.0))
	for i in 3:
		var wy := base.y - 22 - i * 12
		draw_rect(Rect2(base.x - 3, wy, 6, 7), Color("#ffcf6b") if i < lit else Color("#1b1622"))
	# bandera
	var fx := base.x + 8
	var fy := base.y - h - 22
	draw_rect(Rect2(fx, fy, 1, 16), Color("#4a3b2c"))
	var wave := sin(_t * 6.0) * 2.0
	draw_colored_polygon(PackedVector2Array([Vector2(fx + 1, fy), Vector2(fx + 14, fy + 3 + wave), Vector2(fx + 1, fy + 7)]), Palette.RED)
	# hierba
	for i in 4:  # montículo de hierba que se difumina hacia los lados
		var hw := 30.0 + i * 10.0
		draw_rect(Rect2(base.x - hw, base.y, hw * 2, 3), Color("#4f9a3e", 1.0 - i * 0.28))
	for i in 8:  # estrellas
		var p := Vector2(20 + i * 23 + sin(i * 7.0) * 6, 10 + fmod(i * 13.0, 30.0))
		if fmod(_t + i * 0.7, 2.0) < 1.3:
			draw_rect(Rect2(p, Vector2(1, 1)), Palette.CREAM)


func _draw_clock(c: Vector2, col: Color) -> void:
	draw_circle(c, 13.0, Palette.INK)
	draw_circle(c, 11.0, Palette.CREAM)
	var a := _t * 3.0
	draw_line(c, c + Vector2(cos(a), sin(a)) * 8.0, Palette.INK, 2.0)
	draw_line(c, c + Vector2(cos(a / 12.0), sin(a / 12.0)) * 5.0, col.darkened(0.3), 2.0)
	draw_rect(Rect2(c.x - 3, c.y - 16, 6, 3), Palette.INK)


func _draw_clock_glow(c: Vector2, col: Color) -> void:
	for i in 3:
		var r := fmod(_t * 18.0 + i * 8.0, 24.0)
		draw_arc(c, r, 0, TAU, 20, Color(col, 1.0 - r / 24.0), 1.0)


func _draw_zen(c: Vector2, col: Color) -> void:
	# agua con ondas que se abren
	for i in 3:
		var r := fmod(_t * 10.0 + i * 20.0, 60.0)
		draw_arc(c + Vector2(0, 8), r, 0, TAU, 40, Color(col, (1.0 - r / 60.0) * 0.8), 1.0)
	# flor de loto
	var sway := sin(_t * 0.9) * 0.06
	for i in 5:
		var a := -PI / 2 + (i - 2) * 0.5 + sway
		var tip := c + Vector2(cos(a), sin(a)) * 34.0
		var side := Vector2(cos(a + PI / 2), sin(a + PI / 2)) * 9.0
		var pts := PackedVector2Array([c, c + (tip - c) * 0.5 + side, tip, c + (tip - c) * 0.5 - side])
		draw_colored_polygon(pts, Color("#ffb3d9").lerp(Palette.CREAM, 0.2 * abs(i - 2)))
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, Color("#c2407e"), 1.0)
	draw_circle(c + Vector2(0, 2), 6.0, Palette.GOLD)


func _draw_trophy(top: Vector2, col: Color) -> void:
	var c := top + Vector2(0, 2)
	var cup := PackedVector2Array([c + Vector2(-18, 0), c + Vector2(18, 0), c + Vector2(13, 22), c + Vector2(4, 28), c + Vector2(-4, 28), c + Vector2(-13, 22)])
	draw_colored_polygon(cup, Palette.INK)
	var inner := PackedVector2Array()
	for p in cup:
		inner.append(c + (p - c) * 0.88 + Vector2(0, 1))
	draw_colored_polygon(inner, col)
	draw_arc(c + Vector2(-18, 9), 7, PI / 2, PI * 1.5, 10, Palette.INK, 3.0)
	draw_arc(c + Vector2(18, 9), 7, -PI / 2, PI / 2, 10, Palette.INK, 3.0)
	draw_rect(Rect2(c.x - 3, c.y + 28, 6, 10), col.darkened(0.2))
	draw_rect(Rect2(c.x - 12, c.y + 38, 24, 6), Palette.INK)
	draw_rect(Rect2(c.x - 11, c.y + 39, 22, 4), col.darkened(0.35))
	# brillo que barre la copa
	var sx := fmod(_t * 40.0, 90.0) - 30.0
	if sx > -18 and sx < 14:
		draw_line(c + Vector2(sx, 2), c + Vector2(sx + 4, 22), Color(1, 1, 1, 0.8), 2.0)
	# podio
	var pod := [[-58, 64, 2, 14], [42, 64, 3, 10]]
	for p in pod:
		draw_rect(Rect2(c.x + p[0], c.y + p[1] - p[3], 16, p[3]), Palette.INK)
		draw_rect(Rect2(c.x + p[0] + 1, c.y + p[1] - p[3] + 1, 14, p[3] - 1), col.darkened(0.5))
	for i in 6:
		var a := _t * 0.8 + i
		_star(c + Vector2(cos(a * 1.3 + i) * 70, 20 + sin(a + i * 2.0) * 20), 2.0 + (1.0 + sin(_t * 4.0 + i)) * 1.2, Palette.CREAM)


func _draw_frame(at: Vector2, col: Color) -> void:
	var r := Rect2(at, Vector2(76, 58))
	draw_rect(r.grow(3), Color("#7a5232"))
	draw_rect(r.grow(1), Palette.INK)
	draw_rect(r, Color("#7d9fa8"))
	var sun := r.position + Vector2(56 + sin(_t * 0.5) * 4, 16)
	draw_circle(sun, 7.0, Palette.GOLD)
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(0, 58), r.position + Vector2(0, 40), r.position + Vector2(24, 28), r.position + Vector2(50, 44), r.position + Vector2(76, 34), r.position + Vector2(76, 58)]), Color("#4f9a3e"))
	draw_rect(Rect2(at.x + 30, at.y + 64, 3, 14), Color("#7a5232"))
	draw_rect(Rect2(at.x + 44, at.y + 64, 3, 14), Color("#7a5232"))


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := i * PI / 4 + _t
		var rr := r if i % 2 == 0 else r * 0.4
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


## Llama de almas con chispas que suben.
func _draw_souls(base: Vector2) -> void:
	for i in 3:
		var f := sin(_t * 5.0 + i) * 2.0
		var h := 46.0 - i * 12.0
		var w := 18.0 - i * 5.0
		var col: Color = [Color("#1b4fa8"), Color("#3f8fff"), Color("#bff0ff")][i]
		draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(-w * 0.6, -h * 0.5), base + Vector2(f, -h), base + Vector2(w * 0.6, -h * 0.5), base + Vector2(w, 0), base + Vector2(0, 8)]), col)
	for i in 6:
		var k := fmod(_t * 0.6 + i / 6.0, 1.0)
		var p := base + Vector2(sin(i * 2.3 + _t) * 22.0, -k * 60.0)
		draw_rect(Rect2(p, Vector2(2, 2)), Color(0.75, 0.95, 1.0, 1.0 - k))


## Tamaño de mesa: la rejilla de cartas tapadas, con una que se levanta.
func _draw_board_size(dims: String, col: Color) -> void:
	var p := dims.split("x")
	var cols := int(p[0])
	var rows := int(p[1])
	var cell := Vector2(14, 14) if CardStyle.square() else Vector2(12, 16)
	var gap := 3.0
	var total := Vector2(cols * cell.x + (cols - 1) * gap, rows * cell.y + (rows - 1) * gap)
	var o := (Vector2(SIZE.x, ART_H) - total) / 2
	var lit := int(fmod(_t * 3.0, cols * rows))
	for r in rows:
		for c in cols:
			var at := (o + Vector2(c * (cell.x + gap), r * (cell.y + gap))).round()
			draw_rect(Rect2(at - Vector2.ONE, cell + Vector2(2, 2)), Palette.INK)
			var up := r * cols + c == lit
			draw_rect(Rect2(at, cell), Palette.CREAM if up else Palette.PLUM)
			if not up:
				draw_rect(Rect2(at + Vector2(2, 2), cell - Vector2(4, 4)), col.darkened(0.4), false, 1.0)
