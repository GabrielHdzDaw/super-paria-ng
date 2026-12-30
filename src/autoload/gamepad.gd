extends Node
## Mando (y Steam Deck). La cruceta o el stick izquierdo hacen saltar el
## puntero al elemento seleccionable más cercano en esa dirección (botones,
## cartas, comodines, destinos del mapa...). A pulsa, B es clic derecho.
## El stick derecho mueve el puntero libre, para arrastrar o apuntar a mano.
## Todo el juego, pensado para ratón, funciona así sin tocar cada pantalla.

const SPEED := 240.0        # puntero libre: píxeles de la resolución base por segundo
const FAST := 2.2           # con el gatillo derecho
const DEADZONE := 0.18
const FLICK := 0.55         # cuánto hay que inclinar el stick para saltar
const REPEAT_FIRST := 0.32  # al mantener una dirección
const REPEAT_NEXT := 0.11

var _pos := Vector2(320, 180)
var _free := false
var _held := Vector2.ZERO
var _repeat := 0.0
# con el mando en uso, el puntero se coloca solo en la primera opción de cada
# pantalla o ventana nueva
var _pad_mode := false
var _active_pad := -1
var _ctx := ""
var _check := 0.0
var _warped_at := -10.0
var _top_veil := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pad_mode = Session.handheld  # solo hay mando: el puntero se coloca desde el principio
	# el mando lo maneja solo este nodo: fuera de las acciones ui_* de Godot,
	# para que la cruceta no mueva también el foco ni B haga de "Escape"
	for action in InputMap.get_actions():
		if not String(action).begins_with("ui_"):
			continue
		for e in InputMap.action_get_events(action):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				InputMap.action_erase_event(action, e)


func _process(delta: float) -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	if _pad_mode:
		_check -= delta
		if _check <= 0.0:
			_check = 0.15
			_auto_place()
	var dir := Vector2.ZERO
	var free := Vector2.ZERO
	for d in pads:
		dir += Vector2(
			float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT)),
			float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP)))
		var l := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if l.length() > FLICK:
			dir += _snap8(l)
		var r := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		if r.length() > DEADZONE:
			free += r.normalized() * pow((r.length() - DEADZONE) / (1.0 - DEADZONE), 2.0)
		if Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > 0.5:
			free *= FAST
	_directional(dir.sign(), delta)
	if free != Vector2.ZERO:
		var vp := get_viewport()
		_pad_mode = true
		if not _free:
			_pos = pointer()
			_free = true
		_pos = (_pos + free.limit_length(FAST) * SPEED * delta).clamp(Vector2.ZERO, vp.get_visible_rect().size - Vector2.ONE)
		_warp()


## Dónde está el puntero. En consola portátil no hay ratón que mover (el
## escritorio de muOS ignora los saltos), así que lo lleva este nodo.
func pointer() -> Vector2:
	return _pos if Session.handheld else get_viewport().get_mouse_position()


func _warp() -> void:
	var vp := get_viewport()
	if not Session.handheld:
		vp.warp_mouse(_pos)
		return
	var m := InputEventMouseMotion.new()
	m.position = vp.get_final_transform() * _pos
	m.global_position = m.position
	m.relative = m.position - _seen
	_seen = m.position
	Input.parse_input_event(m)


var _seen := Vector2.ZERO


func _snap8(v: Vector2) -> Vector2:
	var a := snappedf(v.angle(), PI / 4.0)
	return Vector2(round(cos(a)), round(sin(a)))


## Salto con repetición al mantener la dirección.
func _directional(dir: Vector2, delta: float) -> void:
	if dir == Vector2.ZERO:
		_held = Vector2.ZERO
		return
	_pad_mode = true
	if dir != _held:
		_held = dir
		_repeat = REPEAT_FIRST
		jump(dir)
		return
	_repeat -= delta
	if _repeat <= 0.0:
		_repeat = REPEAT_NEXT
		jump(dir)


## Lleva el puntero al elemento más cercano en esa dirección. Si el puntero no
## está sobre ninguno, al más cercano sin más.
func jump(dir: Vector2) -> void:
	var vp := get_viewport()
	var here := pointer()
	var view := vp.get_visible_rect()
	var targets := targets_in(get_tree().root, view)
	if targets.is_empty():
		return
	# encima de un deslizador, izquierda y derecha cambian su valor
	var slider := _range_at(targets, here)
	if slider and dir.y == 0.0 and dir.x != 0.0:
		var amount := maxf(slider.step, (slider.max_value - slider.min_value) / 20.0)
		slider.value = clampf(slider.value + amount * dir.x, slider.min_value, slider.max_value)
		_go(slider)
		if not Session.mobile:
			Audio.ui("hover")
		return
	var on_target := false
	for t in targets:
		if _rect(t).has_point(here):
			on_target = true
			break
	var best: Control = null
	var best_score := INF
	for t in targets:
		var d: Vector2 = _rect(t).get_center() - here
		var score: float
		if on_target:
			var along := d.dot(dir.normalized())
			if along < 6.0 or _rect(t).has_point(here):
				continue
			score = along + absf(d.cross(dir.normalized())) * 2.5
		else:
			score = d.length()
		if score < best_score:
			best_score = score
			best = t
	if best == null:
		return
	_go(best)
	if not Session.mobile:
		Audio.ui("hover")


func _range_at(targets: Array[Control], at: Vector2) -> Range:
	for t in targets:
		if t is Slider and _rect(t).has_point(at):
			return t
	return null


## Dónde se señala un elemento: su centro o, en un deslizador, su tirador.
func _point_of(c: Control) -> Vector2:
	var r := _rect(c)
	if c is HSlider:
		var s := c as HSlider
		var k := 0.5 if s.max_value == s.min_value else (s.value - s.min_value) / (s.max_value - s.min_value)
		return Vector2(r.position.x + 4.0 + (r.size.x - 8.0) * k, r.get_center().y).round()
	return r.get_center().round()


## Lleva el puntero (deslizándose) a un elemento.
func _go(c: Control) -> void:
	_reveal(c)
	_free = false
	var vp := get_viewport()
	var from := pointer()
	_pos = _point_of(c)
	Cursor.glide(from, _pos)
	_warped_at = Time.get_ticks_msec() / 1000.0
	_warp()


## Pantalla o ventana nueva (otro velo encima): a la primera opción. Si lo que
## había bajo el puntero desaparece, al elemento más cercano.
func _auto_place() -> void:
	var vp := get_viewport()
	var targets := targets_in(get_tree().root, vp.get_visible_rect())
	if targets.is_empty():
		return
	var scene := get_tree().current_scene
	var ctx := "%d:%d" % [scene.get_instance_id() if scene else 0, _top_veil]
	if ctx != _ctx:
		_ctx = ctx
		_go(first_of(targets))
		return
	var here := pointer()
	for t in targets:
		if _rect(t).has_point(here):
			return
	var best: Control = null
	var bd := INF
	for t in targets:
		var d := _rect(t).get_center().distance_to(here)
		if d < bd:
			bd = d
			best = t
	_go(best)


## La primera opción: la que la pantalla marque (grupo "gamepad_first") o, si
## no, la de más arriba a la izquierda, como se lee.
func first_of(targets: Array[Control]) -> Control:
	var pool: Array[Control] = targets.filter(func(t): return t.is_in_group("gamepad_first"))
	if pool.is_empty():
		pool = targets
	var best: Control = pool[0]
	for t in pool:
		var a := _rect(t).position
		var b := _rect(best).position
		if roundi(a.y / 10.0) < roundi(b.y / 10.0) or (roundi(a.y / 10.0) == roundi(b.y / 10.0) and a.x < b.x):
			best = t
	return best


## Si el elemento está dentro de algo que se desplaza (la torre del mapa),
## se le pide que lo enseñe antes de saltar.
func _reveal(c: Control) -> void:
	var n: Node = c.get_parent()
	while n:
		if n.has_method("gamepad_reveal"):
			n.gamepad_reveal(c)
			return
		n = n.get_parent()


static func _scrollable(c: Node) -> bool:
	var n := c.get_parent()
	while n:
		if n.has_method("gamepad_reveal"):
			return true
		n = n.get_parent()
	return false


## Elementos que se pueden señalar: botones, campos, deslizadores y cualquier
## control que reaccione al ratón (cartas, comodines, destinos...). Si hay un
## velo oscuro por encima (pausa, ventanas emergentes), solo cuenta lo que está
## encima del velo.
func targets_in(root: Node, view: Rect2) -> Array[Control]:
	var found: Array = []
	var veils: Array = []
	_collect(root, view, 0, found, veils, [0])
	var top_layer := -1000000
	var top_idx := -1
	_top_veil = 0
	for v in veils:
		if v[0] > top_layer or (v[0] == top_layer and v[1] > top_idx):
			top_layer = v[0]
			top_idx = v[1]
			_top_veil = v[2]
	var out: Array[Control] = []
	for f in found:
		if f[1] > top_layer or (f[1] == top_layer and f[2] > top_idx):
			out.append(f[0])
	return out


func _collect(n: Node, view: Rect2, layer: int, found: Array, veils: Array, counter: Array) -> void:
	if n is CanvasLayer:
		if not (n as CanvasLayer).visible:
			return
		layer = (n as CanvasLayer).layer
	elif n is CanvasItem and not (n as CanvasItem).visible:
		return
	counter[0] += 1
	if n is Control:
		var c := n as Control
		if _is_target(c, view):
			found.append([c, layer, counter[0]])
		elif _is_veil(c, view):
			veils.append([layer, counter[0], c.get_instance_id()])
	for ch in n.get_children():
		_collect(ch, view, layer, found, veils, counter)


## Un velo: rectángulo de color que tapa casi toda la pantalla y para el ratón.
func _is_veil(c: Control, view: Rect2) -> bool:
	if not c is ColorRect or c.mouse_filter != Control.MOUSE_FILTER_STOP:
		return false
	if (c as ColorRect).color.a < 0.2 or c.modulate.a < 0.2:
		return false
	return c.get_global_rect().intersection(view).get_area() >= view.get_area() * 0.8


## Sitio de un elemento. Una carta que está girando se ve de canto un instante,
## pero sigue ocupando su casilla: sin esto, el puntero saltaba a la de al lado.
static func _rect(c: Control) -> Rect2:
	if c is CardView and c.get_parent() is CanvasItem:
		return (c.get_parent() as CanvasItem).get_global_transform() * Rect2(c.position, c.size)
	return c.get_global_rect()


func _is_target(c: Control, view: Rect2) -> bool:
	if c.mouse_filter != Control.MOUSE_FILTER_STOP or not c.is_visible_in_tree():
		return false
	var r := _rect(c)
	if r.size.x < 6 or r.size.y < 6 or r.get_area() > view.get_area() * 0.5:
		return false
	if not view.has_point(r.get_center()) and not _scrollable(c):
		return false
	if c.modulate.a < 0.05 or (not c is CardView and c.get_global_transform().get_scale().x < 0.05):
		return false
	# en pausa solo cuenta lo que sigue vivo (la ventana de pausa, no la mesa)
	if get_tree().paused and not c.can_process():
		return false
	if c is BaseButton:
		return not (c as BaseButton).disabled
	if c is Range or c is LineEdit or c is TextEdit:
		return true
	if c.get_signal_connection_list("gui_input").size() > 0 or c.get_signal_connection_list("mouse_entered").size() > 0:
		return true
	var s: Script = c.get_script()
	while s:
		for m in s.get_script_method_list():
			if m["name"] == "_gui_input":
				return true
		s = s.get_base_script()
	return false


func rumble(strength: float, seconds: float) -> void:
	if not _pad_mode or _active_pad not in Input.get_connected_joypads():
		return
	var gain := Session.fx("shake") * strength
	if gain > 0.0 and Session.settings.get("vibration", true):
		Input.start_joy_vibration(_active_pad, gain, gain * strength, seconds)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not event.is_echo():
		_free = false
		# un ratón de verdad (no el salto del puntero) devuelve el control al ratón
		if not Session.handheld and Time.get_ticks_msec() / 1000.0 - _warped_at > 0.15 and (event as InputEventMouseMotion).relative.length() > 2.0:
			_pad_mode = false
			_ctx = ""
		return
	if event is InputEventJoypadMotion:
		if absf(event.axis_value) > DEADZONE:
			_active_pad = event.device
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventJoypadButton:
		return
	_active_pad = event.device
	_pad_mode = true
	# la navegación propia de Godot (foco con la cruceta) chocaba con la nuestra
	get_viewport().set_input_as_handled()
	var b: int = event.button_index
	var mouse_button := MOUSE_BUTTON_NONE
	if b == JOY_BUTTON_A:
		mouse_button = MOUSE_BUTTON_LEFT
	elif b == JOY_BUTTON_B or b == JOY_BUTTON_START:
		mouse_button = MOUSE_BUTTON_RIGHT
	if mouse_button == MOUSE_BUTTON_NONE:
		return
	if mouse_button == MOUSE_BUTTON_LEFT and _range_at(targets_in(get_tree().root, get_viewport().get_visible_rect()), pointer()):
		return  # en un deslizador, A no lo lleva a donde está el puntero
	# el clic se inyecta en coordenadas de ventana: con la pantalla escalada,
	# las del viewport caían en otro sitio y los botones no se pulsaban
	var vp := get_viewport()
	var at := vp.get_final_transform() * pointer()
	var m := InputEventMouseButton.new()
	m.button_index = mouse_button
	m.pressed = event.pressed
	m.position = at
	m.global_position = at
	m.button_mask = (MOUSE_BUTTON_MASK_LEFT if mouse_button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if event.pressed else 0
	Input.parse_input_event(m)
