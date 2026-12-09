@tool
class_name CardView
extends Control
## Carta dibujada por código, como en la versión Angular: solo hay sprites
## de los palos y de las figuras; los números y los pips se componen aquí.

signal pressed

const SIZE := Vector2(48, 64)
const ART := "res://assets/art/placeholder/"
const FONT: FontFile = preload("res://assets/fonts/Silkscreen-Regular.ttf")

## Posiciones de pips en una rejilla de 3 x 5 (columna, fila), igual que card.ts.
const PIP_POSITIONS := {
	"A": [], "J": [], "Q": [], "K": [],
	"2": [[2, 1], [2, 5]],
	"3": [[2, 1], [2, 3], [2, 5]],
	"4": [[1, 1], [3, 1], [1, 5], [3, 5]],
	"5": [[1, 1], [3, 1], [2, 3], [1, 5], [3, 5]],
	"6": [[1, 1], [3, 1], [1, 3], [3, 3], [1, 5], [3, 5]],
	"7": [[1, 1], [3, 1], [2, 2], [1, 3], [3, 3], [1, 5], [3, 5]],
	"8": [[1, 1], [3, 1], [2, 2], [1, 3], [3, 3], [2, 4], [1, 5], [3, 5]],
	"9": [[1, 1], [3, 1], [1, 2], [3, 2], [2, 3], [1, 4], [3, 4], [1, 5], [3, 5]],
	"10": [[1, 1], [3, 1], [2, 2], [1, 2], [3, 2], [1, 4], [3, 4], [2, 4], [1, 5], [3, 5]],
}
const PIP_X := [0, 16, 24, 32]
const PIP_Y := [0, 14, 23, 32, 41, 50]

@export_enum("H", "D", "S", "C") var suit := "H":
	set(v):
		suit = v
		queue_redraw()
@export_enum("A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K") var value := "A":
	set(v):
		value = v
		queue_redraw()
@export var face_up := true:
	set(v):
		face_up = v
		queue_redraw()
## gold, glass, clock, bomb o vacío.
@export var special := "":
	set(v):
		special = v
		queue_redraw()

## holo, ghost, marked o vacío (ver Catalog.EDITIONS).
@export var edition := "":
	set(v):
		edition = v
		self_modulate.a = 0.82 if v == "ghost" else 1.0
		queue_redraw()
## Marca de "ya vista" en el dorso (comodín Photographic Memory).
var seen_mark := false:
	set(v):
		seen_mark = v
		queue_redraw()
## Palo oculto (jefe The Thief): solo se ve el valor.
var hide_suit := false:
	set(v):
		hide_suit = v
		queue_redraw()

## Carta ya emparejada: se atenúa un poco, no reacciona al ratón y la cruza
## un brillo en diagonal cada segundo (el .shiny de la versión Angular).
@export var matched := false:
	set(v):
		if v and not matched:
			_shine = 0.0
		matched = v
		if is_inside_tree() and not Engine.is_editor_hint():
			set_process(true)
		queue_redraw()

## Duración de una pasada del brillo, en segundos.
const SHINE_PERIOD := 1.0
const SHINE_WIDTH := 9.0
var _shine := 0.0
## Borde de aviso (p. ej. rojo cuando The Shuffler la mueve). Alfa 0 = sin borde.
var highlight := Color(0, 0, 0, 0):
	set(v):
		highlight = v
		queue_redraw()
## Si es false no se eleva al pasar el ratón.
var interactive := true
## Versión mini de 24 x 32 para listas de mazo.
var mini := false:
	set(v):
		mini = v
		custom_minimum_size = MINI_SIZE if v else SIZE
		size = custom_minimum_size
		tilt_enabled = not v
		material = null if v else _tilt.material
		pivot_offset = size / 2
		queue_redraw()
var data: CardData

var _hover := false
## Tilt 3D con brillo al pasar el ratón (como en Angular). Se desactiva en mini.
var tilt_enabled := true
var _tilt := CardTilt.new(SIZE)

const MINI_SIZE := Vector2(24, 32)


static func from_data(c: CardData, up := true) -> CardView:
	var v := CardView.new()
	v.set_card(c)
	v.face_up = up
	return v


func set_card(c: CardData) -> void:
	data = c
	suit = c.suit
	value = c.value
	special = c.special
	edition = c.edition


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2
	mouse_filter = Control.MOUSE_FILTER_STOP
	material = _tilt.material


func _ready() -> void:
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		_tilt.leave()
		set_process(true)
		queue_redraw())
	set_process(false)


func _process(delta: float) -> void:
	var tilting := _tilt.update(delta)
	var shining := matched and face_up and not mini
	if shining:
		_shine = fmod(_shine + delta, SHINE_PERIOD)
		queue_redraw()
	if not tilting and not shining:
		set_process(false)
	z_index = 1 if _tilt.is_hovered() else 0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and tilt_enabled:
		_tilt.motion(get_local_mouse_position())
		set_process(true)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()


## Voltea la carta con un "squash" horizontal.
func flip(to_face_up: bool, duration := 0.16) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "scale:x", 0.0, duration / 2)
	tw.tween_callback(func(): face_up = to_face_up)
	tw.tween_property(self, "scale:x", 1.0, duration / 2)


func _draw() -> void:
	if mini:
		_draw_mini()
		return
	var lift := Vector2.ZERO
	if not face_up:
		draw_texture(_tex("cards/card_back.png"), lift)
		_draw_back_marks()
		_draw_highlight()
		return
	draw_texture(_tex("cards/card_front.png"), lift)
	if hide_suit:
		_draw_hidden_suit()
		_draw_edition()
		_draw_highlight()
		return
	var ink := Palette.suit_color(suit)

	# índice de esquina (arriba izquierda y abajo derecha girado)
	_draw_index(lift, ink)
	draw_set_transform(SIZE + lift, PI)
	_draw_index(Vector2.ZERO, ink)
	draw_set_transform(Vector2.ZERO)

	var pip := _tex(_suits() + "%s_7.png" % suit)
	if value == "A":
		var big := _tex(_suits() + "%s_ace.png" % suit)
		draw_texture(big, ((SIZE - big.get_size()) / 2).floor() + lift)
	elif value in ["J", "Q", "K"]:
		var fig := _tex("figures/%s%s.png" % [suit, value])
		draw_texture(fig, ((SIZE - fig.get_size()) / 2).floor() + lift)
	else:
		for p in PIP_POSITIONS[value]:
			var c := Vector2(PIP_X[p[0]], PIP_Y[p[1]]) + lift
			if p[1] > 3:
				# los pips de la mitad inferior van invertidos, como en la baraja real
				draw_set_transform(c, PI)
				draw_texture(pip, -Vector2(3, 3) - Vector2(1, 1))
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture(pip, c - Vector2(3, 3))

	if special != "":
		draw_texture(_tex("cards/special_%s.png" % special), lift)
		draw_texture(_tex("icons/badge_%s.png" % special), Vector2(SIZE.x - 12, 3) + lift)
	_draw_edition()
	if matched:
		draw_rect(Rect2(Vector2(1, 1), SIZE - Vector2(2, 2)), Color(Palette.NIGHT, 0.2))
		_draw_shine()
	_draw_highlight()


## Franja blanca inclinada que baja de arriba a la izquierda hacia abajo a la
## derecha, recortada a la carta.
func _draw_shine() -> void:
	var t := _shine / SHINE_PERIOD
	var x := floorf(lerpf(-SHINE_WIDTH - 30.0, SIZE.x + 6.0, t))
	var y := floorf(lerpf(-24.0, 12.0, t))
	var skew := 30.0  # desplazamiento horizontal a lo alto de la carta (≈ skewX -30°)
	var pts := PackedVector2Array([
		Vector2(x + skew, y), Vector2(x + skew + SHINE_WIDTH, y),
		Vector2(x + SHINE_WIDTH, y + SIZE.y + 30.0), Vector2(x, y + SIZE.y + 30.0),
	])
	var card := PackedVector2Array([Vector2(2, 2), Vector2(SIZE.x - 2, 2), Vector2(SIZE.x - 2, SIZE.y - 2), Vector2(2, SIZE.y - 2)])
	for poly in Geometry2D.intersect_polygons(pts, card):
		draw_colored_polygon(poly, Color(1, 1, 1, 0.3))


## Acabado de la cara: holo = franjas de colores; fantasma = velo frío.
func _draw_edition() -> void:
	match edition:
		"holo":
			var cols := [Palette.MAGENTA, Palette.GOLD, Palette.MINT, Palette.CYAN, Palette.ORCHID]
			for i in range(-4, 9):
				var x := float(i * 8)
				var c: Color = cols[posmod(i, cols.size())]
				var pts := PackedVector2Array([Vector2(x, 63), Vector2(x + 4, 63), Vector2(x + 4 + 40, 1), Vector2(x + 40, 1)])
				# recorta a la carta: los polígonos se salen y se pintan con alfa bajo
				var clipped := Geometry2D.intersect_polygons(pts, PackedVector2Array([Vector2(2, 2), Vector2(46, 2), Vector2(46, 62), Vector2(2, 62)]))
				for poly in clipped:
					draw_colored_polygon(poly, Color(c, 0.16))
			draw_rect(Rect2(Vector2(1, 1), SIZE - Vector2(2, 2)), Palette.ORCHID, false, 1.0)
			draw_string(FONT, Vector2(3, 61), "H", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Palette.MAGENTA)
		"ghost":
			draw_rect(Rect2(Vector2(2, 2), SIZE - Vector2(4, 4)), Color(Palette.SKY, 0.22))
			for i in range(0, 44, 4):
				draw_rect(Rect2(Vector2(2 + i, 1), Vector2(2, 1)), Palette.MINT)
				draw_rect(Rect2(Vector2(2 + i, 62), Vector2(2, 1)), Palette.MINT)
		"marked":
			draw_rect(Rect2(Vector2(3, 54), Vector2(7, 7)), Palette.GOLD)
			draw_rect(Rect2(Vector2(4, 55), Vector2(5, 5)), Palette.INK, false, 1.0)


## Dorso: la edición Marcada enseña el valor; Photographic Memory, un ojo.
func _draw_back_marks() -> void:
	if edition == "marked":
		draw_rect(Rect2(Vector2(14, 22), Vector2(20, 20)), Palette.INK)
		draw_rect(Rect2(Vector2(15, 23), Vector2(18, 18)), Palette.CREAM)
		var w := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(FONT, Vector2(24 - w / 2, 31), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Palette.suit_color(suit))
		draw_texture(_tex(_suits() + "%s_5.png" % suit), Vector2(22, 33))
	elif edition == "holo":
		draw_rect(Rect2(Vector2(1, 1), SIZE - Vector2(2, 2)), Color(Palette.ORCHID, 0.9), false, 1.0)
	if seen_mark:
		draw_rect(Rect2(Vector2(35, 5), Vector2(9, 6)), Palette.INK)
		draw_rect(Rect2(Vector2(36, 6), Vector2(7, 4)), Palette.CREAM)
		draw_rect(Rect2(Vector2(38, 6), Vector2(3, 4)), Palette.CYAN)
		draw_rect(Rect2(Vector2(39, 7), Vector2(1, 2)), Palette.INK)


## Cara sin palo (The Thief): valor grande y gris, sin pips ni color.
func _draw_hidden_suit() -> void:
	var ink := Palette.DUSK
	draw_string(FONT, Vector2(3, 9), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)
	var w := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(FONT, Vector2(24 - w / 2, 37), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	draw_string(FONT, Vector2(20, 54), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Palette.STONE)
	if matched:
		draw_rect(Rect2(Vector2(1, 1), SIZE - Vector2(2, 2)), Color(Palette.NIGHT, 0.2))
		_draw_shine()


func _draw_highlight() -> void:
	if highlight.a > 0.0:
		var s := MINI_SIZE if mini else SIZE
		draw_rect(Rect2(Vector2.ZERO, s), highlight, false, 2.0)


func _draw_mini() -> void:
	var s := MINI_SIZE
	draw_rect(Rect2(Vector2(1, 0), s - Vector2(2, 0)), Palette.INK)
	draw_rect(Rect2(Vector2(0, 1), s - Vector2(0, 2)), Palette.INK)
	var hov := _hover and interactive
	draw_rect(Rect2(Vector2(1, 1), s - Vector2(2, 2)), Palette.PINK if hov else Palette.CREAM)
	var ink := Palette.suit_color(suit)
	draw_string(FONT, Vector2(3, 10), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)
	var pip := _tex(_suits() + "%s_7.png" % suit)
	draw_texture(pip, Vector2(s.x - 9, s.y - 9))
	if special != "":
		draw_texture(_tex("icons/badge_%s.png" % special), Vector2(2, s.y - 11))
	if edition != "":
		var ec: Color = {"holo": Palette.MAGENTA, "ghost": Palette.MINT, "marked": Palette.GOLD}[edition]
		draw_rect(Rect2(Vector2(s.x - 7, 2), Vector2(5, 5)), Palette.INK)
		draw_rect(Rect2(Vector2(s.x - 6, 3), Vector2(3, 3)), ec)
	_draw_highlight()


func _draw_index(origin: Vector2, ink: Color) -> void:
	draw_string(FONT, origin + Vector2(3, 9), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)
	draw_texture(_tex(_suits() + "%s_5.png" % suit), origin + Vector2(4, 11))


func _suits() -> String:
	return "suits4/" if Palette.four_color() else "suits/"


static var _cache := {}


static func _tex(rel: String) -> Texture2D:
	if not _cache.has(rel):
		_cache[rel] = load(ART + rel)
	return _cache[rel]
