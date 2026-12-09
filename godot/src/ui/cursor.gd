extends CanvasLayer
## Cursor de guante pixelado, dibujado por el juego (así escala con la
## ventana y se puede animar):
##   - normal: respira despacio (sube y baja 1 píxel)
##   - encima de algo que se puede pulsar: da toquecitos con el índice
##   - al pulsar: se aplasta, el dedo se hunde y salta una chispa
##   - encima de un botón desactivado y pulsando: niega con la mano
## En móvil no existe, y se puede quitar en Opciones > Juego.

const ART := "res://assets/art/cursor/"
const HOTSPOT := Vector2(5, 0)  # punta del índice

var _hand := Sprite2D.new()
var _root := Node2D.new()
var _tex := {}
var _t := 0.0
var _pressed := false
var _over := false
var _hover_target: Control
var _shake := 0.0
var _inside := true
var _enabled := false


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["point", "tap", "press"]:
		_tex[n] = load(ART + n + ".png")
	_hand.texture = _tex["point"]
	_hand.centered = false
	_hand.offset = -HOTSPOT
	_hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_hand)
	add_child(_root)
	refresh()


## Activa o quita el cursor según el ajuste (lo llama Session al aplicar).
func refresh() -> void:
	_enabled = not Session.mobile and Session.settings.get("custom_cursor", true) \
		and DisplayServer.get_name() != "headless"
	_root.visible = _enabled
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if _enabled else Input.MOUSE_MODE_VISIBLE
	set_process(_enabled)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_inside = false
		_root.visible = false
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		_inside = true
		_root.visible = _enabled


func _input(event: InputEvent) -> void:
	if not _enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pressed = event.pressed
		if event.pressed:
			var c := get_viewport().gui_get_hovered_control()
			if c is BaseButton and (c as BaseButton).disabled:
				_shake = 0.3
			else:
				_spark()
				_squash()


func _process(delta: float) -> void:
	_t += delta
	_root.position = get_viewport().get_mouse_position().round()
	_over = _clickable(get_viewport().gui_get_hovered_control())
	var frame := "point"
	var bob := 0.0
	if _pressed:
		frame = "press"
	elif _over:
		# toquecito cada 0,45 s: dos fotogramas con el dedo doblado
		frame = "tap" if fmod(_t, 0.45) < 0.12 else "point"
	else:
		bob = round(sin(_t * 3.0) * 0.6)
	_hand.texture = _tex[frame]
	var shake_x := 0.0
	if _shake > 0.0:
		_shake -= delta
		shake_x = round(sin(_shake * 60.0) * 2.0)
	_hand.position = Vector2(shake_x, bob)


func _clickable(c: Control) -> bool:
	if c == null:
		return false
	if c is BaseButton:
		return not (c as BaseButton).disabled
	if c is CardView:
		return (c as CardView).interactive and not (c as CardView).face_up
	if c is JokerView or c is Slider or c is TabBar:
		return true
	return c.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND


## Al pulsar: la mano se aplasta un instante y vuelve con rebote.
func _squash() -> void:
	var tw := create_tween()
	_root.scale = Vector2(1.15, 0.85)
	tw.tween_property(_root, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Chispa de cuatro rayitas en la punta del dedo.
func _spark() -> void:
	var s := Node2D.new()
	s.position = _root.position
	add_child(s)
	move_child(s, 0)
	var lines: Array[Line2D] = []
	for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0.4), Vector2(1, 0.4)]:
		var l := Line2D.new()
		l.width = 1.0
		l.default_color = Palette.GOLD
		l.points = PackedVector2Array([d * 3.0, d * 5.0])
		l.set_meta("dir", d)
		s.add_child(l)
		lines.append(l)
	var tw := s.create_tween()
	tw.tween_method(func(k: float):
		for l in lines:
			var d: Vector2 = l.get_meta("dir")
			l.points = PackedVector2Array([(d * (3.0 + k * 4.0)).round(), (d * (5.0 + k * 5.0)).round()])
		s.modulate.a = 1.0 - k, 0.0, 1.0, 0.22)
	tw.tween_callback(s.queue_free)
