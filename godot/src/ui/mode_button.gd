class_name ModeButton
extends Button
## Botón de la columna izquierda del menú: una etiqueta oscura con una pestaña
## del color del modo. El elegido se llena de ese color y sale hacia la derecha.

const HEIGHT := 30.0
const SMALL_HEIGHT := 24.0
const SLANT := 8.0      # lo que se inclina el borde derecho
const REACH := 14.0     # lo que sale el elegido

var kind := ""
var small := false
var tint := Palette.CREAM
var chosen := false:
	set(v):
		chosen = v
		queue_redraw()
var _k := 0.0           # 0 normal, 1 elegido
var _label: Label


func _init(p_kind: String, title: String, color: Color, p_small := false) -> void:
	kind = p_kind
	small = p_small
	tint = color
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_label = UI.title(title, 20 if small else 30, Palette.CREAM, 0)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if small:
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)


## Coloca el botón. Se dibuja todo a mano, así que el tamaño lo pone el menú.
func place(r: Rect2) -> void:
	custom_minimum_size = r.size  # antes que el tamaño, que no puede ser menor
	position = r.position
	size = r.size


## Letra más pequeña, para los idiomas con nombres largos.
func shrink_text() -> void:
	_label.label_settings.font = UI.BIG_FONT
	_label.label_settings.font_size = UI.BIG_SIZE


func text_width() -> float:
	return _label.get_minimum_size().x


func _process(delta: float) -> void:
	var to := 1.0 if chosen else 0.0
	if _k != to:
		_k = move_toward(_k, to, delta * 7.0)
		queue_redraw()
	var x := 0.0 if small else roundf(14.0 + 8.0 * _ease())
	_label.position = Vector2(x, -1)
	_label.size = Vector2(size.x - x, size.y)
	var on := _k > 0.5
	_label.label_settings.font_color = Palette.INK if on else Palette.CREAM
	_label.label_settings.shadow_color = Color.TRANSPARENT if on else Palette.INK


func _ease() -> float:
	return 1.0 - pow(1.0 - _k, 3.0)


func _shape(w: float, grow: float) -> PackedVector2Array:
	var cut := 4.0 if small else SLANT
	return PackedVector2Array([Vector2(-grow, -grow), Vector2(w + grow, -grow),
		Vector2(w - cut + grow, size.y + grow), Vector2(-grow, size.y + grow)])


func _draw() -> void:
	var e := _ease()
	var w := roundf(size.x + (0.0 if small else REACH * e))
	var down := Vector2(0, 1) if button_pressed or is_pressed() else Vector2.ZERO
	draw_set_transform(Vector2(0, 2))
	draw_colored_polygon(_shape(w, 1), Color(Palette.INK, 0.6))
	draw_set_transform(down)
	draw_colored_polygon(_shape(w, 1), Palette.INK)
	draw_colored_polygon(_shape(w, 0), Palette.NIGHT.lerp(tint, e))
	if small:
		draw_rect(Rect2(0, size.y - 2, w - 4, 2), tint.darkened(0.35 * e))
	else:
		draw_rect(Rect2(0, 0, 5, size.y), tint.lerp(Palette.CREAM, e))
		if e > 0.0:
			# flecha que señala la imagen
			var c := Vector2(w - 20, size.y / 2)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -6), c + Vector2(5, 0), c + Vector2(-4, 6)]), Color(Palette.INK, e))
