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
## En consola portátil la mano es el doble de grande.
var _size := 1.0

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
# deslizamiento con el mando: de dónde viene y cuánto lleva (1 = llegó)
const GLIDE_TIME := 0.16
var _glide_from := Vector2.ZERO
var _glide_k := 1.0
var _trail_last := Vector2.ZERO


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
	_size = 2.0 if Session.handheld else 1.0
	_hand.scale = Vector2(_size, _size)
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
	var target := Gamepad.pointer()
	if _glide_k < 1.0:
		_glide_k = minf(1.0, _glide_k + delta / GLIDE_TIME)
		var e := 1.0 - pow(1.0 - _glide_k, 3.0)  # sale rápido y frena al llegar
		var p := _glide_from.lerp(target, e)
		_trail(p)
		_root.position = p.round()
		if _glide_k >= 1.0:
			_land()
	else:
		_root.position = target.round()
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
	_hand.position = Vector2(shake_x, bob) * _size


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
	s.scale = Vector2(_size, _size)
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


## El mando salta a otro elemento: la mano se desliza hasta allí dejando una
## estela de manos que se desvanecen, y se asienta con un pequeño rebote.
func glide(from: Vector2, to: Vector2) -> void:
	if not _enabled or from.distance_to(to) < 2.0:
		return
	_glide_from = _root.position if _glide_k < 1.0 else from
	_glide_k = 0.0
	_trail_last = _glide_from
	var d := (to - _glide_from).normalized()
	# se estira un poco en la dirección del salto
	_root.scale = Vector2(1.0 + absf(d.x) * 0.18, 1.0 + absf(d.y) * 0.18)


## Copias de la mano cada pocos píxeles del recorrido, que se apagan solas.
func _trail(p: Vector2) -> void:
	var dist := _trail_last.distance_to(p)
	var n := mini(int(dist / 13.0), 5)
	for i in n:
		var at := _trail_last.lerp(p, float(i + 1) / n)
		var g := Sprite2D.new()
		g.texture = _hand.texture
		g.centered = false
		g.offset = -HOTSPOT
		g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		g.position = at.round()
		g.scale = _hand.scale
		g.modulate = Color(1.0, 0.92, 0.7, 0.5)
		add_child(g)
		move_child(g, 0)
		var tw := g.create_tween().set_parallel()
		tw.tween_property(g, "modulate:a", 0.0, 0.18).set_ease(Tween.EASE_IN)
		tw.tween_property(g, "scale", _hand.scale * 0.6, 0.18)
		tw.chain().tween_callback(g.queue_free)
	if n > 0:
		_trail_last = p


func _land() -> void:
	var tw := create_tween()
	_root.scale = Vector2(1.18, 0.86)
	tw.tween_property(_root, "scale", Vector2(0.94, 1.06), 0.06)
	tw.tween_property(_root, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
