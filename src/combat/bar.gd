class_name CombatBar
extends Control
## Barra con número: vida, escudo o tiempo hasta el siguiente ataque.

var color := Palette.RED
var value := 0.0
var top := 1.0
var _ghost := 0.0
var _label: Label


static func make(p_size: Vector2, p_color: Color, with_text := true) -> CombatBar:
	var b := CombatBar.new()
	b.custom_minimum_size = p_size
	b.size = p_size
	b.color = p_color
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if with_text:
		b._label = UI.title("", 20, Palette.CREAM, 4)
		b._label.size = Vector2(p_size.x, 20)
		b._label.position = Vector2(0, roundf(p_size.y / 2 - 12))
		b._label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(b._label)
	return b


func show_value(v: float, p_top: float, text := "") -> void:
	if v == value and p_top == top and (_label == null or _label.text == text):
		return
	value = v
	top = maxf(p_top, 0.001)
	if _label:
		_label.text = text
	queue_redraw()


func _process(delta: float) -> void:
	# la franja clara tarda en bajar: se ve cuánto ha quitado el golpe
	if _ghost != value:
		_ghost = value if _ghost < value else maxf(value, _ghost - top * delta * 0.8)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2(-2, -2), size + Vector2(4, 4)), Palette.INK)
	draw_rect(Rect2(Vector2.ZERO, size), color.darkened(0.72))
	draw_rect(Rect2(0, 0, roundf(size.x * clampf(_ghost / top, 0, 1)), size.y), Palette.CREAM)
	var w := roundf(size.x * clampf(value / top, 0, 1))
	draw_rect(Rect2(0, 0, w, size.y), color)
	draw_rect(Rect2(0, 0, w, 2), color.lightened(0.35))
