extends Control
## Intro del estudio: sobre fondo blanco, las letras del logo de Chafatronics
## (dibujadas a mano) aparecen una detrás de otra y no dejan de temblar,
## como un dibujo animado a pocos fotogramas. Un clic la salta.

const ART := "res://assets/art/studio/"
const NEXT := "res://scenes/main_menu.tscn"
## Posición de cada letra (C H A F A T R O N I C S) dentro del logo.
const LETTERS := [
	Vector2(0, 4), Vector2(49, 4), Vector2(92, 8), Vector2(132, 3),
	Vector2(163, 8), Vector2(194, 0), Vector2(239, 11), Vector2(278, 12),
	Vector2(321, 0), Vector2(367, 7), Vector2(382, 5), Vector2(422, 2),
]
const LOGO_SIZE := Vector2(460, 94)
const STEP := 0.11        # segundos entre letra y letra
const JITTER_FPS := 12.0  # el temblor va a "fotogramas de dibujo animado"

var _letters: Array[TextureRect] = []
var _homes: Array[Vector2] = []
var _shown := 0
var _jitter_t := 0.0
var _done := false


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var origin := (Vector2(320, 166) - LOGO_SIZE / 2).round()
	for i in LETTERS.size():
		var l := TextureRect.new()
		l.texture = load(ART + "logo_%02d.png" % i)
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		l.size = l.texture.get_size()
		l.pivot_offset = (l.size / 2).round()
		l.position = origin + LETTERS[i]
		l.visible = false
		add_child(l)
		_letters.append(l)
		_homes.append(l.position)

	var sub := UI.text("PRESENTA", Palette.INK)
	# sobre blanco, sin la sombra ni el contorno del tema
	sub.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	sub.add_theme_constant_override("outline_size", 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0, origin.y + LOGO_SIZE.y + 18)
	sub.size = Vector2(640, 20)
	sub.modulate.a = 0.0
	add_child(sub)

	var tw := create_tween()
	tw.tween_interval(0.4)
	for i in _letters.size():
		tw.tween_callback(_pop.bind(i))
		tw.tween_interval(STEP)
	tw.tween_interval(0.35)
	tw.tween_property(sub, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.4)
	tw.tween_callback(_finish)


## Una letra entra de golpe: grande, se encoge con rebote y empieza a temblar.
func _pop(i: int) -> void:
	var l := _letters[i]
	l.visible = true
	l.scale = Vector2(1.7, 1.7)
	l.rotation = randf_range(-0.25, 0.25)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "rotation", 0.0, 0.18)
	tw.chain().tween_callback(func(): _shown = maxi(_shown, i + 1))
	Audio.play_sfx("deal", -8.0, 0.9 + i * 0.05)


func _process(delta: float) -> void:
	_jitter_t += delta
	if _jitter_t < 1.0 / JITTER_FPS:
		return
	_jitter_t = 0.0
	for i in _shown:
		var l := _letters[i]
		l.position = _homes[i] + Vector2(randi_range(-1, 1), randi_range(-1, 1))
		l.rotation = randf_range(-0.03, 0.03)


func _finish() -> void:
	if _done:
		return
	_done = true
	Scenes.go(NEXT, Scenes.Kind.IRIS)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed or event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		_finish()
