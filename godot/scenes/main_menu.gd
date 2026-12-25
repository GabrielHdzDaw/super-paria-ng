extends Control
## Menú principal: logo temático al azar arriba, carrusel de modos en el
## centro (cada uno con su fondo de niebla), opciones con la tuerca abajo a la
## izquierda y salir abajo a la derecha. Las cartas de los lados se pueden
## arrastrar y emparejar (minijuego, logro JUGGLER).

const SLIDE := 0.42          # segundos del cambio de opción
const CARD_Y := 150.0
## Fondo de cada opción: [estilo de niebla, paleta].
const LOOKS := {
	"run": [4, "forest"], "arcade": [2, "neon"], "zen": [0, "lagoon"],
	"versus": [1, "cherry"], "records": [5, "royal"], "upgrades": [3, "vapor"], "collection": [3, "grape"],
	"gallery": [1, "vapor"],
}

var _bg: MistBackground
var _decor: Control
var _ui: Control
var _options: Array[String] = []
var _index := 0
var _card: MenuCard
var _dots: HBoxContainer
var _continue: Button
## Pasos del carrusel: "mode" (modos y menús), "style" (CLASICA o ILUSTRADA
## tras elegir un modo de juego) y "size" (tamaño de mesa de Arcade).
var _stage := "mode"
## Modo de juego elegido en el primer paso.
var _mode := ""
## Índice del modo en el primer paso, para volver al mismo sitio.
var _mode_index := 0
var _back: Button
const PLAY_MODES := ["run", "arcade", "zen", "versus"]
var _busy := false
var _t := 0.0
var _floaters: Array[CardView] = []


func _ready() -> void:
	Session.restore_interrupted_board()
	Session.use_chosen_style()
	Audio.play_music("menu")
	_bg = MistBackground.new()
	add_child(_bg)
	_decor = Control.new()
	_decor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_decor)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact.mount(self, _ui, 0.8)
	add_child(_impact)
	Parallax.register(_ui, 3.0)

	_options.assign(_mode_options())

	# logo
	var logo := Logos.make_random()
	logo.position = Vector2(0, 4)
	_ui.add_child(logo)

	# carrusel
	var left := _arrow(-1)
	left.position = Vector2(320 - MenuCard.SIZE.x / 2 - 34, CARD_Y + MenuCard.SIZE.y / 2 - 16)
	var right := _arrow(1)
	right.position = Vector2(320 + MenuCard.SIZE.x / 2 + 6, CARD_Y + MenuCard.SIZE.y / 2 - 16)
	_dots = HBoxContainer.new()
	_dots.add_theme_constant_override("separation", 5)
	_ui.add_child(_dots)
	_continue = UI.button("CONTINUAR", Session.continue_run)
	_continue.position = Vector2(320 - 60, CARD_Y + MenuCard.SIZE.y + 14)
	_continue.size = Vector2(120, 0)
	_continue.add_to_group("gamepad_first")
	_ui.add_child(_continue)
	_back = UI.button("VOLVER", go_back)
	_back.position = Vector2(320 - 50, CARD_Y + MenuCard.SIZE.y + 14)
	_back.size = Vector2(100, 0)
	_back.visible = false
	_ui.add_child(_back)

	# esquinas: opciones y salir
	var gear := IconButton.new("gear")
	gear.position = Vector2(8, 360 - 34)
	gear.pressed.connect(func(): Scenes.go("res://scenes/options/options.tscn"))
	_ui.add_child(gear)
	var quit := IconButton.new("exit")
	quit.position = Vector2(640 - 34, 360 - 34)
	quit.pressed.connect(get_tree().quit)
	quit.visible = not Session.mobile  # en Android se sale con el botón atrás
	_ui.add_child(quit)
	if Session.demo:
		var d := UI.text("DEMO", Palette.STONE)
		d.position = Vector2(300, 346)
		_ui.add_child(d)

	_show_option(0, false)
	_spawn_floaters()
	Progress.achieved.connect(func(id: String):
		if id == "JUGGLER" and is_inside_tree() and _stage == "mode" and _gallery_open() and not _options.has("gallery"):
			_options.append("gallery")
			_refresh_dots())


func _gallery_open() -> bool:
	return (OS.is_debug_build() or Progress.achievements.has("JUGGLER")) and not Session.demo


func _arrow(dir: int) -> Button:
	var b := IconButton.new("left" if dir < 0 else "right")
	b.pressed.connect(func(): step(dir))
	_ui.add_child(b)
	return b


func _over_ui(p: Vector2) -> bool:
	if _card and _card.get_global_rect().has_point(p):
		return true
	for c in _ui.get_children():
		if c is BaseButton and c.visible and (c as Control).get_global_rect().has_point(p):
			return true
	return false


## Cambia de opción: la actual sale deslizándose y la nueva entra del otro lado.
func step(dir: int) -> void:
	if _busy:
		return
	_index = posmod(_index + dir, _options.size())
	Audio.ui("hover")
	_show_option(dir, true)


func _show_option(dir: int, animate: bool) -> void:
	var kind: String = _options[_index]
	var look: Array = LOOKS[kind if _stage == "mode" else _mode]
	_bg.show_look(look[0], look[1], 0.9 if animate else 0.0)
	var old := _card
	_card = MenuCard.new(kind)
	_card.position = Vector2(320 - MenuCard.SIZE.x / 2, CARD_Y)
	_card.pressed.connect(_activate)
	_card.add_to_group("gamepad_first")
	_ui.add_child(_card)
	_ui.move_child(_card, 1)
	UI.display_3d(_card, [_card])
	var home := _card.position
	if animate and old:
		_busy = true
		var w := 250.0 * dir
		_card.position = home + Vector2(w, 0)
		_card.modulate.a = 0.0
		_card.scale = Vector2(0.82, 0.82)
		old.remove_from_group("gamepad_first")
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(old, "position", old.position - Vector2(w, 0), SLIDE)
		tw.tween_property(old, "modulate:a", 0.0, SLIDE * 0.7)
		tw.tween_property(old, "scale", Vector2(0.82, 0.82), SLIDE)
		tw.tween_property(_card, "position", home, SLIDE)
		tw.tween_property(_card, "modulate:a", 1.0, SLIDE * 0.8)
		tw.tween_property(_card, "scale", Vector2.ONE, SLIDE)
		tw.chain().tween_callback(func():
			old.queue_free()
			_busy = false)
	elif old:
		old.queue_free()
	_continue.visible = kind == "run" and Session.has_run()
	_back.visible = _stage != "mode"
	if _stage == "style" and Session.active_style != kind:
		# las cartas del fondo enseñan la modalidad que tienes delante
		Session.active_style = kind
		_respawn_floaters()
	_refresh_dots()


func _respawn_floaters() -> void:
	_drag = null
	for c in _floaters:
		c.queue_free()
	_floaters.clear()
	_spawn_floaters()


## Cambia de paso del carrusel: entra deslizándose como un cambio de opción.
func _enter_stage(stage: String, options: Array, index: int, dir := 1) -> void:
	_stage = stage
	_options.assign(options)
	_index = clampi(index, 0, options.size() - 1)
	Audio.ui("hover")
	_show_option(dir, true)


## Clic derecho, Esc o VOLVER: un paso atrás.
func go_back() -> void:
	if _busy or _stage == "mode":
		return
	if _stage == "size":
		_enter_stage("style", CardStyle.ALL, CardStyle.ALL.find(Session.chosen_style()), -1)
		return
	Session.use_chosen_style()
	_respawn_floaters()
	_stage = "mode"
	_enter_stage("mode", _mode_options(), _mode_index, -1)


func _mode_options() -> Array:
	var out := ["run", "arcade", "zen"]
	if not Session.demo:
		out.append("versus")
	out.append_array(["upgrades", "records", "collection"])
	if _gallery_open():
		out.append("gallery")
	return out


func _refresh_dots() -> void:
	for c in _dots.get_children():
		c.queue_free()
	for i in _options.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(10, 4) if i == _index else Vector2(4, 4)
		d.color = Color(MenuCard.THEMES[_options[i]]["color"]) if i == _index else Color(Palette.CREAM, 0.45)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dots.add_child(d)
	var w := _options.size() * 9 + 6
	_dots.position = Vector2(320 - w / 2.0, CARD_Y + MenuCard.SIZE.y + 6)


func _activate() -> void:
	if _busy:
		return
	var kind: String = _options[_index]
	if _stage == "mode" and kind in PLAY_MODES:
		# primero se elige la modalidad de cartas
		_mode = kind
		_mode_index = _index
		_enter_stage("style", CardStyle.ALL, CardStyle.ALL.find(Session.chosen_style()))
		return
	if _stage == "style":
		Session.set_chosen_style(kind)
		if _mode == "arcade":
			var sizes: Array = Session.ARCADE_SIZES.keys()
			_enter_stage("size", sizes.map(func(z): return "size_" + z), sizes.find(Session.arcade_size()))
			return
		kind = _mode
	elif _stage == "size":
		Session.settings["arcade_size"] = kind.trim_prefix("size_")
		Session.save_settings()
		kind = "arcade"
	match kind:
		"run": Session.setup_run()
		"arcade": Session.start_arcade()
		"zen": Session.start_zen()
		"versus": Scenes.go("res://scenes/versus/lobby.tscn")
		"records": Scenes.go("res://scenes/records/records.tscn")
		"upgrades": Scenes.go("res://scenes/meta/upgrades.tscn")
		"collection": Scenes.go("res://scenes/collection/collection.tscn")
		"gallery": Scenes.go("res://scenes/dev/art_gallery.tscn")


## El mando: izquierda y derecha sobre el carrusel cambian de opción.
func gamepad_dir(dir: Vector2, hovered: Control) -> bool:
	if dir.y != 0.0 or dir.x == 0.0:
		return false
	if hovered == _card or hovered == null:
		step(int(dir.x))
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		step(-1)
	elif event.is_action_pressed("ui_right"):
		step(1)
	elif event.is_action_pressed("ui_accept"):
		_activate()
	elif event.is_action_pressed("ui_cancel") and _stage != "mode":
		go_back()
		get_viewport().set_input_as_handled()


# --- Minijuego: arrastra las cartas del fondo y empareja las del mismo valor ----------

## Segundos que tienes entre pareja y pareja para seguir el combo.
const COMBO_WINDOW := 4.0
const VALUES := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["H", "S", "D", "C"]

var _drag: CardView = null
var _grab := Vector2.ZERO        # punto de la carta por el que la cogiste
var _vel := Vector2.ZERO         # velocidad suavizada del arrastre (px/s)
var _last_pos := Vector2.ZERO
var _pointer := Vector2.ZERO     # puntero en coordenadas de Decor
const ComboImpact := preload("res://src/ui/combo_impact.gd")
var _impact := ComboImpact.new()
var _combo := 0
var _combo_left := 0.0           # tiempo que le queda al combo


func _spawn_floaters() -> void:
	for i in 3:
		_spawn_pair(false)


## Dos cartas del mismo valor, una a cada lado del menú (o al azar).
func _spawn_pair(animate: bool) -> void:
	var used := {}
	for c in _floaters:
		used[c.value] = true
	var free := VALUES.filter(func(v): return not used.has(v))
	var value: String = free[randi() % free.size()]
	var suits := SUITS.duplicate()
	suits.shuffle()
	var left_first := randf() < 0.5
	for k in 2:
		var left := (k == 0) == left_first
		var spot := Vector2(randf_range(8, 96) if left else randf_range(496, 584), randf_range(110, 262))
		var c := CardView.new()
		c.suit = suits[k]
		c.value = value
		c.rotation = deg_to_rad(randf_range(-14, 14))
		c.tilt_enabled = false
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_meta("base", spot)
		c.set_meta("phase", randf() * TAU)
		c.set_meta("depth", randf_range(7.0, 13.0))
		c.set_meta("rest", c.rotation)
		_decor.add_child(c)
		_floaters.append(c)
		if animate:
			# entra desde fuera de la pantalla
			c.set_meta("base", Vector2(-70.0 if left else 710.0, spot.y))
			var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_method(func(v: Vector2): c.set_meta("base", v), c.get_meta("base"), spot, 0.6).set_delay(0.1 * k)


func _card_at(p: Vector2) -> CardView:
	for i in range(_floaters.size() - 1, -1, -1):
		var c := _floaters[i]
		if Rect2(c.position, CardView.view_size()).grow(4).has_point(p):
			return c
	return null


## Coger una carta. Se mira en _input porque el menú (Control a pantalla
## completa) se quedaría el clic; los botones del panel tienen prioridad.
func _try_grab(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _drag == null:
		var p: Vector2 = _decor.make_input_local(event).position
		var c := _card_at(p)
		if c == null or _over_ui(event.position):
			return
		_drag = c
		_grab = p - c.position
		_last_pos = p
		_pointer = p
		_vel = Vector2.ZERO
		c.z_index = 50
		_decor.move_child(c, -1)
		_floaters.erase(c)
		_floaters.append(c)
		c.scale = Vector2(1.12, 1.12)
		Audio.ui("hover")
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _drag == null:
		_try_grab(event)
		return
	if event is InputEventMouseMotion:
		_pointer = _decor.make_input_local(event).position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_drop()
		get_viewport().set_input_as_handled()


func _drop() -> void:
	var c := _drag
	_drag = null
	c.z_index = 0
	c.scale = Vector2.ONE
	var center := c.position + CardView.view_size() / 2
	# deja la carta donde la sueltas (dentro de la pantalla)
	var pos := c.position.clamp(Vector2(4, 4), Vector2(640, 360) - CardView.view_size() - Vector2(4, 4))
	c.set_meta("base", pos)
	c.set_meta("rest", clampf(c.rotation, -0.3, 0.3))
	var target: CardView = null
	for o in _floaters:
		if o != c and (o.position + CardView.view_size() / 2).distance_to(center) < 34.0:
			target = o
			break
	if target == null:
		return
	if target.value == c.value:
		_match(c, target)
	else:
		# no es pareja: se acaba el combo
		_combo = 0
		_impact.reset()
		_combo_left = 0.0
		Audio.play_sfx("scratch", -8.0)
		var tw := create_tween()
		for k in 4:
			tw.tween_property(c, "rotation", c.rotation + (0.15 if k % 2 == 0 else -0.15), 0.05)
		tw.tween_property(c, "rotation", c.get_meta("rest"), 0.05)


func _match(a: CardView, b: CardView) -> void:
	_combo = _combo + 1 if _combo_left > 0.0 else 1
	_combo_left = COMBO_WINDOW
	var mid := (a.position + b.position) / 2 + CardView.view_size() / 2
	_floaters.erase(a)
	_floaters.erase(b)
	a.matched = true
	b.matched = true
	UI.burst(self, mid)
	Audio.play_sfx("match", -4.0, 1.0 + 0.03 * mini(_combo, 12))
	_impact.hit(_combo, mid, GameEngine.combo_name(_combo) + "!" if _combo >= 2 else "")
	Progress.record_max("menu_combo", _combo)
	for c: CardView in [a, b]:
		c.z_index = 40
		var tw := c.create_tween().set_parallel()
		tw.tween_property(c, "position", mid - CardView.view_size() / 2, 0.18).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(c, "scale", Vector2(1.3, 1.3), 0.18)
		tw.chain().tween_property(c, "scale", Vector2.ZERO, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(c.queue_free)
	get_tree().create_timer(0.5).timeout.connect(_spawn_pair.bind(true))


func _process(delta: float) -> void:
	_t += delta
	if _combo_left > 0.0:
		_combo_left -= delta
		if _combo_left <= 0.0:
			_combo = 0
			_impact.reset()
	if _drag:
		var p := _pointer
		var v := (p - _last_pos) / maxf(delta, 0.001)
		_last_pos = p
		_vel = _vel.lerp(v, minf(1.0, delta * 14.0))
		_drag.position = p - _grab
		# se ladea hacia donde la mueves, más cuanto más rápido
		var lean := clampf(_vel.x * 0.0018, -0.7, 0.7)
		_drag.rotation = lerpf(_drag.rotation, lean, minf(1.0, delta * 12.0))
	for c in _floaters:
		if c == _drag:
			continue
		var base: Vector2 = c.get_meta("base")
		var ph: float = c.get_meta("phase")
		c.rotation = lerpf(c.rotation, c.get_meta("rest"), minf(1.0, delta * 6.0))
		c.position = (base + Vector2(0, sin(_t * 1.3 + ph) * 4)).round() + Parallax.offset(c.get_meta("depth"))


