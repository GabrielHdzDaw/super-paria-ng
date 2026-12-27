extends Control
## Un solo visor transparente para las gemas y las fichas de cada cobro.
## El eje Z da volumen al giro. Las posiciones XY siguen el HUD en píxeles.

signal arrived

var _world := SubViewport.new()
var _tokens: Array[Dictionary] = []
var _labels: Array[Label] = []
var _age := 0.0
var _hold := 0.0
var _duration := 0.0
var _gem: ArrayMesh
var _coin: CylinderMesh
var _rim: CylinderMesh


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_world.transparent_bg = true
	_world.own_world_3d = true
	_world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 100
	_world.add_child(camera)
	var image := TextureRect.new()
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	image.texture = _world.get_texture()
	add_child(image)
	_gem = _jewel()
	_coin = _disc(7, 3, Palette.AMBER)
	_rim = _disc(5, 3.4, Palette.GOLD)
	hide()
	set_process(false)


func _disc(radius: float, height: float, color: Color) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.material = mat
	return mesh


func _jewel() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors := [Palette.MINT, Palette.CYAN, Palette.SKY, Palette.BLUE]
	for i in 6:
		var a := Vector3(8, 0, 0).rotated(Vector3.UP, i * TAU / 6)
		var b := a.rotated(Vector3.UP, TAU / 6)
		for top in [true, false]:
			st.set_color(colors[(i + int(top)) % 4].lightened(0.35) if top else colors[i % 4])
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(Vector3(0, 6 if top else -10, 0))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


func begin(hold: float) -> void:
	_age = 0
	_hold = hold
	_duration = hold
	_world.size = Vector2i(size)
	var cam := _world.get_camera_3d()
	cam.size = size.y
	cam.position = Vector3(size.x / 2, -size.y / 2, 100)
	_world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	show()


func launch(origin: Vector2, dest: Vector2, amount: int, level: int, money: bool) -> void:
	if amount <= 0:
		return
	var count := mini(amount, 6) if money else 1 + level / 2
	var label := UI.title("+%d" % amount, 20, Palette.GOLD if money else Palette.MINT)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(label)
	_labels.append(label)
	label.position = origin + Vector2(-label.get_minimum_size().x / 2, 9 if money else -34)
	for i in count:
		var node := MeshInstance3D.new()
		node.mesh = _coin if money else _gem
		_world.add_child(node)
		if money:
			var face := MeshInstance3D.new()
			face.mesh = _rim
			node.add_child(face)
		var spread := Vector2((i - (count - 1) * 0.5) * 16, (11 if money else -11) - 5 * (i % 2))
		var delay := i * 0.023
		_tokens.append({"node": node, "start": origin, "spread": spread, "end": dest,
			"delay": delay, "money": money})
		_duration = maxf(_duration, _hold + delay + 0.24)
	set_process(true)
	_process(0)


func _process(delta: float) -> void:
	_age += delta
	for t in _tokens:
		var node: MeshInstance3D = t.node
		var flight := clampf((_age - _hold - t.delay) / 0.24, 0, 1)
		var rise := ease(minf(_age / 0.11, 1), 0.35)
		var pos: Vector2 = t.start + t.spread * rise
		pos = pos.lerp(t.end, flight * flight)
		pos.y -= 24 * sin(PI * flight)
		node.position = Vector3(pos.x, -pos.y, t.delay * 100)
		node.rotation = Vector3(1.05 + 0.48 * sin(_age * 13), 0, _age * 6) if t.money else Vector3(0.25, _age * 7 + t.delay * 45, 0.22)
		node.scale = Vector3.ONE * maxf(0.01, (0.4 + 0.6 * rise) * (1 - flight * flight))
	for label in _labels:
		label.modulate.a = clampf(1.0 - (_age - _hold) / 0.24, 0, 1)
	if _age >= _duration:
		for t in _tokens:
			t.node.queue_free()
		for label in _labels:
			label.queue_free()
		_labels.clear()
		_tokens.clear()
		_world.render_target_update_mode = SubViewport.UPDATE_DISABLED
		hide()
		set_process(false)
		arrived.emit()
