class_name IconButton
extends Button
## Botón cuadrado con un icono dibujado en pixel art: tuerca (opciones),
## puerta (salir) o flechas del carrusel. La tuerca gira al pasar por encima.

var kind := "gear"
var _t := 0.0
var _hover := false
var _spin := 0.0


func _init(p_kind := "gear") -> void:
	kind = p_kind
	text = ""
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(26, 26) if kind in ["gear", "exit"] else Vector2(28, 32)
	size = custom_minimum_size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pivot_offset = size / 2
	mouse_entered.connect(func(): _hover = true)
	mouse_exited.connect(func(): _hover = false)
	pressed.connect(func():
		scale = Vector2(0.85, 0.85)
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


func _process(delta: float) -> void:
	_t += delta
	_spin += delta * (3.0 if _hover else 0.0)
	queue_redraw()


func _draw() -> void:
	var c := size / 2
	var ink := Palette.INK
	var fill := Palette.GOLD if _hover else Palette.CREAM
	match kind:
		"gear":
			draw_circle(c, 12.0, Color(ink, 0.55))
			for i in 8:
				var a := _spin + i * TAU / 8
				var d := Vector2(cos(a), sin(a))
				var p := c + d * 8.5
				draw_colored_polygon(_quad(p, d, 3.5, 3.0), ink)
				draw_colored_polygon(_quad(p, d, 2.5, 2.0), fill)
			draw_circle(c, 8.0, ink)
			draw_circle(c, 7.0, fill)
			draw_circle(c, 3.0, ink)
		"exit":
			draw_circle(c, 12.0, Color(ink, 0.55))
			draw_rect(Rect2(c.x - 6, c.y - 8, 10, 16), ink)
			draw_rect(Rect2(c.x - 5, c.y - 7, 8, 14), Color("#7a5232") if not _hover else Palette.ORANGE)
			draw_rect(Rect2(c.x + 1, c.y, 1, 2), Palette.GOLD)
			var k := 2.0 + (sin(_t * 6.0) * 1.0 if _hover else 0.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(5 + k, -3), c + Vector2(9 + k, 0), c + Vector2(5 + k, 3)]), fill)
		"left", "right":
			var s := -1.0 if kind == "left" else 1.0
			var bob := sin(_t * 4.0) * 1.5 * s
			var pts := PackedVector2Array([c + Vector2(-6 * s + bob, -10), c + Vector2(7 * s + bob, 0), c + Vector2(-6 * s + bob, 10)])
			var outline := PackedVector2Array([c + Vector2(-8 * s + bob, -13), c + Vector2(10 * s + bob, 0), c + Vector2(-8 * s + bob, 13)])
			draw_colored_polygon(outline, ink)
			draw_colored_polygon(pts, fill)


func _quad(p: Vector2, d: Vector2, along: float, across: float) -> PackedVector2Array:
	var n := Vector2(-d.y, d.x)
	return PackedVector2Array([p - d * along - n * across, p + d * along - n * across, p + d * along + n * across, p - d * along + n * across])
