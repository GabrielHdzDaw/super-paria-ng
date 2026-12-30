extends Control
## Un solo visor transparente para las gemas de todos los cobros. Cada gema
## lleva su propia salida, así que pueden volar varios premios a la vez.
## El eje Z da volumen al giro. Las posiciones XY siguen el HUD en píxeles.

signal credited(value: int, index: int)
signal arrived

const FLIGHT_TIME := 0.14

var _world := SubViewport.new()
var _tokens: Array[Dictionary] = []
var _labels: Array[Dictionary] = []
var _age := 0.0
var _hold := 0.0
var _gem: ArrayMesh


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
	hide()
	set_process(false)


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
	_hold = hold
	if visible:
		return  # ya hay gemas en el aire
	_age = 0
	_world.size = Vector2i(size)
	var cam := _world.get_camera_3d()
	cam.size = size.y
	cam.position = Vector3(size.x / 2, -size.y / 2, 100)
	_world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	show()


func launch(origin: Vector2, dest: Vector2, amount: int, level: int) -> void:
	if amount <= 0:
		return
	origin = origin.clamp(Vector2(56, 68), size - Vector2(56, 64))
	var count := mini(amount, 2 + level)
	var label := UI.title("+%d" % amount, 20, Palette.MINT)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(label)
	_labels.append({"node": label, "out": _age + _hold})
	label.position = origin + Vector2(-label.get_minimum_size().x / 2, -66)
	# planos de profundidad que no usan las gemas que siguen en el aire
	var used := _tokens.map(func(t): return t.plane)
	var plane := 0
	for i in count:
		while used.has(plane):
			plane += 1
		var node := MeshInstance3D.new()
		node.mesh = _gem
		_world.add_child(node)
		# La espiral deja las piezas exteriores debajo y el centro encima.
		# Cada una tiene su propio plano de profundidad para evitar intersecciones.
		var phase := i * 2.399963
		var radius := sqrt(float(i)) * 7.0
		var offset := Vector2(cos(phase), 0.69 * sin(phase)) * radius
		var spread := Vector2(0, -29) + offset
		_tokens.append({"node": node, "start": origin, "spread": spread, "end": dest,
			"phase": phase, "depth": -22.0 * plane, "plane": plane, "born": _age, "out": _age + _hold + i * FLIGHT_TIME, "index": i, "value": amount / count + int(i < amount % count)})
		plane += 1
	set_process(true)
	_process(0)


func _process(delta: float) -> void:
	_age += minf(delta, FLIGHT_TIME)
	for t in _tokens.duplicate():
		var node: MeshInstance3D = t.node
		var flight := clampf((_age - t.out) / FLIGHT_TIME, 0, 1)
		var rise := ease(clampf((_age - t.born - t.index * 0.01) / 0.14, 0, 1), 0.35)
		var pos: Vector2 = t.start + t.spread * rise
		pos.y -= 4.0 * sin(rise * PI) + rise * sin(_age * 5 + t.phase)
		pos = pos.lerp(t.end, flight * flight)
		pos.y -= (24 + 6 * cos(t.phase)) * sin(PI * flight)
		node.position = Vector3(pos.x, -pos.y, t.depth)
		if flight >= 1.0:
			_tokens.erase(t)
			node.queue_free()
			credited.emit(t.value, t.index)
			continue
		node.rotation = Vector3(0.25, _age * 5 + t.phase, 0.44 * sin(t.phase))
		node.scale = Vector3.ONE * maxf(0.01, (0.4 + 0.6 * rise) * (1 - flight * flight))
	for l in _labels.duplicate():
		l.node.modulate.a = clampf(1.0 - (_age - l.out) / FLIGHT_TIME, 0, 1)
		if _age >= l.out + FLIGHT_TIME:
			_labels.erase(l)
			l.node.queue_free()
	if _tokens.is_empty() and _labels.is_empty():
		_world.render_target_update_mode = SubViewport.UPDATE_DISABLED
		hide()
		set_process(false)
		arrived.emit()
