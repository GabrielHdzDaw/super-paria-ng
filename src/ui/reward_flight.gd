extends Control
## Un solo visor transparente para las gemas y las fichas de cada cobro.
## El eje Z da volumen al giro. Las posiciones XY siguen el HUD en píxeles.

signal arrived

const FLIGHT_TIME := 0.32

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
	origin = origin.clamp(Vector2(56, 68), size - Vector2(56, 64))
	var count := clampi(amount + 2, 3, 8) if money else 2 + level
	var label := UI.title("+%d" % (GameUnits.amount(amount) if money else amount), 20, Palette.GOLD if money else Palette.MINT)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(label)
	_labels.append(label)
	label.position = origin + Vector2(-label.get_minimum_size().x / 2, 40 if money else -66)
	for i in count:
		var node := MeshInstance3D.new()
		node.mesh = _coin if money else _gem
		_world.add_child(node)
		if money:
			var face := MeshInstance3D.new()
			face.mesh = _rim
			node.add_child(face)
		# La espiral deja las piezas exteriores debajo y el centro encima.
		# Cada una tiene su propio plano de profundidad para evitar intersecciones.
		var phase := i * 2.399963 + (0.7 if money else 0.0)
		var radius := sqrt(float(i)) * (6.2 if money else 7.0)
		var offset := Vector2(cos(phase), 0.69 * sin(phase)) * radius
		var spread := Vector2(0, 27 if money else -29) + offset
		var delay := i * 0.016
		_tokens.append({"node": node, "start": origin, "spread": spread, "end": dest,
			"phase": phase, "depth": -22.0 * _tokens.size(), "delay": delay, "money": money})
		_duration = maxf(_duration, _hold + delay + FLIGHT_TIME)
	set_process(true)
	_process(0)


func _process(delta: float) -> void:
	_age += delta
	for t in _tokens:
		var node: MeshInstance3D = t.node
		var flight := clampf((_age - _hold - t.delay) / FLIGHT_TIME, 0, 1)
		var rise := ease(clampf((_age - t.delay * 0.35) / 0.14, 0, 1), 0.35)
		var pos: Vector2 = t.start + t.spread * rise
		pos.y -= 4.0 * sin(rise * PI) + rise * sin(_age * 5 + t.phase)
		pos = pos.lerp(t.end, flight * flight)
		pos.y -= (24 + 6 * cos(t.phase)) * sin(PI * flight)
		node.position = Vector3(pos.x, -pos.y, t.depth)
		if t.money:
			node.rotation = Vector3(1.03 + 0.28 * sin(_age * 9 + t.phase), t.phase, 0.38 * cos(t.phase) + flight * TAU)
		else:
			node.rotation = Vector3(0.25, _age * 5 + t.phase, 0.44 * sin(t.phase))
		node.scale = Vector3.ONE * maxf(0.01, (0.4 + 0.6 * rise) * (1 - flight * flight))
	for label in _labels:
		label.modulate.a = clampf(1.0 - (_age - _hold) / FLIGHT_TIME, 0, 1)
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
