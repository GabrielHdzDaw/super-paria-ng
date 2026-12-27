class_name ComboText
extends Control
## Texto de combo con un estilo por nivel. Los combos bajos son sencillos y
## cada nivel añade algo, hasta GODLIKE: letras que caen de una en una,
## relleno dorado con brillo, relieve, rayos detrás y destello.
##
##   2 GREAT    pequeño, un color, sube y se va
##   3 COOL     contorno doble y sombra
##   4 CRAZY    más grande, degradado y letras que entran en cascada
##   5 MANIAC   degradado fuego, relieve y ondulación
##   6 INSANE   grande, relieve profundo, temblor y chispas
##   7 SEER     iridiscente, letras que caen y halo de rayos
##   8 GODLIKE  enorme, oro con brillo, rayos girando, golpe de pantalla

signal slammed

const FONT: FontFile = preload("res://assets/fonts/numbers/PressStart2P-Regular.ttf")
const GRADIENT: Shader = preload("res://src/ui/combo_gradient.gdshader")

## size, colores (arriba, abajo), contorno, sombra/relieve (capas), extras
const STYLES := {
	2: {"size": 16, "top": Palette.CYAN, "bottom": Palette.CYAN, "outline": 2, "depth": 0, "life": 0.8},
	3: {"size": 16, "top": Palette.SKY, "bottom": Palette.MINT, "outline": 2, "ring": Palette.TEAL, "depth": 1, "life": 0.9},
	4: {"size": 24, "top": Palette.CREAM, "bottom": Palette.GOLD, "outline": 3, "ring": Palette.AMBER, "depth": 2, "cascade": 0.04, "life": 1.0},
	5: {"size": 24, "top": Palette.GOLD, "bottom": Palette.RED, "outline": 3, "ring": Palette.MAROON, "depth": 3, "cascade": 0.04, "wave": 2.0, "life": 1.1},
	6: {"size": 32, "top": Palette.PINK, "bottom": Palette.VIOLET, "outline": 4, "ring": Palette.CREAM, "depth": 4, "cascade": 0.05, "wave": 3.0, "shake": 2.0, "sparks": true, "life": 1.2},
	7: {"size": 32, "top": Palette.SKY, "bottom": Palette.ORCHID, "outline": 4, "ring": Palette.CREAM, "depth": 4, "drop": 0.06, "wave": 3.0, "iridescent": true, "rays": 10, "ray_a": Palette.CYAN, "ray_b": Palette.ORCHID, "sparks": true, "life": 1.4},
	8: {"size": 40, "top": Palette.CREAM, "bottom": Palette.AMBER, "outline": 5, "ring": Palette.MAROON, "depth": 6, "drop": 0.033, "wave": 2.0, "shine": true, "rays": 16, "ray_a": Palette.GOLD, "ray_b": Palette.MAGENTA, "sparks": true, "slam": true, "life": 1.22},
}

var level := 2
var word := ""
var style: Dictionary
var _letters: Array[Control] = []
var _t := 0.0
var _rays: Control


## Crea el texto en `parent`, centrado en `pos` (coordenadas de pantalla).
static func spawn(parent: Node, lvl: int, text: String, pos: Vector2) -> ComboText:
	var c := ComboText.new()
	c.level = clampi(lvl, 2, 8)
	c.word = text
	c.style = STYLES[c.level]
	parent.add_child(c)
	c._build(pos)
	return c


func _build(pos: Vector2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 60
	var size_px: int = style["size"]
	var advance := float(size_px)  # Press Start 2P es monoespaciada
	advance = minf(advance, 586.0 / word.length())
	var w := advance * word.length()
	# que no se salga de la pantalla
	var margin: float = 8.0 + style["outline"]
	pos.x = clampf(pos.x, w / 2 + margin, 640 - w / 2 - margin)
	pos.y = clampf(pos.y, size_px + margin, 360 - size_px - margin)
	position = pos.round()

	if style.has("rays"):
		_rays = Control.new()
		_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rays.draw.connect(_draw_rays)
		add_child(_rays)

	var x0 := -w / 2
	for i in word.length():
		var ch := word[i]
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.position = Vector2(x0 + i * advance, -size_px / 2.0).round()
		holder.size = Vector2(advance, size_px)
		holder.pivot_offset = holder.size / 2
		add_child(holder)
		# relieve: copias desplazadas hacia abajo a la derecha
		for d in range(style["depth"], 0, -1):
			holder.add_child(_glyph(ch, Vector2(d, d), Palette.INK if d == style["depth"] else style.get("ring", Palette.INK), style["outline"], null))
		# contorno exterior de color (anillo) y contorno de tinta
		if style.has("ring"):
			holder.add_child(_glyph(ch, Vector2.ZERO, style["ring"], style["outline"] + 2, null))
		holder.add_child(_glyph(ch, Vector2.ZERO, Palette.INK, style["outline"], null))
		# relleno con degradado
		var mat := ShaderMaterial.new()
		mat.shader = GRADIENT
		mat.set_shader_parameter("top", style["top"])
		mat.set_shader_parameter("bottom", style["bottom"])
		mat.set_shader_parameter("height", float(size_px))
		mat.set_shader_parameter("bands", 2.0 if size_px <= 16 else 4.0)
		mat.set_shader_parameter("shine", 1.0 if style.get("shine", false) else 0.0)
		mat.set_shader_parameter("iridescent", 1.0 if style.get("iridescent", false) else 0.0)
		mat.set_shader_parameter("offset_x", x0 + i * advance)
		holder.add_child(_glyph(ch, Vector2.ZERO, Color.WHITE, 0, mat))
		_letters.append(holder)
	_animate()


func _glyph(ch: String, off: Vector2, color: Color, outline: int, mat: Material) -> Label:
	var l := Label.new()
	l.text = ch
	var ls := LabelSettings.new()
	ls.font = FONT
	ls.font_size = style["size"]
	ls.font_color = color
	if outline > 0:
		ls.outline_size = outline * 2
		ls.outline_color = color
	l.label_settings = ls
	l.position = off
	l.material = mat
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _animate() -> void:
	var life: float = style["life"]
	var n := _letters.size()
	for i in n:
		var h := _letters[i]
		var delay := 0.0
		if style.has("drop"):
			# las letras caen desde arriba de una en una
			delay = style["drop"] * i
			var end := h.position
			h.position.y -= 60
			h.modulate.a = 0.0
			var tw := h.create_tween()
			tw.tween_interval(delay)
			tw.tween_property(h, "modulate:a", 1.0, 0.05)
			tw.parallel().tween_property(h, "position", end, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(h, "scale", Vector2(1.3, 0.7), 0.05)
			tw.tween_property(h, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if style.get("slam", false):
				tw.tween_callback(_slam.bind(i == n - 1))
		elif style.has("cascade"):
			delay = style["cascade"] * i
			h.scale = Vector2.ZERO
			var tw2 := h.create_tween()
			tw2.tween_interval(delay)
			tw2.tween_property(h, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not style.has("drop") and not style.has("cascade"):
		scale = Vector2(0.4, 0.4)
		var pop := create_tween()
		pop.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if style.get("sparks", false):
		get_tree().create_timer(0.1 + (style.get("drop", 0.0) * n)).timeout.connect(func():
			if is_inside_tree():
				var half := Vector2(style["size"] * word.length() / 2.0, 0)
				for side in [-1, 1]:
					UI.burst(get_parent(), position + half * side, [style["top"], style["bottom"], Palette.CREAM], 6 + level * 2))
	# salida: sube y se desvanece
	var out := create_tween()
	out.tween_interval(life)
	out.tween_property(self, "position:y", position.y - 16, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	out.parallel().tween_property(self, "modulate:a", 0.0, 0.35)
	out.tween_callback(queue_free)


## GODLIKE: cada letra golpea; la última hace temblar y destellar la pantalla.
func _slam(last: bool) -> void:
	Audio.play_sfx("score", -10.0, 0.7)
	if last:
		UI.burst(get_parent(), position + Vector2(0, style["size"]), [Palette.GOLD, Palette.CREAM, Palette.ORANGE], 48)
		# destello blanco breve detrás del texto
		var flash := ColorRect.new()
		flash.color = Color(Palette.CREAM, 0.0)
		flash.size = Vector2(640, 360)
		flash.position = -position
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash.show_behind_parent = true
		add_child(flash)
		if Session.fx("flashes") > 0.0:
			var ft := flash.create_tween()
			ft.tween_property(flash, "color:a", 0.35 * Session.fx("flashes"), 0.04)
			ft.tween_property(flash, "color:a", 0.0, 0.3)
		slammed.emit()


func _process(delta: float) -> void:
	_t += delta
	var gain := Session.fx("shake")
	var wave: float = style.get("wave", 0.0) * gain
	var shake := maxf(style.get("shake", 0.0), (level - 3) * 0.95) * gain
	if wave > 0.0 or shake > 0.0:
		for i in _letters.size():
			var h := _letters[i]
			var base: Vector2 = h.get_meta("base", h.position)
			if not h.has_meta("base"):
				# no ondular hasta que haya terminado de caer
				if style.has("drop") and _t < style["drop"] * i + 0.25:
					continue
				h.set_meta("base", h.position)
				base = h.position
			var off := Vector2(0, round(sin(_t * 10.0 + i * 0.7) * wave))
			if shake > 0.0:
				off += Vector2(randi_range(-1, 1), randi_range(-1, 1)) * shake * 0.5
			h.position = base + off
	if _rays:
		_rays.queue_redraw()


func _draw_rays() -> void:
	var n: int = style["rays"]
	var r: float = 178.0 if level == 8 else 112.0
	var grow := clampf(_t * 4.0, 0.0, 1.0)
	var spin := _t * (2.1 if level == 8 else 1.2) * Session.fx("shake")
	var cols := [Color(style.get("ray_a", Palette.GOLD), 0.45), Color(style.get("ray_b", Palette.ORANGE), 0.3)]
	for i in n:
		var a := spin + TAU * i / n
		var b := a + TAU / n * 0.45
		var pts := PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a) * r * grow * 1.6, Vector2.from_angle(b) * r * grow * 1.6])
		_rays.draw_colored_polygon(pts, cols[i % 2])
