extends Control
## Opciones en tres pestañas: sonido, pantalla y juego.

const TABS := ["SONIDO", "PANTALLA", "VISUAL", "JUEGO"]
const DISPLAY_MODES := ["windowed", "borderless", "fullscreen"]
const DISPLAY_NAMES := ["VENTANA", "PANTALLA COMPLETA", "COMPLETA EXCLUSIVA"]
const SCALING := ["hd", "fill", "pixel"]
const SCALING_NAMES := ["ALTA RESOLUCION", "RELLENAR", "PIXEL PERFECTO"]
const MOBILE_SCALING_NAMES := ["ALTA RESOLUCION", "RENDIMIENTO (PIXEL)"]
const BG_MOTION := ["full", "soft", "still"]
const BG_NAMES := ["DINAMICOS", "SUAVES", "QUIETOS"]
const FPS := [0, 30, 60, 120, 144]

## Pestaña abierta (se conserva al recargar la escena, p. ej. al cambiar el idioma).
static var tab := 0

var _body: VBoxContainer
var _tabs: Array[Button] = []


func _ready() -> void:
	add_child(BattleBackground.new("options"))
	Audio.play_music("menu")
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	Parallax.register(center, 3.0)
	var panel := UI.panel()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(440, 0)
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	UI.pop_in(panel)
	var t := UI.title("OPCIONES", 40, Palette.GOLD, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	for i in TABS.size():
		var b := UI.button(TABS[i], _show.bind(i))
		b.set_meta("sfx", "tab")
		b.custom_minimum_size = Vector2(110, 0)
		row.add_child(b)
		_tabs.append(b)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 4)
	_body.custom_minimum_size = Vector2(0, 196)
	v.add_child(_body)
	v.add_child(UI.button("VOLVER", _back))
	_show(tab)


func _show(i: int) -> void:
	tab = i
	for k in _tabs.size():
		_tabs[k].disabled = k == i
	for c in _body.get_children():
		c.queue_free()
	match i:
		0:
			_slider("MUSICA", "music")
			_slider("EFECTOS", "sfx")
			_slider("VOCES", "voice")
		1 when Session.mobile:
			# HD: nítido pero dibuja a la resolución nativa; rendimiento: 800x360 estirado
			_cycle("ESCALADO", MOBILE_SCALING_NAMES, 0 if Session.settings["scaling"] == "hd" else 1, func(n):
				Session.settings["scaling"] = "hd" if n == 0 else "fill")
			_bg_cycle()
			_fps_cycle()
			_check("MOSTRAR FPS", "show_fps")
		1:
			var mode_i := maxi(0, DISPLAY_MODES.find(Session.settings["display"]))
			_cycle("MODO", DISPLAY_NAMES, mode_i, func(n):
				Session.settings["display"] = DISPLAY_MODES[n])
			var scales: Array = []
			for s in range(1, Session.max_window_scale() + 1):
				scales.append("%dx%d (x%d)" % [640 * s, 360 * s, s])
			var sc := _cycle("TAMAÑO DE VENTANA", scales, clampi(int(Session.settings["window_scale"]) - 1, 0, scales.size() - 1), func(n):
				Session.settings["window_scale"] = n + 1)
			sc.disabled = Session.settings["display"] != "windowed"
			_cycle("ESCALADO", SCALING_NAMES, maxi(0, SCALING.find(Session.settings["scaling"])), func(n):
				Session.settings["scaling"] = SCALING[n])
			_bg_cycle()
			_fps_cycle()
			var checks := GridContainer.new()
			checks.columns = 2
			checks.add_theme_constant_override("h_separation", 6)
			_body.add_child(checks)
			_check("VSYNC", "vsync", checks)
			_check("MOSTRAR FPS", "show_fps", checks)
		2:
			_slider("BLOOM", "bloom")
			_slider("FILTRO CRT", "crt")
			_slider("VIBRACION DE PANTALLA", "shake")
			_slider("DESTELLOS", "flashes")
			_slider("PARALLAX", "parallax")
			_check("2.5D", "table_3d")
		3:
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 4)
			_body.add_child(grid)
			if Session.mobile:
				_check("VIBRACION DEL MOVIL", "vibration", grid)
			else:
				_check("CURSOR DE GUANTE", "custom_cursor", grid)
			_check("BARAJA DE 4 COLORES", "four_color", grid)
			_text_cycle()
			_cycle("IDIOMA", Session.LANGUAGES.values(), Session.LANGUAGES.keys().find(Session.settings["locale"]), func(n):
				Session.settings["locale"] = Session.LANGUAGES.keys()[n]
				Session.save_settings()
				Scenes.go("res://scenes/options/options.tscn"))
			_body.add_child(UI.button("TU PERSONAJE", func():
				AvatarEditor.back_to = "res://scenes/options/options.tscn"
				Scenes.go("res://scenes/avatar/avatar_editor.tscn")))
			_body.add_child(UI.button("REPETIR TUTORIAL", func():
				Tutorial.request()
				Toast.say("EL TUTORIAL SALDRA EN TU PROXIMA RUN")))


func _slider(label: String, key: String) -> void:
	var h := HBoxContainer.new()
	var l := UI.text(label)
	l.custom_minimum_size = Vector2(120, 0)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.1
	s.value = Session.fx(key) if not key in ["music", "sfx", "voice"] else float(Session.settings[key])
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(x):
		Session.settings[key] = x
		Session.apply_settings()
		Audio.play_sfx("ui_tab", -12.0, 0.8 + x * 0.5))
	h.add_child(s)
	_body.add_child(h)


## Fila con nombre y un botón "< valor >" que pasa al siguiente valor con
## clic izquierdo y al anterior con clic derecho.
func _bg_cycle() -> void:
	_cycle("FONDOS", BG_NAMES, maxi(0, BG_MOTION.find(Session.settings["bg_motion"])), func(n):
		Session.settings["bg_motion"] = BG_MOTION[n])


func _fps_cycle() -> void:
	var fps_names: Array = []
	for f in FPS:
		fps_names.append(tr("SIN LIMITE") if f == 0 else str(f))
	_cycle("LIMITE DE FPS", fps_names, maxi(0, FPS.find(int(Session.settings["max_fps"]))), func(n):
		Session.settings["max_fps"] = FPS[n])


func _text_cycle() -> void:
	_cycle("TAMAÑO DEL TEXTO", ["GRANDE", "PEQUEÑO (PIXEL)"], 0 if Session.settings["big_text"] else 1, func(n):
		Session.settings["big_text"] = n == 0
		Session.save_settings()
		Scenes.go("res://scenes/options/options.tscn"))


func _cycle(label: String, names: Array, current: int, on_change: Callable) -> Button:
	var h := HBoxContainer.new()
	var l := UI.text(label)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var b := Button.new()
	b.custom_minimum_size = Vector2(200, 0)
	b.set_meta("sfx", "tab")
	var state := {"i": current}
	var refresh := func(): b.text = "<  %s  >" % tr(names[state["i"]])
	refresh.call()
	var step := func(d: int):
		state["i"] = posmod(state["i"] + d, names.size())
		refresh.call()
		if d < 0:
			Audio.ui("tab")  # el clic izquierdo ya suena por ser botón
		on_change.call(state["i"])
		Session.apply_settings()
	b.pressed.connect(step.bind(1))
	b.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and not b.disabled:
			b.accept_event()
			step.call(-1))
	h.add_child(b)
	_body.add_child(h)
	return b


func _check(label: String, key: String, parent: Control = null) -> void:
	var c := CheckButton.new()
	c.text = label
	c.button_pressed = Session.settings[key]
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.toggled.connect(func(on):
		Session.settings[key] = on
		Session.apply_settings())
	(parent if parent else _body).add_child(c)


func _back() -> void:
	Session.save_settings()
	Session.to_menu()


## Clic derecho fuera de un selector: guarda y vuelve.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		var hovered := get_viewport().gui_get_hovered_control()
		if hovered is Button and hovered.text.begins_with("<"):
			return
		get_viewport().set_input_as_handled()
		_back()
