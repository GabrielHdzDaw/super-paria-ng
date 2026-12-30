extends Control
## La esfera del jefe final: varias mesitas que rodean al jugador. La cámara
## está dentro. Arrastrar (ratón o dedo) gira la esfera; tocar una mesita la
## acerca y entonces se pueden tocar sus cartas; tocar fuera de ella vuelve a la
## esfera. Con mando, los puntos de
## selección son controles invisibles que siguen a las mesitas y a las cartas.
##
## Como Table3D, solo dibuja: el estado de cada carta (cara, borde, emparejada)
## está en su CardView, que game_screen maneja igual que en una mesa plana.

signal card_pressed(index: int)

const PAPER := preload("res://src/cards/paper.gdshader")
const CONTACT := preload("res://src/cards/contact.gdshader")
const RAIL := preload("res://src/cards/table_rail.gdshader")

const RADIUS := 240.0
## Cuánto se aparta la cámara del centro para ver varias mesitas a la vez.
const BACK := 200.0
const FOV := 62.0
## Sitio que ocupa en pantalla la mesita elegida, entre los dos personajes.
const NEAR_ROOM := Vector2(232, 278)
## Las mesitas van en zigzag, una arriba y otra abajo: así ninguna queda en un
## polo y todas se ven derechas.
const TILT := 0.6155
const MAX_PITCH := 0.95
const DRAG_START := 7.0
const GAP := Vector2(6, 5)
const ENAMEL := ["CYAN", "PINK", "GOLD", "MINT", "ORANGE", "ORCHID"]
const DONE := Color(0.34, 0.3, 0.46)

var side := 3
var tables := 6
## Mesita elegida, o -1 si se ve la esfera entera.
var focused := -1
## Durante la presentación no se puede tocar nada.
var enabled := false

var _views: Array[CardView] = []
var _pieces: Array[Piece] = []
var _stands: Array[Node3D] = []
var _world := SubViewport.new()
var _atlas := SubViewport.new()
var _screen := TextureRect.new()
var _dim := ColorRect.new()
var _camera := Camera3D.new()
var _yaw := 0.0
var _pitch := 0.0
var _goal := Vector2.ZERO   # giro y cabeceo a los que va la cámara
var _zoom := 0.0            # 0 = esfera entera, 1 = mesita elegida
var _zoom_goal := 0.0
var _spin := Vector2.ZERO   # inercia al soltar
var _free := true           # la mueve la inercia (true) o va hacia _goal
var _press := Vector2.INF
var _dragging := false
var _last := Vector2.ZERO
var _hover := -1
var _card := Vector2(48, 64)
var _near := RADIUS
var _dirty := true
var _touring := false
var _table_spots: Array[Control] = []
var _card_spots: Array[Control] = []
var _bar := HBoxContainer.new()
var _held: CardView


class Piece:
	var view: CardView
	var art := CardView.new()
	var body := MeshInstance3D.new()
	var shade := MeshInstance3D.new()
	var paper := ShaderMaterial.new()
	var contact := ShaderMaterial.new()
	var home := Vector3.ZERO
	var tint := Color.WHITE
	var lift := 0.0
	var flip := INF

	## Copia lo que ha cambiado en la carta. True si hay que repintar el atlas.
	func sync() -> bool:
		if art.suit == view.suit and art.value == view.value and art.special == view.special and art.edition == view.edition \
				and art.face_up == view.face_up and art.seen_mark == view.seen_mark and art.highlight == view.highlight:
			return false
		art.suit = view.suit
		art.value = view.value
		art.special = view.special
		art.edition = view.edition
		art.face_up = view.face_up
		art.seen_mark = view.seen_mark
		art.highlight = view.highlight
		return true


func setup(cards: Array[CardView], p_side: int) -> void:
	_views = cards
	side = p_side
	tables = cards.size() / (side * side)
	_card = cards[0].card_size()
	var full := _card * side + GAP * (side - 1) + Vector2(20, 20)
	_near = 180.0 / tan(deg_to_rad(FOV / 2.0)) / minf(NEAR_ROOM.x / full.x, NEAR_ROOM.y / full.y)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# el fondo de la pelea se apaga para que destaque la esfera
	_dim.color = Color(Palette.INK, 0.8)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen)
	_world.own_world_3d = true
	_world.gui_disable_input = true
	_world.transparent_bg = true
	_world.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_world)
	_screen.texture = _world.get_texture()
	_camera.fov = FOV
	_camera.near = 10.0
	_camera.far = 1500.0
	_world.add_child(_camera)
	# la luz va con la cámara: todas las mesitas se ven igual de iluminadas
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, -32, 0)
	sun.light_color = Color("fff1da")
	sun.light_energy = 0.76
	_camera.add_child(sun)
	_build_lattice()
	_build_cards()
	for t in tables:
		_table_spots.append(_spot())
	for i in side * side:
		_card_spots.append(_spot())
	_build_bar()
	_cover()
	get_viewport().size_changed.connect(_cover)
	_goal = _angles(0)
	_goal.y = 0.0
	_yaw = _goal.x
	_place_camera()


## Ocupa todo lo visible (en móviles 20:9 hay más mundo a los lados).
func _cover() -> void:
	var vis := get_viewport_rect().size
	var off := ((vis - Vector2(640, 360)) / 2).round()
	position = -off
	size = vis
	_screen.size = vis
	# de sobra, para que el temblor no enseñe el borde
	_dim.position = -Vector2(20, 20)
	_dim.size = vis + Vector2(40, 40)
	_world.size = Vector2i(vis)
	_bar.position = off + Vector2(320 - 110, 322 + TableFit.rise(self))
	_bar.size = Vector2(220, 32)
	_dirty = true


# --- Construcción ----------------------------------------------------------------

## Giro y cabeceo con los que la cámara mira de frente a la mesita t.
func _angles(t: int) -> Vector2:
	return Vector2(TAU * t / tables, TILT if t % 2 == 0 else -TILT)


static func _look(a: Vector2) -> Basis:
	return Basis.from_euler(Vector3(a.y, a.x, 0))


func _build_cards() -> void:
	var columns := ceili(sqrt(_views.size()))
	var grid := Vector2(columns, ceili(float(_views.size()) / columns))
	_atlas.size = Vector2i(_card * grid)
	_atlas.disable_3d = true
	_atlas.gui_disable_input = true
	_atlas.transparent_bg = true
	_atlas.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	_world.add_child(_atlas)
	var box := BoxMesh.new()
	box.size = Vector3(_card.x, _card.y, 3.0)
	var shadow := QuadMesh.new()
	shadow.size = _card + Vector2(20, 20)
	var extent := (_card * side + GAP * (side - 1)) / 2.0 + Vector2(10, 10)
	var slab := BoxMesh.new()
	slab.size = Vector3(extent.x * 2.0, extent.y * 2.0, 6)
	for t in tables:
		var stand := Node3D.new()
		var look := _look(_angles(t))
		stand.transform = Transform3D(look, look * Vector3(0, 0, -RADIUS))
		_world.add_child(stand)
		_stands.append(stand)
		var rail := MeshInstance3D.new()
		var finish := ShaderMaterial.new()
		finish.shader = RAIL
		finish.set_shader_parameter("extent", extent)
		finish.set_shader_parameter("enamel", Palette.named(ENAMEL[t % ENAMEL.size()]))
		rail.mesh = slab
		rail.material_override = finish
		rail.position.z = -3.2
		stand.add_child(rail)
	for i in _views.size():
		var p := Piece.new()
		_pieces.append(p)
		p.view = _views[i]
		var cell := Vector2(i % columns, i / columns)
		p.art.square = p.view.square
		p.art.suit = p.view.suit
		p.art.value = p.view.value
		p.art.face_up = p.view.face_up
		p.art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.art.position = cell * _card
		_atlas.add_child(p.art)
		p.paper.shader = PAPER
		p.paper.set_shader_parameter("faces", _atlas.get_texture())
		p.paper.set_shader_parameter("card_size", _card)
		p.paper.set_shader_parameter("cell", Vector4(cell.x / grid.x, cell.y / grid.y, 1.0 / grid.x, 1.0 / grid.y))
		p.body.mesh = box
		p.body.material_override = p.paper
		var k := i % (side * side)
		var at := (Vector2(k % side, k / side) - Vector2.ONE * (side - 1) / 2.0) * (_card + GAP)
		p.home = Vector3(at.x, -at.y, 0)
		p.contact.shader = CONTACT
		p.contact.set_shader_parameter("card_size", _card)
		p.shade.mesh = shadow
		p.shade.material_override = p.contact
		p.shade.position = p.home + Vector3(1, -3, 0)
		var stand := _stands[i / (side * side)]
		stand.add_child(p.shade)
		stand.add_child(p.body)


## Armazón de meridianos y paralelos, para que se lea como una esfera.
func _build_lattice() -> void:
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var r := RADIUS + 50.0
	var at := func(yaw: float, pitch: float) -> Vector3:
		return _look(Vector2(yaw, pitch)) * Vector3(0, 0, -r)
	for m in 12:
		for k in 24:
			mesh.surface_set_color(Color(Palette.CYAN, 0.75 if m % 2 == 0 else 0.4))
			mesh.surface_add_vertex(at.call(TAU * m / 12, PI * (k / 24.0 - 0.5)))
			mesh.surface_add_vertex(at.call(TAU * m / 12, PI * ((k + 1) / 24.0 - 0.5)))
	for p in range(-2, 3):
		for k in 48:
			mesh.surface_set_color(Color(Palette.PINK, 0.85 if p == 0 else 0.45))
			mesh.surface_add_vertex(at.call(TAU * k / 48, PI * p / 6.0))
			mesh.surface_add_vertex(at.call(TAU * (k + 1) / 48, PI * p / 6.0))
	mesh.surface_end()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	_world.add_child(node)


## Control invisible para el mando; el ratón y el dedo pasan por el mismo sitio.
func _spot() -> Control:
	var c := Control.new()
	c.visible = false
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouse:
			_pointer(e, c.position + e.position)
			c.accept_event())
	add_child(c)
	return c


func _build_bar() -> void:
	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.add_theme_constant_override("separation", 4)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	var prev := UI.button("<", step.bind(-1))
	var next := UI.button(">", step.bind(1))
	for b: Button in [prev, next]:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(28, 0)
		_bar.add_child(b)
	# la carta levantada, por si está en otra mesita
	_held = CardView.new()
	_held.mini = true
	_held.interactive = false
	_held.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held.modulate.a = 0.0
	_bar.add_child(_held)
	# el mismo hueco al otro lado, para que las flechas queden centradas
	var gap := Control.new()
	gap.custom_minimum_size = _held.get_combined_minimum_size()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(gap)
	_bar.move_child(gap, 0)
	_bar.visible = false


# --- Cámara ------------------------------------------------------------------------

func focus(t: int) -> void:
	focused = t
	_zoom_goal = 1.0
	_aim(_angles(t))
	Audio.play_sfx("woosh", -10.0, 1.4)


func unfocus() -> void:
	if focused < 0:
		return
	focused = -1
	_zoom_goal = 0.0
	Audio.play_sfx("woosh", -12.0, 1.1)


## Pasa a la mesita de al lado.
func step(dir: int) -> void:
	if not enabled:
		return
	focus(posmod((focused if focused >= 0 else nearest()) + dir, tables))


## Mesita a la que más de frente mira la cámara.
func nearest() -> int:
	var ahead := _look(Vector2(_yaw, _pitch)) * Vector3.FORWARD
	var best := 0
	var most := -2.0
	for t in tables:
		var k := ahead.dot(_look(_angles(t)) * Vector3.FORWARD)
		if k > most:
			most = k
			best = t
	return best


func _aim(a: Vector2) -> void:
	_free = false
	_spin = Vector2.ZERO
	_goal = Vector2(_yaw + wrapf(a.x - _yaw, -PI, PI), a.y)


func _place_camera() -> void:
	var look := _look(Vector2(_yaw, _pitch))
	var k := _zoom * _zoom * (3.0 - 2.0 * _zoom)
	_camera.transform = Transform3D(look, look * Vector3(0, 0, lerpf(BACK, _near - RADIUS, k)))
	_dirty = true


## Vuelta de reconocimiento: pasa por delante de todas las mesitas.
func tour(seconds: float) -> void:
	_touring = true
	enabled = false
	_free = false
	var start := _yaw
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(k: float):
		_yaw = start + TAU * k
		_pitch = TILT * cos(_yaw * tables / 2.0)
		_zoom = 0.34
		_place_camera(), 0.0, 1.0, seconds)
	await tw.finished
	_zoom_goal = 0.0
	_aim(Vector2(_yaw, 0.0))
	_touring = false


## Entrada: las mesitas llegan de una en una.
func arrive() -> void:
	for t in tables:
		var stand := _stands[t]
		var home := stand.transform
		stand.scale = Vector3.ONE * 0.01
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(t * 0.12)
		tw.tween_callback(Audio.play_sfx.bind("woosh", -12.0, 0.9 + t * 0.08))
		tw.tween_method(func(k: float):
			stand.transform = home.scaled_local(Vector3.ONE * maxf(k, 0.01)).translated(home.origin * (1.0 - k))
			_dirty = true, 0.0, 1.0, 0.45)
	await get_tree().create_timer(tables * 0.12 + 0.45, false).timeout


## Final: se suelta la mesita y la esfera gira sola.
func finish() -> void:
	enabled = false
	_bar.visible = false
	unfocus()
	_free = true
	_spin = Vector2(1.6, 0)


func start() -> void:
	enabled = true
	_bar.visible = true


## Carta levantada que espera pareja (null si no hay).
func show_held(card: CardData) -> void:
	_held.modulate.a = 1.0 if card else 0.0
	if card:
		_held.set_card(card)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if not _touring:
		_move(delta)
	_update_cards(delta)
	if _dirty:
		_dirty = false
		_world.render_target_update_mode = SubViewport.UPDATE_ONCE
		_place_spots()


func _move(delta: float) -> void:
	var before := Vector3(_yaw, _pitch, _zoom)
	if not _dragging:
		if _free:
			_yaw += _spin.x * delta
			_pitch = clampf(_pitch + _spin.y * delta, -MAX_PITCH, MAX_PITCH)
			if enabled:
				_spin *= exp(-delta * 5.0)
		else:
			var k := 1.0 - exp(-delta * 9.0)
			_yaw = lerpf(_yaw, _goal.x, k)
			_pitch = lerpf(_pitch, _goal.y, k)
	_zoom = lerpf(_zoom, _zoom_goal, 1.0 - exp(-delta * 9.0))
	if absf(_zoom - _zoom_goal) < 0.002:
		_zoom = _zoom_goal
	if not before.is_equal_approx(Vector3(_yaw, _pitch, _zoom)) or _dragging:
		_place_camera()


func _update_cards(delta: float) -> void:
	var paint := false
	for i in _pieces.size():
		var p := _pieces[i]
		if not is_instance_valid(p.view):
			continue
		paint = p.sync() or paint
		var tint := DONE if p.view.matched else Color.WHITE
		if tint != p.tint:
			p.tint = tint
			p.paper.set_shader_parameter("tint", tint)
			_dirty = true
		var want := 1.0 if i == _hover and enabled and not p.view.matched else 0.0
		var flip := acos(clampf(p.view.scale.x, 0.0, 1.0)) * (-1.0 if p.view.face_up else 1.0)
		if is_equal_approx(p.lift, want) and p.flip == flip:
			continue
		p.lift = move_toward(p.lift, want, delta * 8.0)
		p.flip = flip
		_dirty = true
		var rise := absf(sin(flip))
		p.body.position = p.home + Vector3(0, 0, 2.0 + rise * 26.0 + p.lift * 10.0)
		p.body.rotation.y = flip
		p.body.rotation.z = -p.view.rotation
		p.shade.scale.x = 1.0 - rise * 0.65
		p.paper.set_shader_parameter("lift", maxf(rise, p.lift))
		p.contact.set_shader_parameter("lift", maxf(rise, p.lift))
	if paint:
		_atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
		_dirty = true


# --- Dónde está cada cosa ------------------------------------------------------------

## Punto de la esfera en coordenadas de este control, o INF si no se ve.
func _project(p: Vector3) -> Vector2:
	if _camera.is_position_behind(p):
		return Vector2.INF
	var at := _camera.unproject_position(p)
	return at if Rect2(Vector2.ZERO, size).has_point(at) else Vector2.INF


func card_center(i: int) -> Vector2:
	return _project(_stands[i / (side * side)].transform * _pieces[i].home)


func _place_spots() -> void:
	for t in tables:
		var at := _project(_stands[t].position) if enabled and t != focused else Vector2.INF
		_put_spot(_table_spots[t], at, Vector2(56, 56))
	for k in _card_spots.size():
		var at := Vector2.INF
		if enabled and focused >= 0 and _zoom > 0.9:
			at = card_center(focused * side * side + k)
		_put_spot(_card_spots[k], at, _card)


static func _put_spot(c: Control, at: Vector2, extent: Vector2) -> void:
	c.visible = at != Vector2.INF
	if c.visible:
		c.size = extent
		c.position = (at - extent / 2.0).round()


## Qué hay bajo un punto: [mesita, carta]; -1 donde no haya nada.
func pick(at: Vector2) -> Array:
	var from := _camera.project_ray_origin(at)
	var dir := _camera.project_ray_normal(at)
	var half := (_card * side + GAP * (side - 1)) / 2.0
	var best := INF
	var out := [-1, -1]
	for t in tables:
		var inv := _stands[t].transform.affine_inverse()
		var o := inv * from
		var d := inv.basis * dir
		if d.z >= -0.0001:  # se mira por detrás
			continue
		var k := (2.0 - o.z) / d.z
		if k <= 0.0 or k >= best:
			continue
		var hit := o + d * k
		if absf(hit.x) > half.x + 10.0 or absf(hit.y) > half.y + 10.0:
			continue
		best = k
		var local := Vector2(hit.x, -hit.y) + half
		var cell := (local / (_card + GAP)).floor()
		var inside := local - cell * (_card + GAP)
		var ok := cell.x >= 0 and cell.y >= 0 and cell.x < side and cell.y < side and inside.x <= _card.x and inside.y <= _card.y
		out = [t, t * side * side + int(cell.y) * side + int(cell.x) if ok else -1]
	return out


# --- Ratón, dedo y teclado -------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer(event, event.position)
		accept_event()


func _pointer(event: InputEventMouse, at: Vector2) -> void:
	if not enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press = at
			_last = at
			_spin = Vector2.ZERO
			_free = _free or focused < 0
		else:
			var tapped := _press != Vector2.INF and not _dragging
			_press = Vector2.INF
			_dragging = false
			if tapped:
				_tap(at)
			if Session.mobile:
				_hover = -1
	elif event is InputEventMouseMotion:
		if _press != Vector2.INF and not _dragging and at.distance_to(_press) > DRAG_START:
			_dragging = true
			_hover = -1
			unfocus()
			_free = true
		if _dragging:
			# lo que hay bajo el puntero va con él
			var turn := (at - _last) * deg_to_rad(FOV) / size.y * 1.25
			_yaw += turn.x
			_pitch = clampf(_pitch + turn.y, -MAX_PITCH, MAX_PITCH)
			var dt := maxf(get_process_delta_time(), 0.008)
			_spin = _spin.lerp((turn / dt).limit_length(6.0), 0.35)
		elif _press == Vector2.INF and not Session.mobile:
			_hover_at(at)
		_last = at


func _hover_at(at: Vector2) -> void:
	var hit := pick(at)
	var to: int = hit[1] if focused >= 0 and hit[0] == focused else -1
	if to != _hover:
		_hover = to
		if to >= 0 and not _views[to].matched:
			Audio.play_sfx("ui_hover", -16.0, randf_range(0.9, 1.1))


func _tap(at: Vector2) -> void:
	var hit := pick(at)
	if focused >= 0 and hit[0] != focused:
		# mientras la mesita aún se acerca, un doble toque no la suelta
		if _zoom > 0.9:
			unfocus()
	elif hit[0] < 0:
		return
	elif focused < 0:
		focus(hit[0])
	elif hit[1] >= 0:
		card_pressed.emit(hit[1])


func _unhandled_key_input(event: InputEvent) -> void:
	if not enabled:
		return
	for pair in [["ui_left", -1], ["ui_right", 1]]:
		if event.is_action_pressed(pair[0]):
			step(pair[1])
			get_viewport().set_input_as_handled()
