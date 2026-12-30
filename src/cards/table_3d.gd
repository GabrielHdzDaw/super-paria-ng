extends TextureRect
## Cámara de perspectiva que mantiene la escala en el centro del tablero. Un píxel lógico equivale a una
## unidad del mundo. CardView sigue recibiendo el ratón, mando y toque.

const PAPER := preload("res://src/cards/paper.gdshader")
const CONTACT := preload("res://src/cards/contact.gdshader")
const RAIL := preload("res://src/cards/table_rail.gdshader")
const PAD := Vector2(26, 92)

const DISTANCE := 760.0
## Inclinación de la mesa ya posada: se ve como sentado delante, desde arriba.
const SEAT := 21.0
## Altura de la cara de las cartas, sobre la que se calcula el ratón.
const FACE := 3.5
const THICK := 10.0
const ANGLE := Vector2(2.0, 2.5)
var camera := Camera3D.new()
var _look := Vector2.INF
## 0 = de frente, 1 = sentado delante.
var tilt := 0.0:
	set(v):
		tilt = v
		_look = Vector2.INF
var world := SubViewport.new()
var atlas := SubViewport.new()
var lamp := OmniLight3D.new()
var pieces: Array[Piece] = []
var center: Vector2
var _pulse := 0.0
var _focus := Vector2.ZERO


class Piece:
	var view: CardView
	var art := CardView.new()
	var body := MeshInstance3D.new()
	var shade := MeshInstance3D.new()
	var paper := ShaderMaterial.new()
	var contact := ShaderMaterial.new()
	var last_tint := Color.WHITE

	var last_position := Vector2.INF
	var last_pose := Vector3.ZERO
	var last_flip := 0.0
	var last_rotation := 0.0

	func sync() -> bool:
		var dirty := art.suit != view.suit or art.value != view.value or art.special != view.special or art.edition != view.edition
		dirty = dirty or art.hide_suit != view.hide_suit or art.face_up != view.face_up
		dirty = dirty or art.seen_mark != view.seen_mark or art.matched != view.matched or art.highlight != view.highlight or art.strength != view.strength
		if dirty:
			art.suit = view.suit
			art.value = view.value
			art.special = view.special
			art.edition = view.edition
			art.hide_suit = view.hide_suit
			art.face_up = view.face_up
			art.seen_mark = view.seen_mark
			art.matched = view.matched
			art.highlight = view.highlight
			art.strength = view.strength
		return dirty or (art.face_up and (art.matched or art.edition != ""))

	func update_tint() -> bool:
		if last_tint != view.modulate:
			last_tint = view.modulate
			paper.set_shader_parameter("tint", last_tint)
			contact.set_shader_parameter("opacity", last_tint.a)
			return true
		return false


func setup(board: Control, cards: Array[CardView], rival := false) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	position = -PAD
	size = board.size + PAD * 2.0
	center = board.size / 2.0
	board.add_child(self)
	# si el tablero se ve ampliado, se dibuja con esos píxeles de más
	world.size = Vector2i((size * maxf(1.0, board.scale.x)).round())
	world.own_world_3d = true
	world.gui_disable_input = true
	world.transparent_bg = true
	world.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(world)
	texture = world.get_texture()

	camera.set_perspective(rad_to_deg(2.0 * atan(size.y * 0.5 / DISTANCE)), 300.0, 1400.0)
	world.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, -32, 0)
	sun.light_color = Color("fff1da")
	sun.light_energy = 0.76
	world.add_child(sun)
	lamp.omni_range = 178.0
	lamp.omni_attenuation = 1.4
	lamp.light_energy = 0.0
	world.add_child(lamp)
	_build_table(board.size, rival)

	var card_size := cards[0].card_size()
	var columns := ceili(sqrt(cards.size()))
	var grid := Vector2(columns, ceili(float(cards.size()) / columns))
	atlas.size = Vector2i(card_size * grid)
	atlas.disable_3d = true
	atlas.gui_disable_input = true
	atlas.transparent_bg = true
	atlas.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	world.add_child(atlas)
	var box := BoxMesh.new()
	box.size = Vector3(card_size.x, card_size.y, 3.0)
	var shadow := QuadMesh.new()
	shadow.size = card_size + Vector2(20, 20)
	for i in cards.size():
		var piece := Piece.new()
		pieces.append(piece)
		piece.view = cards[i]
		piece.view.spatial = true
		piece.view.to_flat = _flat_point.bind(piece.view)
		piece.view.queue_redraw()
		var cell := Vector2(i % columns, floori(float(i) / columns))
		piece.art.square = piece.view.square
		piece.art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.art.position = cell * card_size
		atlas.add_child(piece.art)
		piece.paper.shader = PAPER
		piece.paper.set_shader_parameter("faces", atlas.get_texture())
		piece.paper.set_shader_parameter("card_size", card_size)
		piece.paper.set_shader_parameter("cell", Vector4(cell.x / grid.x, cell.y / grid.y, 1.0 / grid.x, 1.0 / grid.y))
		piece.body.mesh = box
		piece.body.material_override = piece.paper
		world.add_child(piece.body)
		piece.contact.shader = CONTACT
		piece.contact.set_shader_parameter("card_size", card_size)
		piece.shade.mesh = shadow
		piece.shade.material_override = piece.contact
		world.add_child(piece.shade)
	_update(0.0)


func _build_table(board_size: Vector2, rival: bool) -> void:
	var rail := MeshInstance3D.new()
	var block := BoxMesh.new()
	block.size = Vector3(board_size.x + 20, board_size.y + 20, THICK)
	var finish := ShaderMaterial.new()
	finish.shader = RAIL
	finish.set_shader_parameter("top", THICK / 2.0)
	finish.set_shader_parameter("extent", board_size / 2.0 + Vector2(10, 10))
	finish.set_shader_parameter("enamel", Palette.PINK if rival else Palette.CYAN)
	rail.mesh = block
	rail.material_override = finish
	rail.position.z = -THICK / 2.0 - 0.2
	world.add_child(rail)


func pulse(combo: int, point: Vector2) -> void:
	_focus = point - center
	_pulse = minf(combo, 8.0) / 8.0 * Session.fx("flashes")


func _process(delta: float) -> void:
	_update(delta)


func _orbit() -> bool:
	var look := Parallax.value.clamp(-Vector2.ONE, Vector2.ONE)
	if look.length_squared() < 0.000004:
		look = Vector2.ZERO
	if look == _look or (look != Vector2.ZERO and look.distance_squared_to(_look) < 0.000004):
		return false
	_look = look
	# Órbita alrededor de la cara de las cartas: el centro no se mueve.
	camera.rotation_degrees = Vector3(SEAT * tilt - _look.y * ANGLE.x, -_look.x * ANGLE.y, 0)
	camera.position = Vector3(0, 0, FACE) + camera.basis.z * DISTANCE
	return true


## Dónde se ve en pantalla un punto del tablero (los dos en coordenadas del tablero).
func project(p: Vector2) -> Vector2:
	var q := camera.basis.inverse() * (Vector3(p.x - center.x, center.y - p.y, FACE) - camera.position)
	return center + Vector2(q.x, -q.y) * DISTANCE / -q.z


## Lo contrario: qué punto del tablero hay debajo de uno de la pantalla.
func unproject(p: Vector2) -> Vector2:
	var ray := camera.basis * Vector3(p.x - center.x, center.y - p.y, -DISTANCE)
	var hit := camera.position + ray * ((FACE - camera.position.z) / ray.z)
	return center + Vector2(hit.x, -hit.y)


## Punto local de una carta, tal como lo da el ratón, llevado a la mesa inclinada.
func _flat_point(p: Vector2, card: CardView) -> Vector2:
	var t := card.get_transform()
	return t.affine_inverse() * unproject(t * p)


func _update(delta: float) -> void:
	var paint := delta == 0.0
	var redraw := _orbit() or _pulse > 0.0
	var hovered := false
	var target := Vector2.ZERO
	for piece in pieces:
		var card := piece.view
		if not is_instance_valid(card) or not card.visible:
			redraw = redraw or piece.body.visible
			piece.body.visible = false
			piece.shade.visible = false
			continue
		paint = piece.sync() or paint
		redraw = piece.update_tint() or redraw
		var pose := card.surface_pose()
		var flip := acos(clampf(card.scale.x, 0.0, 1.0))
		if card.face_up:
			flip = -flip
		var pos := card.position + card.size * 0.5 - center
		if pose.z > 0.05:
			hovered = true
			target = pos
		if piece.body.visible and piece.last_position == pos and piece.last_pose == pose and piece.last_flip == flip and piece.last_rotation == card.rotation:
			continue
		piece.last_position = pos
		piece.last_pose = pose
		piece.last_flip = flip
		piece.last_rotation = card.rotation
		redraw = true
		var rise := absf(sin(flip))
		var lift := maxf(rise, pose.z)
		piece.body.visible = true
		piece.shade.visible = true
		piece.body.position = Vector3(pos.x, -pos.y + lift * 3.0, 2.0 + rise * 26.0 + pose.z * 12.0)
		piece.body.rotation = Vector3(-pose.x, pose.y + flip, -card.rotation)
		piece.body.scale = Vector3.ONE * (1.0 + pose.z * 0.06)
		piece.shade.position = Vector3(pos.x + 1.0 + lift * 3.0, -pos.y - 3.0 - lift * 4.0, 0.0)
		piece.shade.scale.x = 1.0 - rise * 0.65
		piece.paper.set_shader_parameter("lift", lift)
		piece.contact.set_shader_parameter("lift", lift)
	if paint:
		atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not paint and not redraw:
		return
	world.render_target_update_mode = SubViewport.UPDATE_ONCE
	_pulse = move_toward(_pulse, 0.0, delta * 2.2)
	var focus := _focus if _pulse > 0.0 else target
	lamp.position = Vector3(focus.x - 26, -focus.y + 38, 72)
	lamp.light_color = Color("ffb448") if _pulse > 0.0 else Color("8bddff")
	lamp.light_energy = _pulse * 3.0 if _pulse > 0.0 else (0.85 if hovered else 0.0)
