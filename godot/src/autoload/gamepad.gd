extends Node
## Mando (y Steam Deck): el stick izquierdo o la cruceta mueven el puntero, A es
## clic izquierdo y B (o Start) clic derecho. Así todo el juego, pensado para
## ratón, se maneja igual con mando sin tocar ninguna pantalla.

const SPEED := 240.0        # píxeles de la resolución base por segundo
const FAST := 2.2           # con el gatillo derecho
const DEADZONE := 0.18

var _pos := Vector2(320, 180)
var _active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var v := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var s := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if s.length() > DEADZONE:
			# respuesta cuadrática: precisión con poco recorrido, velocidad a fondo
			v += s.normalized() * pow((s.length() - DEADZONE) / (1.0 - DEADZONE), 2.0)
		v += Vector2(
			float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT)),
			float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP))) * 0.6
		if Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > 0.5:
			v *= FAST
	if v == Vector2.ZERO:
		return
	var vp := get_viewport()
	if not _active:
		_pos = vp.get_mouse_position()
		_active = true
	var size := vp.get_visible_rect().size
	_pos = (_pos + v.limit_length(FAST) * SPEED * delta).clamp(Vector2.ZERO, size - Vector2.ONE)
	vp.warp_mouse(_pos)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not event.is_echo():
		_active = false
		return
	if not event is InputEventJoypadButton:
		return
	var b: int = event.button_index
	var mouse_button := MOUSE_BUTTON_NONE
	if b == JOY_BUTTON_A:
		mouse_button = MOUSE_BUTTON_LEFT
	elif b == JOY_BUTTON_B or b == JOY_BUTTON_START:
		mouse_button = MOUSE_BUTTON_RIGHT
	if mouse_button == MOUSE_BUTTON_NONE:
		return
	get_viewport().set_input_as_handled()
	var m := InputEventMouseButton.new()
	m.button_index = mouse_button
	m.pressed = event.pressed
	m.position = get_viewport().get_mouse_position()
	m.global_position = m.position
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if mouse_button == MOUSE_BUTTON_LEFT and event.pressed else 0
	Input.parse_input_event(m)
