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

var _hover := false


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())


func _gui_input(event: InputEvent) -> void:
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
	var lift := Vector2(0, -2) if _hover else Vector2.ZERO
	if _hover:
		draw_rect(Rect2(Vector2(1, 2), SIZE - Vector2(2, 0)), Palette.INK)
	if not face_up:
		draw_texture(_tex("cards/card_back.png"), lift)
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


func _draw_index(origin: Vector2, ink: Color) -> void:
	draw_string(FONT, origin + Vector2(3, 9), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)
	draw_texture(_tex("suits/%s_5.png" % suit), origin + Vector2(4, 11))


static var _cache := {}


static func _tex(rel: String) -> Texture2D:
	if not _cache.has(rel):
		_cache[rel] = load(ART + rel)
	return _cache[rel]
