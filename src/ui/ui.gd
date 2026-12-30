class_name UI
extends RefCounted
## Utilidades de interfaz: etiquetas con las fuentes del juego, textos
## flotantes, shake y animaciones de entrada.

const TITLE_FONT: FontFile = preload("res://assets/fonts/numbers/Jersey10-Regular.ttf")
const BODY_FONT: FontFile = preload("res://assets/fonts/numbers/Silkscreen-Regular.ttf")
## Texto grande (por defecto): Jersey 15, de la misma familia que los títulos.
const BIG_FONT: FontFile = preload("res://assets/fonts/numbers/Jersey15-Regular.ttf")
const BIG_SIZE := 15
## En pantallas pequeñas (móvil y consola portátil) el texto es algo mayor.
const SMALL_SCREEN_SIZE := 18

static var big_text := true


## Cambia la fuente de todo el tema (botones, etiquetas, tooltips). Las
## pantallas que ya están abiertas no cambian hasta que se vuelven a crear.
static func apply_text_size(big: bool) -> void:
	big_text = big
	var th := ThemeDB.get_project_theme()
	if th == null:
		return
	th.default_font = BIG_FONT if big else BODY_FONT
	th.default_font_size = body_size(8)
	for t in th.get_font_size_type_list():
		for n in th.get_font_size_list(t):
			th.set_font_size(n, t, body_size(8))
	# Jersey 15 tiene mucho interlineado: se recorta un poco en textos de varias líneas
	th.set_constant("line_spacing", "Label", -4 if big else 0)
	for t in th.get_font_type_list():
		for n in th.get_font_list(t):
			th.set_font(n, t, th.default_font)


## Tamaño real para un tamaño de diseño (8 o 16, pensado para Silkscreen).
static func body_size(design: int) -> int:
	if not big_text:
		return design
	return (SMALL_SCREEN_SIZE if Session.mobile or Session.handheld else BIG_SIZE) * design / 8


## Zonas muy llenas (tablas, pestañas): se quedan con el texto grande normal
## en las pantallas pequeñas, donde el mayor no cabe.
static func tight(root: Node) -> void:
	if not big_text or body_size(8) == BIG_SIZE:
		return
	for c: Node in [root] + root.find_children("*", "Control", true, false):
		if c is Button or (c is Label and c.label_settings == null):
			c.add_theme_font_size_override("font_size", BIG_SIZE)


## Etiqueta con la fuente de titulares (Jersey 10, tamaños múltiplos de 20).
static func title(text: String, size := 20, color := Palette.CREAM, outline := 4) -> Label:
	var l := Label.new()
	l.text = CardStyle.words(TranslationServer.translate(text)) if CardStyle.square() else text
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


## Etiqueta de texto (tamaño de diseño 8 o 16; con texto grande, Jersey 15).
static func text(t: String, color := Palette.CREAM, size := 8) -> Label:
	var l := Label.new()
	l.text = CardStyle.words(TranslationServer.translate(t)) if CardStyle.square() else t
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", body_size(size))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


const TOOL_NAMES := {"eye": "Ojo", "ice": "Hielo", "shield": "Escudo", "magnet": "Imán", "bolt": "Rayo", "rewind": "Rebobinar"}
const TOOL_HINTS := {"eye": "Revela todas las cartas", "ice": "Pausa el reloj 5 s", "shield": "Protege el siguiente combo", "magnet": "Revela la pareja de la carta abierta", "bolt": "Próximo combo ×2", "rewind": "Recupera la última racha rota antes de acertar"}

static func tool_button(id: String, cb: Callable) -> Button:
	var b := button(TranslationServer.translate(TOOL_NAMES[id]), cb)
	var badge: String = {"eye": "lantern", "ice": "frozen"}.get(id, id)
	b.icon = load("res://assets/art/placeholder/icons/badge_%s.png" % badge)
	b.tooltip_text = TranslationServer.translate(TOOL_HINTS[id])
	return b

static func button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = CardStyle.words(TranslationServer.translate(t)) if CardStyle.square() else t
	b.pressed.connect(cb)  # el sonido lo pone Audio a todos los botones
	return b


## Proyección de los objetos visibles sin cambiar sus controles.
static func display_3d(host: Node, items: Array) -> void:
	if Session.settings.table_3d:
		var stage = load("res://src/ui/display_3d.gd").new()
		stage.setup(host, items)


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
	var amount := Session.fx("shake")
	if amount <= 0.0:
		return
	strength *= amount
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
