class_name AvatarEditor
extends Control
## Editor de tu personaje: piezas una a una, personajes ya hechos y un botón
## de aleatorio que mezcla piezas. A la izquierda, el retrato y la figurita
## que camina por el mapa.

## Escena a la que se vuelve al terminar.
static var back_to := "res://scenes/run/run_setup.tscn"

var spec: Dictionary
var _preset := 0
var _portrait: Avatar
var _walker: Avatar
var _rows: VBoxContainer
var _name: Label
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	spec = Avatar.current()
	add_child(BattleBackground.new("ante1"))
	Audio.play_music("menu")
	var panel := UI.panel()
	panel.position = Vector2(16, 10)
	panel.custom_minimum_size = Vector2(608, 340)
	add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	panel.add_child(h)

	# a la izquierda: cómo queda
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(200, 0)
	left.add_theme_constant_override("separation", 6)
	h.add_child(left)
	var t := UI.title("TU PERSONAJE", 20, Palette.GOLD)
	left.add_child(t)
	var pics := HBoxContainer.new()
	pics.add_theme_constant_override("separation", 10)
	left.add_child(pics)
	_portrait = Avatar.make(spec, "portrait", 3.0)
	pics.add_child(_portrait)
	var wbox := CenterContainer.new()
	wbox.custom_minimum_size = Vector2(48, 144)
	pics.add_child(wbox)
	_walker = Avatar.make(spec, "walker", 3.0)
	_walker.walking = true
	wbox.add_child(_walker)
	_name = UI.text("", Palette.CYAN)
	left.add_child(_name)
	left.add_child(UI.button("YA HECHOS: SIGUIENTE", _next_preset))
	left.add_child(UI.button("ALEATORIO", _randomize))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sp)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	left.add_child(foot)
	foot.add_child(UI.button("VOLVER", func(): Scenes.go(back_to)))
	var ok := UI.button("LISTO", _done)
	ok.custom_minimum_size = Vector2(90, 0)
	ok.add_to_group("gamepad_first")
	foot.add_child(ok)

	# a la derecha: las piezas
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_rows)
	_build_rows()
	_refresh()
	UI.pop_in(panel)


func _build_rows() -> void:
	for c in _rows.get_children():
		c.queue_free()
	for part in Avatar.PARTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_rows.add_child(row)
		var l := UI.text(tr(Avatar.PART_NAMES[part]), Palette.PARCHMENT)
		l.custom_minimum_size = Vector2(130, 0)
		row.add_child(l)
		var prev := UI.button("<", _cycle.bind(part, -1))
		prev.custom_minimum_size = Vector2(22, 0)
		row.add_child(prev)
		var holder := CenterContainer.new()
		holder.custom_minimum_size = Vector2(150, 0)
		holder.name = "value_" + part
		row.add_child(holder)
		var nxt := UI.button(">", _cycle.bind(part, 1))
		nxt.custom_minimum_size = Vector2(22, 0)
		row.add_child(nxt)
	UI.tight(_rows)


func _value_view(part: String) -> Control:
	var v: String = spec[part]
	if v.begins_with("#"):
		var sw := ColorRect.new()
		sw.color = Color(v)
		sw.custom_minimum_size = Vector2(60, 10)
		return sw
	return UI.text(tr(Avatar.OPTION_NAMES.get(v, v.to_upper())), Palette.CREAM)


func _cycle(part: String, d: int) -> void:
	var opts: Array = Avatar.PARTS[part]
	var i := opts.find(spec[part])
	spec[part] = opts[posmod(i + d, opts.size())]
	spec["name"] = ""
	_refresh()


func _next_preset() -> void:
	spec = Avatar.normalize(Avatar.PRESETS[_preset])
	_preset = (_preset + 1) % Avatar.PRESETS.size()
	_refresh()


func _randomize() -> void:
	spec = Avatar.random_spec(_rng)
	Audio.play_sfx("deal", -4.0)
	_refresh()
	UI.bump(_portrait)


func _refresh() -> void:
	_portrait.spec = spec
	_portrait.queue_redraw()
	_walker.spec = spec
	_walker.queue_redraw()
	_name.text = tr(spec.get("name", "")) if spec.get("name", "") != "" else tr("A TU MANERA")
	for row in _rows.get_children():
		var holder := row.get_child(2) as Control
		if holder == null:
			continue
		for c in holder.get_children():
			c.queue_free()
		holder.add_child(_value_view(String(holder.name).trim_prefix("value_")))


func _done() -> void:
	Avatar.save(spec)
	Toast.say(tr("PERSONAJE GUARDADO"))
	Scenes.go(back_to)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Scenes.go(back_to)
