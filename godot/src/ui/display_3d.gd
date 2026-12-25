extends SubViewport
## Un atlas compartido para los objetos de una pantalla. Cada Control
## conserva su sitio, sus eventos y el recorte de su contenedor.

const PAPER := preload("res://src/cards/paper.gdshader")
const TOKEN := preload("res://src/cards/token.gdshader")
const CHIP := preload("res://assets/art/placeholder/icons/chip.png")
var sheet := SubViewport.new()
var models: Array[MeshInstance3D] = []
var sources: Array[Control] = []
var images: Array[TextureRect] = []
var _elapsed := 0.0
var _animated := false


func setup(host: Node, items: Array) -> void:
	if not Session.settings.table_3d:
		free()
		return
	for item in items:
		if item is JokerView or item is MenuCard or (item is CardView and not item.mini):
			sources.append(item)
		elif item is TextureRect and item.texture == CHIP:
			sources.append(item)
	if sources.is_empty():
		free()
		return
	var tile := Vector2(236, 150) if sources[0] is MenuCard else Vector2(72, 88)
	var cols := ceili(sqrt(sources.size()))
	size = Vector2i(tile * Vector2(cols, ceili(float(sources.size()) / cols)))
	own_world_3d = true
	transparent_bg = true
	gui_disable_input = true
	host.add_child(self)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = size.y
	eye.position.z = 200
	add_child(eye)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-26, -32, 0)
	sun.light_energy = 0.81
	add_child(sun)
	sheet.disable_3d = true
	sheet.size = size
	sheet.gui_disable_input = true
	sheet.transparent_bg = true
	sheet.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(sheet)
	for i in sources.size():
		var origin := tile * Vector2(i % cols, floori(float(i) / cols))
		_make_item(sources[i], origin, tile)
	render_target_update_mode = UPDATE_ONCE
	sheet.render_target_update_mode = UPDATE_ONCE


func _make_item(item: Control, origin: Vector2, tile: Vector2) -> void:
	var model := MeshInstance3D.new()
	var finish := ShaderMaterial.new()
	var middle := origin + tile / 2.0
	var location := middle - Vector2(size) / 2.0
	model.position = Vector3(location.x, -location.y, 0)
	if item is TextureRect:
		var disk := CylinderMesh.new()
		disk.radial_segments = 24
		disk.top_radius = 8.0
		disk.bottom_radius = 8.0
		disk.height = 3.0
		model.mesh = disk
		finish.shader = TOKEN
		finish.set_shader_parameter("stamp", CHIP)
	else:
		var art: Control
		var span := item.custom_minimum_size
		finish.shader = PAPER
		if item is MenuCard:
			art = MenuCard.new(item.kind)
			for child in item.get_children():
				if child is CanvasItem:
					child.hide()
			item.clip_contents = false
			item.spatial = true
			finish.set_shader_parameter("panel", true)
			finish.set_shader_parameter("enamel", Color(MenuCard.THEMES[item.kind].color))
			_animated = true
		elif item is JokerView:
			var joker := JokerView.make_locked(item.id) if item.kind == "locked" else JokerView.make(item.kind, item.id)
			joker.floating = false
			joker.set_edition(item.edition)
			art = joker
			finish.set_shader_parameter("octagon", item.boost)
			_animated = _animated or item.edition != ""
		else:
			var card := CardView.from_data(item.data, item.face_up)
			card.square = item.square
			card.special = item.special
			card.edition = item.edition
			card.hide_suit = item.hide_suit
			art = card
			_animated = _animated or item.edition != ""
		art.position = middle - span / 2.0
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet.add_child(art)
		var box := BoxMesh.new()
		box.size = Vector3(span.x, span.y, 3.0)
		model.mesh = box
		finish.set_shader_parameter("faces", sheet.get_texture())
		finish.set_shader_parameter("card_size", span)
		finish.set_shader_parameter("cell", Vector4(art.position.x / size.x, art.position.y / size.y, span.x / size.x, span.y / size.y))
	model.material_override = finish
	add_child(model)
	models.append(model)
	item.self_modulate.a = 0.0
	var region := AtlasTexture.new()
	region.atlas = get_texture()
	region.region = Rect2(origin, tile)
	var image := TextureRect.new()
	images.append(image)
	image.texture = region
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_child(image)
	if item is TextureRect:
		image.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	else:
		image.position = ((item.custom_minimum_size - tile) / 2.0).round()


func _process(delta: float) -> void:
	_elapsed += delta
	var dirty := _animated
	var look := Parallax.value * 0.0698
	for i in sources.size():
		var item := sources[i]
		if not is_instance_valid(item):
			continue
		var model := models[i]
		var angles := Vector3(look.y, look.x, 0)
		if item is TextureRect:
			angles += Vector3(PI * 0.5 - 0.22, 0.36 * sin(_elapsed * 2.2) * Session.fx("parallax"), 0)
		elif item is MenuCard:
			angles *= 1.65
		else:
			var pose: Vector3 = item.surface_pose()
			angles += Vector3(-pose.x, pose.y, 0)
			var zoom := 1.0 + pose.z * 0.065
			if not is_equal_approx(model.scale.x, zoom):
				model.scale = Vector3.ONE * zoom
				model.material_override.set_shader_parameter("lift", pose.z)
				dirty = true
			if item is JokerView and item.floating:
				var bob := roundf(sin(_elapsed * 2.0 + i) * (1.0 - pose.z) * 1.5)
				var image := images[i]
				image.position.y = roundf((item.custom_minimum_size.y - image.size.y) * 0.5) + bob
		if not model.rotation.is_equal_approx(angles):
			model.rotation = angles
			dirty = true
	if _animated:
		sheet.render_target_update_mode = UPDATE_ONCE
	if dirty:
		render_target_update_mode = UPDATE_ONCE
