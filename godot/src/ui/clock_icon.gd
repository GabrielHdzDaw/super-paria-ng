class_name ClockIcon
extends Control
## Cronómetro en píxeles: la aguja gira mientras corre; con poco tiempo se pone
## rojo y tiembla.

const STRIP: Texture2D = preload("res://assets/art/placeholder/icons/clock_strip.png")
const FRAMES := 8

var running := false
var warning := false
var _frame := 0
var _acc := 0.0
var _scale := 2


func _init(p_scale := 2) -> void:
	_scale = p_scale
	custom_minimum_size = Vector2(11, 12) * _scale
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if running:
		_acc += delta
		if _acc >= 0.125:
			_acc = 0.0
			_frame = (_frame + 1) % FRAMES
	queue_redraw()


func _draw() -> void:
	var off := Vector2.ZERO
	if warning:
		off = Vector2(randi_range(-1, 1), randi_range(-1, 1))
	var src := Rect2(_frame * 11, 0, 11, 12)
	var col := Color(1, 0.55, 0.55) if warning else Color.WHITE
	draw_texture_rect_region(STRIP, Rect2(off, Vector2(11, 12) * _scale), src, col)
