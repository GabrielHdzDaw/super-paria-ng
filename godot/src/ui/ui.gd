class_name UI
extends RefCounted
## Utilidades de interfaz: etiquetas con las fuentes del juego, textos
## flotantes, shake y animaciones de entrada.

const TITLE_FONT: FontFile = preload("res://assets/fonts/Jersey10-Regular.ttf")
const BODY_FONT: FontFile = preload("res://assets/fonts/Silkscreen-Regular.ttf")


## Etiqueta con la fuente de titulares (Jersey 10, tamaños múltiplos de 20).
static func title(text: String, size := 20, color := Palette.CREAM, outline := 4) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = TITLE_FONT
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = Palette.INK
	ls.shadow_size = 1
	ls.shadow_color = Palette.INK
	ls.shadow_offset = Vector2(0, 2)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Etiqueta de texto (Silkscreen 8 o 16).
static func text(t: String, color := Palette.CREAM, size := 8) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.pressed.connect(func(): Audio.play_sfx("click", -4.0); cb.call())
	b.mouse_entered.connect(func(): if not b.disabled: Audio.play_sfx("click", -14.0, 1.4))
	return b


## Panel con el marco blanco de SuperParia.
static func panel() -> PanelContainer:
	return PanelContainer.new()


## Texto que sube y se desvanece.
static func float_text(parent: Node, t: String, pos: Vector2, color := Palette.CREAM, size := 20) -> void:
	var l := title(t, size, color, 4)
	parent.add_child(l)
	l.position = (pos - Vector2(l.get_minimum_size().x / 2, 0)).round()
	l.z_index = 50
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 18, 0.7).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.45)
	tw.tween_callback(l.queue_free)


## Vibración tipo "rumble" sobre la posición del nodo.
static func shake(node: CanvasItem, strength := 6.0, duration := 0.3) -> void:
	if not Session.settings.get("shake", true):
		return
	var base: Vector2 = node.get_meta("shake_base", node.position)
	node.set_meta("shake_base", base)
	var tw := node.create_tween()
	var steps := int(duration / 0.03)
	for i in steps:
		var k := 1.0 - float(i) / steps
		var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * k
		tw.tween_property(node, "position", (base + off).round(), 0.03)
	tw.tween_property(node, "position", base, 0.03)
	tw.tween_callback(func(): node.remove_meta("shake_base"))


## Entrada con rebote (escala de 0 a 1), con retraso opcional.
static func pop_in(node: Control, delay := 0.0) -> void:
	node.pivot_offset = node.size / 2
	node.scale = Vector2.ZERO
	var tw := node.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(node, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Pequeño "bump" al cambiar un número.
static func bump(node: Control) -> void:
	node.pivot_offset = node.size / 2
	var tw := node.create_tween()
	tw.tween_property(node, "scale", Vector2(1.25, 1.25), 0.06)
	tw.tween_property(node, "scale", Vector2.ONE, 0.12)


## Partículas de destello en píxeles, de un solo uso.
static func burst(parent: Node, pos: Vector2, colors: Array = [Palette.GOLD, Palette.CREAM, Palette.MAGENTA], amount := 16) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 110.0
	p.gravity = Vector2(0, 220)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([colors[0], colors[1 % colors.size()], colors[2 % colors.size()]])
	p.color_initial_ramp = g
	p.z_index = 40
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
