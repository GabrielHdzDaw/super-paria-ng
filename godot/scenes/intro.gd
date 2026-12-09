extends Control
## Intro del estudio: la tele de Chafatronics cae, se enciende como un CRT
## (línea que se abre), guiña y aparece el rótulo letra a letra. Un clic la
## salta.

const ART := "res://assets/art/placeholder/studio/"
const NEXT := "res://scenes/main_menu.tscn"
const SCALE := 3

var _tv: TextureRect
var _screen_glow: ColorRect
var _done := false


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Palette.INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_tv = TextureRect.new()
	_tv.texture = load(ART + "tv_off.png")
	_tv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tv.scale = Vector2(SCALE, SCALE)
	_tv.size = _tv.texture.get_size()
	_tv.pivot_offset = Vector2(_tv.size.x / 2, _tv.size.y)
	# el pivote está abajo en el centro: la escala crece hacia arriba desde ahí
	var tv_pos := Vector2(320 - _tv.size.x / 2.0, 208 - _tv.size.y)
	_tv.position = tv_pos - Vector2(0, 200)
	add_child(_tv)

	# línea de encendido sobre la pantalla (coordenadas de la textura)
	_screen_glow = ColorRect.new()
	_screen_glow.color = Palette.SKY
	_screen_glow.position = Vector2(9, 24)
	_screen_glow.size = Vector2(23, 1)
	_screen_glow.scale = Vector2(0, 1)
	_screen_glow.pivot_offset = Vector2(11.5, 0.5)
	_tv.add_child(_screen_glow)

	var word := TextureRect.new()
	word.texture = load(ART + "wordmark.png")
	word.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	word.scale = Vector2(2, 2)
	word.size = word.texture.get_size()
	word.position = Vector2(320 - word.size.x, 228).round()
	add_child(word)
	# el rótulo se destapa de izquierda a derecha con una cortina
	var cover := ColorRect.new()
	cover.color = Palette.INK
	cover.position = word.position - Vector2(2, 2)
	cover.size = word.size * 2 + Vector2(4, 4)
	add_child(cover)

	var sub := UI.text("PRESENTA", Palette.STONE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0, 278)
	sub.size = Vector2(640, 20)
	sub.modulate.a = 0.0
	add_child(sub)

	var tw := create_tween()
	tw.tween_interval(0.25)
	# cae y rebota aplastándose
	tw.tween_property(_tv, "position", tv_pos, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): Audio.play_sfx("deal", -2.0, 0.7))
	tw.tween_property(_tv, "scale", Vector2(SCALE * 1.15, SCALE * 0.8), 0.06)
	tw.tween_property(_tv, "scale", Vector2(SCALE, SCALE), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# encendido CRT: línea que se abre y luego la cara
	tw.tween_interval(0.15)
	tw.tween_callback(func(): Audio.play_sfx("woosh", -6.0, 1.4))
	tw.tween_property(_screen_glow, "scale", Vector2(1, 1), 0.12)
	tw.tween_property(_screen_glow, "scale", Vector2(1, 19), 0.08)
	tw.tween_callback(func():
		_tv.texture = load(ART + "tv_on.png")
		_screen_glow.visible = false)
	# rótulo
	tw.tween_property(cover, "position:x", cover.position.x + cover.size.x, 0.45).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func(): Audio.play_sfx("wow", -6.0)).set_delay(0.05)
	tw.tween_property(sub, "modulate:a", 1.0, 0.3)
	# un guiño: la tele parpadea un instante
	tw.tween_interval(0.35)
	tw.tween_callback(func(): _tv.texture = load(ART + "tv_off.png"))
	tw.tween_interval(0.07)
	tw.tween_callback(func(): _tv.texture = load(ART + "tv_on.png"))
	tw.tween_interval(1.1)
	tw.tween_callback(_finish)


func _finish() -> void:
	if _done:
		return
	_done = true
	Scenes.go(NEXT, Scenes.Kind.IRIS)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed or event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		_finish()
