@tool
class_name CardView
extends Control
## Carta dibujada por código, como en la versión Angular: solo hay sprites
## de los palos y de las figuras; los números y los pips se componen aquí.

signal pressed

const SIZE := Vector2(48, 64)
## Modalidad ILUSTRADA (CardStyle): cartas cuadradas con dibujo.
const SQUARE_SIZE := Vector2(44, 44)
const SQUARE_MINI := Vector2(24, 24)
const SQUARE_ART := "res://assets/art/square/"
const ART := "res://assets/art/placeholder/"
const FONT: FontFile = preload("res://assets/fonts/numbers/Silkscreen-Regular.ttf")
const STRENGTH_FONT: FontFile = preload("res://assets/fonts/numbers/Jersey10-Regular.ttf")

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
		queue_redraw()
## Marca de "ya vista" en el dorso (comodín Photographic Memory).
var seen_mark := false:
	set(v):
		seen_mark = v
		queue_redraw()
## Número en la esquina de la carta ilustrada (Combate). 0 = sin número.
var strength := 0:
	set(v):
		strength = v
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
		custom_minimum_size = (SQUARE_MINI if square else MINI_SIZE) if v else card_size()
		size = custom_minimum_size
		tilt_enabled = not v
		_tilt.resize(card_size())
		material = null if v else _tilt.material
		pivot_offset = size / 2
		queue_redraw()
var data: CardData
## Carta cuadrada ilustrada. Por defecto, la modalidad activa.
var square := false:
	set(v):
		square = v
		mini = mini  # recalcula el tamaño
		queue_redraw()

var _hover := false
## Tilt 3D con brillo al pasar el ratón (como en Angular). Se desactiva en mini.
var spatial := false
## La mesa inclinada mueve el dibujo: corrige el ratón para que coincida.
var to_flat: Callable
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
	mouse_filter = Control.MOUSE_FILTER_STOP
	material = _tilt.material
	square = CardStyle.square()


## Tamaño de esta carta (sin contar la versión mini).
func card_size() -> Vector2:
	return SQUARE_SIZE if square else SIZE


## Tamaño de las cartas de la modalidad activa.
static func view_size() -> Vector2:
	return SQUARE_SIZE if CardStyle.square() else SIZE


func _ready() -> void:
	mouse_entered.connect(func():
		_hover = true
		if tilt_enabled and not mini and not Session.mobile:
			Audio.play_sfx("ui_hover", -16.0, randf_range(0.9, 1.1))
		queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		_tilt.leave()
		set_process(true)
		queue_redraw())
	set_process(false)


func _process(delta: float) -> void:
	if _tilt.is_hovered() and not CardTilt.under_pointer(self):
		_hover = false
		_tilt.leave()
		queue_redraw()
	var tilting := _tilt.update(delta)
	var shining := matched and face_up and not mini and not spatial
	if shining:
		_shine = fmod(_shine + delta, SHINE_PERIOD)
		queue_redraw()
	if not tilting and not shining:
		set_process(false)
	z_index = 1 if _tilt.is_hovered() else 0


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(to_flat.call(point) if to_flat.is_valid() else point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and tilt_enabled:
		if CardTilt.under_pointer(self):
			_tilt.motion(to_flat.call(event.position) if to_flat.is_valid() else event.position)
		set_process(true)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()
	# en táctil el "ratón" se queda donde levantas el dedo y nunca sale de la
	# carta: al soltar, la carta vuelve a su sitio
	if Session.mobile and event is InputEventMouseButton and not event.pressed:
		_hover = false
		_tilt.leave()
		set_process(true)
		queue_redraw()


## Voltea la carta con un "squash" horizontal.
func flip(to_face_up: bool, duration := 0.16) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "scale:x", 0.0, duration / 2)
	tw.tween_callback(func(): face_up = to_face_up)
	tw.tween_property(self, "scale:x", 1.0, duration / 2)


## Código de edición para el shader. Boca abajo no se ve (no delata la carta).
const EDITION_CODES := {"holo": 1, "ghost": 2, "marked": 3}


func surface_pose() -> Vector3:
	return _tilt.surface_pose()


func _draw() -> void:
	if spatial:
		return
	_tilt.material.set_shader_parameter("edition", EDITION_CODES.get(edition, 0) if face_up and not mini else 0)
	if mini:
		_draw_mini()
		return
	if square:
		_draw_square()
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
	var sz := card_size()
	var x := floorf(lerpf(-SHINE_WIDTH - 30.0, sz.x + 6.0, t))
	var y := floorf(lerpf(-24.0, 12.0, t))
	var skew := 30.0  # desplazamiento horizontal a lo alto de la carta (≈ skewX -30°)
	var pts := PackedVector2Array([
		Vector2(x + skew, y), Vector2(x + skew + SHINE_WIDTH, y),
		Vector2(x + SHINE_WIDTH, y + sz.y + 30.0), Vector2(x, y + sz.y + 30.0),
	])
	var card := PackedVector2Array([Vector2(2, 2), Vector2(sz.x - 2, 2), Vector2(sz.x - 2, sz.y - 2), Vector2(2, sz.y - 2)])
	for poly in Geometry2D.intersect_polygons(pts, card):
		draw_colored_polygon(poly, Color(1, 1, 1, 0.3))


## Acabado de la cara: holo = franjas de colores; fantasma = velo frío.
func _draw_edition() -> void:
	var sz := card_size()
	match edition:
		"holo":
			# el arcoíris lo pinta el shader (card_tilt.gdshader); aquí solo el marco y la H
			draw_rect(Rect2(Vector2(1, 1), sz - Vector2(2, 2)), Palette.ORCHID, false, 1.0)
			draw_string(FONT, Vector2(3, sz.y - 3), "H", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Palette.MAGENTA)
		"ghost":
			for i in range(0, sz.x - 4, 4):
				draw_rect(Rect2(Vector2(2 + i, 1), Vector2(2, 1)), Palette.MINT)
				draw_rect(Rect2(Vector2(2 + i, sz.y - 2), Vector2(2, 1)), Palette.MINT)
		"marked":
			draw_rect(Rect2(Vector2(3, sz.y - 10), Vector2(7, 7)), Palette.GOLD)
			draw_rect(Rect2(Vector2(4, sz.y - 9), Vector2(5, 5)), Palette.INK, false, 1.0)


## Dorso: la edición Marcada enseña el valor; Photographic Memory, un ojo.
func _draw_back_marks() -> void:
	var sz := card_size()
	if edition == "marked":
		var o := ((sz - Vector2(20, 20)) / 2).floor()
		draw_rect(Rect2(o, Vector2(20, 20)), Palette.INK)
		draw_rect(Rect2(o + Vector2(1, 1), Vector2(18, 18)), Palette.CREAM)
		if square:
			var fam := "X" if hide_suit else suit
			draw_texture_rect(_tex_sq("motif_%s_%s.png" % [value, fam]), Rect2(o + Vector2.ONE, Vector2(18, 18)), false)
		else:
			var w := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(FONT, o + Vector2(10 - w / 2, 9), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, _ink())
			draw_texture(_pip(), o + Vector2(8, 11))
	elif edition == "holo":
		draw_rect(Rect2(Vector2(1, 1), sz - Vector2(2, 2)), Color(Palette.ORCHID, 0.9), false, 1.0)
	if seen_mark:
		var x := sz.x - 13
		draw_rect(Rect2(Vector2(x, 5), Vector2(9, 6)), Palette.INK)
		draw_rect(Rect2(Vector2(x + 1, 6), Vector2(7, 4)), Palette.CREAM)
		draw_rect(Rect2(Vector2(x + 3, 6), Vector2(3, 4)), Palette.CYAN)
		draw_rect(Rect2(Vector2(x + 4, 7), Vector2(1, 2)), Palette.INK)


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
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), highlight, false, 4.0)


func _draw_mini() -> void:
	var s := SQUARE_MINI if square else MINI_SIZE
	draw_rect(Rect2(Vector2(1, 0), s - Vector2(2, 0)), Palette.INK)
	draw_rect(Rect2(Vector2(0, 1), s - Vector2(0, 2)), Palette.INK)
	var hov := _hover and interactive
	draw_rect(Rect2(Vector2(1, 1), s - Vector2(2, 2)), Palette.PINK if hov else Palette.CREAM)
	if square:
		var fam := "X" if hide_suit else suit
		draw_texture_rect(_tex_sq("face_%s.png" % fam), Rect2(Vector2.ZERO, s), false)
		draw_texture_rect(_tex_sq("motif_%s_%s.png" % [value, fam]), Rect2(3, 3, 18, 18), false)
		if not hide_suit:
			_family_mark(s - Vector2(4, 4))
		if hov:
			draw_rect(Rect2(Vector2.ZERO, s), Palette.PINK, false, 2)
	else:
		draw_string(FONT, Vector2(3, 10), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, _ink())
		draw_texture(_tex(_suits() + "%s_7.png" % suit), Vector2(s.x - 9, s.y - 9))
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


## Color de cada familia (palo) en las cartas ilustradas.
const FAMILY_COLOR := {"H": "RED", "D": "AMBER", "S": "BLUE", "C": "TEAL"}


func _ink() -> Color:
	return Palette.named(FAMILY_COLOR[suit]) if square else Palette.suit_color(suit)


func _pip() -> Texture2D:
	return _tex(_suits() + "%s_5.png" % suit)


## Carta cuadrada: marco de la familia, dibujo del valor, índice y palo.
# Marca geométrica para distinguir familias sin depender solo del color.
func _family_mark(at: Vector2) -> void:
	var ink := _ink()
	match suit:
		"H": draw_circle(at, 2.5, ink)
		"D": draw_rect(Rect2(at - Vector2(2, 2), Vector2(5, 5)), ink)
		"S":
			for i in 3:
				draw_rect(Rect2(at + Vector2(-i, i - 1), Vector2(i * 2 + 1, 1)), ink)
		"C":
			draw_rect(Rect2(at - Vector2(2, 0), Vector2(5, 1)), ink)
			draw_rect(Rect2(at - Vector2(0, 2), Vector2(1, 5)), ink)


func _draw_square() -> void:
	var s := SQUARE_SIZE
	if not face_up:
		draw_texture(_tex_sq("back.png"), Vector2.ZERO)
		_draw_back_marks()
		_draw_highlight()
		return
	var fam := "X" if hide_suit else suit
	draw_texture(_tex_sq("face_%s.png" % fam), Vector2.ZERO)
	if special != "":
		draw_texture(_tex_sq("special_%s.png" % special), Vector2.ZERO)
	draw_texture(_tex_sq("motif_%s_%s.png" % [value, fam]), Vector2(9, 10) if strength == 0 else Vector2(12, 12))
	if not hide_suit:
		_family_mark(s - Vector2(6, 6))
	if strength > 0:
		_draw_strength()
	if special != "":
		draw_texture(_tex("icons/badge_%s.png" % special), Vector2(s.x - 12, 3))
	_draw_edition()
	if matched:
		draw_rect(Rect2(Vector2(1, 1), s - Vector2(2, 2)), Color(Palette.NIGHT, 0.2))
		_draw_shine()
	_draw_highlight()


func _draw_strength() -> void:
	var text := str(strength)
	var w := STRENGTH_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_rect(Rect2(2, 2, w + 4, 14), Palette.INK)
	draw_rect(Rect2(2, 2, w + 3, 13), _ink())
	draw_string(STRENGTH_FONT, Vector2(4, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.CREAM)


static func _tex_sq(rel: String) -> Texture2D:
	return _tex_abs(SQUARE_ART + rel)


static func _tex_abs(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


func _suits() -> String:
	return "suits4/" if Palette.four_color() else "suits/"


static var _cache := {}


static func _tex(rel: String) -> Texture2D:
	if not _cache.has(rel):
		_cache[rel] = load(ART + rel)
	return _cache[rel]
