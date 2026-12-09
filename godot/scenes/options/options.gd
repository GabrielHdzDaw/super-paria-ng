extends Control
## Opciones: volúmenes, pantalla completa y vibración de pantalla.


func _ready() -> void:
	add_child(BattleBackground.new("menu"))
	Audio.play_music("menu")
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	Parallax.register(center, 3.0)
	var panel := UI.panel()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(260, 0)
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	UI.pop_in(panel)
	var t := UI.title("OPCIONES", 40, Palette.GOLD, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_slider(v, "MUSICA", "music")
	_slider(v, "EFECTOS", "sfx")
	_slider(v, "VOCES", "voice")
	_check(v, "PANTALLA COMPLETA", "fullscreen")
	_check(v, "VIBRACION DE PANTALLA", "shake")
	_check(v, "FILTRO CRT", "crt")
	v.add_child(UI.button("VOLVER", func():
		Session.save_settings()
		Session.to_menu()))


func _slider(parent: Control, label: String, key: String) -> void:
	var h := HBoxContainer.new()
	var l := UI.text(label)
	l.custom_minimum_size = Vector2(90, 0)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.1
	s.value = Session.settings[key]
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(x):
		Session.settings[key] = x
		Session.apply_settings()
		Audio.play_sfx("click", -6.0))
	h.add_child(s)
	parent.add_child(h)


func _check(parent: Control, label: String, key: String) -> void:
	var c := CheckButton.new()
	c.text = label
	c.button_pressed = Session.settings[key]
	c.toggled.connect(func(on):
		Session.settings[key] = on
		Session.apply_settings())
	parent.add_child(c)


## Clic derecho: guarda y vuelve.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Session.save_settings()
		Session.to_menu()
