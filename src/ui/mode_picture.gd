class_name ModePicture
extends Control
## Imagen grande del menú principal: enseña el modo señalado dentro de un marco
## de pegatina. Cada escena son dos capas (tools/gen_menu_art.py) que se mueven
## a distinta velocidad, más lo animado, que se dibuja aquí. Al cambiar, la
## nueva se descubre de izquierda a derecha sobre la anterior.

signal pressed

const SIZE := Vector2(280, 188)
const WIPE := 0.28

## Título, color y frase de cada opción del menú.
const THEMES := {
	"continue": {"title": "CONTINUAR", "color": "#ffcc4d", "desc": ""},
	"run": {"title": "RUN", "color": "#f2a03a", "desc": "RECORRE LOS BARRIOS DE PARIA, MEJORA TU MAZO Y VENCE A SUS JEFES."},
	"combat": {"title": "COMBATE", "color": "#ff5a5a", "desc": "CADA PAREJA LANZA EL EFECTO DE SU CARTA CONTRA EL ENEMIGO."},
	"arcade": {"title": "ARCADE", "color": "#ff5fae", "desc": "UNA MESA CONTRA EL RELOJ. ENCADENA COMBOS Y BATE TU RECORD."},
	"zen": {"title": "ZEN", "color": "#6fd8b0", "desc": "SIN RELOJ Y SIN PRISA. UNA MESA DETRAS DE OTRA."},
	"versus": {"title": "VERSUS", "color": "#ff6b4b", "desc": "RETA A OTRA PERSONA ONLINE."},
	"upgrades": {"title": "MEJORAS", "color": "#6fc8ff", "desc": "GASTA TUS ALMAS EN MEJORAS PERMANENTES PARA LA RUN."},
	"records": {"title": "RECORDS", "color": "#ffcc4d", "desc": "TUS MEJORES PUNTUACIONES Y EL RANKING MUNDIAL."},
	"collection": {"title": "COLECCION", "color": "#b98cff", "desc": "TODO LO QUE HAS DESCUBIERTO Y LO QUE TE FALTA."},
	"gallery": {"title": "GALERIA", "color": "#6fd6ff", "desc": "HERRAMIENTAS DE ARTE (DEV)."},
	# segundo paso: modalidad de cartas
	"classic": {"title": "CLASICA", "color": "#e8d3a8", "desc": "LA BARAJA DE SIEMPRE. EN RUN JUEGAS CON COMODINES."},
	"square": {"title": "ILUSTRADA", "color": "#8af0c8", "desc": "CARTAS CUADRADAS CON DIBUJOS. EN RUN JUEGAS CON BOOSTS."},
	# tercer paso (Arcade): tamaño de mesa
	"size_4x4": {"title": "4x4", "color": "#ff86b0", "desc": ""},
	"size_5x4": {"title": "5x4", "color": "#ff86b0", "desc": ""},
	"size_6x4": {"title": "6x4", "color": "#ff86b0", "desc": ""},
	"size_6x5": {"title": "6x5", "color": "#ff86b0", "desc": ""},
}

var _window := Control.new()
var _scenes: Array[Scene] = []
var _tint := Palette.CREAM
var _hover := false


func _init() -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_window.size = SIZE
	_window.clip_contents = true
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_window)
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))


func _set_hover(on: bool) -> void:
	_hover = on
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		accept_event()
		pressed.emit()


func show_kind(kind: String, animate := true) -> void:
	_tint = Color(THEMES[kind]["color"])
	queue_redraw()
	var s := Scene.new("run" if kind == "continue" else kind)
	_window.add_child(s)
	_scenes.append(s)
	if not animate:
		_drop_below(s)
		return
	s.size.x = 0.0
	var tw := s.create_tween()
	tw.tween_property(s, "size:x", SIZE.x, WIPE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_drop_below.bind(s))


## Quita las escenas que ya han quedado tapadas del todo.
func _drop_below(top: Scene) -> void:
	while not _scenes.is_empty() and _scenes[0] != top:
		_scenes.pop_front().queue_free()


func _draw() -> void:
	# sombra, contorno y borde crema, como una pegatina
	draw_rect(Rect2(Vector2(-5, 0), SIZE + Vector2(10, 9)), Color(Palette.INK, 0.55))
	draw_rect(Rect2(Vector2(-5, -5), SIZE + Vector2(10, 10)), Palette.INK)
	draw_rect(Rect2(Vector2(-4, -4), SIZE + Vector2(8, 8)), _tint if _hover else Palette.CREAM)
	draw_rect(Rect2(Vector2(-1, -1), SIZE + Vector2(2, 2)), Palette.INK)


# =============================================================================

## Una escena: fondo, lo animado de detrás, primer plano y lo animado de delante.
class Scene extends Control:
	const ART := "res://assets/art/menu/"
	const MARGIN := Vector2(8, 8)

	var kind := ""
	var _t := randf() * 10.0
	var _back := TextureRect.new()
	var _mid := Control.new()
	var _front := TextureRect.new()
	var _over := Control.new()
	var _cards: Array[CardView] = []
	var _walker: Avatar
	var _vs: Label

	func _init(p_kind: String) -> void:
		kind = p_kind
		size = ModePicture.SIZE
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var art := kind
		if kind == "combat" or kind in CardStyle.ALL or kind.begins_with("size_"):
			art = "table"
		_back.texture = load(ART + art + "_back.png")
		_front.texture = load(ART + art + "_front.png")
		for c: Control in [_back, _mid, _front, _over]:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(c)
		_mid.draw.connect(_draw_mid)
		_over.draw.connect(_draw_over)

	func _ready() -> void:
		match kind:
			"run":
				_walker = Avatar.make(Avatar.current(), "walker", 2.0)
				_walker.walking = true
				_over.add_child(_walker)
			"combat":
				for right in [false, true]:
					var f := Fighter.seat(Cast.BOSSES["hound"] if right else Avatar.current(), right)
					f.settle("furious" if right else "smug")
					f.position = Vector2(148 if right else 4, 66)
					_over.add_child(f)
			"versus":
				_vs = UI.title("VS", 40, Palette.GOLD, 8)
				_over.add_child(_vs)
			"classic", "square":
				_add_fan()
		_process(0.0)

	## Tres cartas en abanico de la modalidad.
	func _add_fan() -> void:
		var sq := kind == CardStyle.SQUARE
		var vals := ["J", "A", "10"] if sq else ["Q", "A", "7"]
		var suits := ["S", "H", "C"] if sq else ["H", "S", "D"]
		for i in [0, 2, 1]:
			var c := CardView.new()
			c.value = vals[i]
			c.suit = suits[i]
			c.interactive = false
			c.tilt_enabled = false
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_mid.add_child(c)
			c.square = sq
			c.set_meta("i", i)
			_cards.append(c)

	func _process(delta: float) -> void:
		_t += delta
		# sin ratón (móvil) las capas se mecen solas
		var sway := Vector2(sin(_t * 0.5) * 2.0, 0)
		_back.position = (-MARGIN + Parallax.offset(2.0) + sway * 0.5).round()
		_front.position = (-MARGIN + Parallax.offset(5.0) - sway).round()
		_mid.position = _front.position if kind == "upgrades" else _back.position
		_over.position = _front.position
		if _walker:
			# camina en el sitio, en mitad del camino
			_walker.position = Vector2(170, 136)
		if _vs:
			var k := 1.0 + 0.12 * maxf(0.0, sin(_t * 4.0))
			_vs.pivot_offset = _vs.size / 2
			_vs.scale = Vector2(k, k)
			_vs.position = (Vector2(149, 62) - _vs.size / 2).round()
		for c in _cards:
			var i: int = c.get_meta("i")
			c.pivot_offset = c.size / 2
			c.rotation = (i - 1) * 0.22
			c.scale = Vector2(1.5, 1.5)
			var at := Vector2(148 + (i - 1) * 62, 96 + absf(i - 1) * 8 + sin(_t * 2.0 + i * 0.9) * 3.0)
			c.position = (at - c.size / 2).round()
		_mid.queue_redraw()
		_over.queue_redraw()

	func _draw_mid() -> void:
		if kind == "upgrades":
			_draw_flame(Vector2(148, 116))
		elif kind.begins_with("size_"):
			_draw_board(kind.trim_prefix("size_"))

	func _draw_over() -> void:
		match kind:
			"arcade":
				# barrido de la pantalla y botones que parpadean
				var y := 44.0 + fmod(_t * 26.0, 64.0)
				_over.draw_rect(Rect2(100, y, 92, 3), Color(Palette.CYAN, 0.28))
				var on := int(_t * 3.0) % 3
				_over.draw_circle(Vector2(145.5 + on * 17, 124.5), 3.0, Palette.CREAM)
			"zen":
				for i in 3:
					var r := fmod(_t * 9.0 + i * 16.0, 48.0)
					_ellipse(Vector2(206, 158), Vector2(r, r * 0.26), Color(Palette.SKY, 0.9 - r / 53.0))
				for i in 9:  # luciérnagas
					var p := Vector2(30 + i * 29 + sin(_t * 0.7 + i * 2.1) * 14, 104 + fmod(i * 37.0, 62.0) + cos(_t * 0.9 + i) * 8)
					var a := 0.5 + 0.5 * sin(_t * 2.2 + i * 1.7)
					_over.draw_rect(Rect2(p.round() - Vector2.ONE, Vector2(4, 4)), Color(Palette.GOLD, a * 0.35))
					_over.draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(Palette.CREAM, a))
			"records":
				var cols := [Palette.GOLD, Palette.CYAN, Palette.PINK, Palette.MINT, Palette.CREAM]
				for i in 34:  # confeti
					var fall := fmod(_t * (22.0 + fmod(i * 7.0, 16.0)) + i * 41.0, 210.0)
					var p := Vector2(fmod(i * 53.0, 296.0) + sin(_t * 1.6 + i) * 8.0, fall).round()
					var wide := sin(_t * 6.0 + i) > 0.0
					_over.draw_rect(Rect2(p, Vector2(4, 2) if wide else Vector2(2, 4)), cols[i % cols.size()])
			"collection":
				for i in 5:  # brillos que saltan de un comodín a otro
					var k := fmod(_t * 0.7 + i * 0.43, 2.0)
					if k < 1.0:
						_spark(Vector2(48 + i * 57, 30 + fmod(i * 23.0, 34.0)), sin(k * PI) * 6.0)
			"run":
				for i in 5:  # polvo del camino al sol
					var p := Vector2(fmod(60.0 + i * 61.0 + _t * 6.0, 296.0), 120 + fmod(i * 29.0, 44.0) + sin(_t + i) * 5)
					_over.draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(Palette.GOLD, 0.4 + 0.4 * sin(_t * 2.0 + i)))

	func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 33:
			var a := i * TAU / 32
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		_over.draw_polyline(pts, col, 1.0)

	func _spark(c: Vector2, r: float) -> void:
		r = roundf(r)
		_over.draw_rect(Rect2(c.x - r, c.y, r * 2 + 1, 1), Palette.CREAM)
		_over.draw_rect(Rect2(c.x, c.y - r, 1, r * 2 + 1), Palette.CREAM)
		_over.draw_rect(Rect2(c - Vector2.ONE, Vector2(3, 3)), Palette.CREAM)

	## Llama de almas sobre el brasero, con chispas que suben.
	func _draw_flame(base: Vector2) -> void:
		var cols := [Color("#1b4fa8"), Color("#3f8fff"), Color("#bff0ff")]
		for i in 3:
			var f := sin(_t * 5.0 + i) * 4.0
			var h := 74.0 - i * 20.0 + sin(_t * 7.0 + i * 2.0) * 4.0
			var w := 34.0 - i * 9.0
			_mid.draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.8, 0), base + Vector2(-w, -h * 0.3),
				base + Vector2(-w * 0.55 + f * 0.3, -h * 0.55), base + Vector2(f, -h), base + Vector2(w * 0.55 + f * 0.3, -h * 0.5),
				base + Vector2(w, -h * 0.26), base + Vector2(w * 0.8, 0)]), cols[i])
		for i in 12:
			var k := fmod(_t * 0.45 + i / 12.0, 1.0)
			var p := base + Vector2(sin(i * 2.3 + _t) * (20.0 + i * 4.0), -20.0 - k * 92.0)
			_mid.draw_rect(Rect2(p.round(), Vector2(3, 3)), Color(0.75, 0.95, 1.0, 1.0 - k))

	## Tamaño de mesa: la rejilla de cartas tapadas, con una que se levanta.
	func _draw_board(dims: String) -> void:
		var cols := int(dims.get_slice("x", 0))
		var rows := int(dims.get_slice("x", 1))
		var cell := Vector2(28, 28) if CardStyle.square() else Vector2(22, 29)
		var gap := 5.0
		var total := Vector2(cols, rows) * (cell + Vector2(gap, gap)) - Vector2(gap, gap)
		var o := (Vector2(148, 102) - total / 2).round()
		var lit := int(fmod(_t * 3.0, cols * rows))
		for n in cols * rows:
			var at := o + Vector2(n % cols, n / cols) * (cell + Vector2(gap, gap))
			_mid.draw_rect(Rect2(at + Vector2(0, 2), cell + Vector2(2, 2)), Color(Palette.INK, 0.5))
			_mid.draw_rect(Rect2(at - Vector2.ONE, cell + Vector2(2, 2)), Palette.INK)
			_mid.draw_rect(Rect2(at, cell), Palette.CREAM if n == lit else Palette.MAGENTA)
			var c := at + cell / 2
			var r := 6.0 if n == lit else 5.0
			var rhomb := PackedVector2Array([c - Vector2(0, r + 2), c + Vector2(r, 0), c + Vector2(0, r + 2), c - Vector2(r, 0)])
			if n != lit:
				_mid.draw_rect(Rect2(at + Vector2(2, 2), cell - Vector2(4, 4)), Palette.PLUM)
			_mid.draw_colored_polygon(rhomb, Palette.RED if n == lit else Palette.PINK)
