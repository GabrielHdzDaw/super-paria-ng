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

## Carta ya emparejada: se atenúa y no reacciona al ratón.
@export var matched := false:
	set(v):
		matched = v
		queue_redraw()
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
	if not _tilt.update(delta):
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
		_draw_highlight()
		return
	draw_texture(_tex("cards/card_front.png"), lift)
	var ink := Palette.suit_color(suit)

	# índice de esquina (arriba izquierda y abajo derecha girado)
	_draw_index(lift, ink)
	draw_set_transform(SIZE + lift, PI)
	_draw_index(Vector2.ZERO, ink)
	draw_set_transform(Vector2.ZERO)

	var pip := _tex("suits/%s_7.png" % suit)
	if value == "A":
		var big := _tex("suits/%s_11.png" % suit)
		draw_texture(big, (SIZE - big.get_size()) / 2 + lift)
	elif value in ["J", "Q", "K"]:
		var fig := _tex("figures/%s%s.png" % [suit, value])
		draw_texture(fig, (SIZE - fig.get_size()) / 2 + lift)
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
		var border: Color = {"gold": Palette.GOLD, "glass": Palette.CYAN, "clock": Palette.CREAM, "bomb": Palette.ORANGE}[special]
		draw_rect(Rect2(Vector2(1, 1) + lift, SIZE - Vector2(2, 2)), border, false, 1.0)
		draw_texture(_tex("icons/badge_%s.png" % special), Vector2(SIZE.x - 11, 2) + lift)
	if matched:
		draw_rect(Rect2(Vector2(1, 1), SIZE - Vector2(2, 2)), Color(Palette.NIGHT, 0.35))
	_draw_highlight()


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
	var pip := _tex("suits/%s_7.png" % suit)
	draw_texture(pip, Vector2(s.x - 9, s.y - 9))
	if special != "":
		draw_texture(_tex("icons/badge_%s.png" % special), Vector2(2, s.y - 11))
	_draw_highlight()


func _draw_index(origin: Vector2, ink: Color) -> void:
	draw_string(FONT, origin + Vector2(3, 9), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)
	draw_texture(_tex("suits/%s_5.png" % suit), origin + Vector2(4, 11))


static var _cache := {}


static func _tex(rel: String) -> Texture2D:
	if not _cache.has(rel):
		_cache[rel] = load(ART + rel)
	return _cache[rel]
