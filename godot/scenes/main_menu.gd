extends Control
## Menú principal (placeholder estilizado del paso 1).

@onready var _decor: Control = $Decor
@onready var _title: Control = $Center/Title

var _t := 0.0
var _floaters: Array[CardView] = []


func _ready() -> void:
	Audio.play_music("menu")
	# el fondo del menú cambia de forma y color cada 5 s
	($Background as BattleBackground).cycle(5.0)
	var b := $Center/Panel/Buttons
	b.get_node("Arcade").pressed.connect(Session.start_arcade)
	b.get_node("Run").pressed.connect(Session.setup_run)
	b.get_node("Zen").pressed.connect(Session.start_zen)
	b.get_node("Options").pressed.connect(func(): Scenes.go("res://scenes/options/options.tscn"))
	if not Session.demo:
		var vs := Button.new()
		vs.text = tr("VERSUS")
		vs.pressed.connect(func(): Scenes.go("res://scenes/versus/lobby.tscn"))
		b.add_child(vs)
		b.move_child(vs, b.get_node("Zen").get_index() + 1)
	var coll := Button.new()
	coll.text = tr("COLECCION")
	coll.pressed.connect(func(): Scenes.go("res://scenes/collection/collection.tscn"))
	b.add_child(coll)
	b.move_child(coll, b.get_node("Options").get_index())
	if Session.has_run():
		var cont := Button.new()
		cont.text = tr("CONTINUAR RUN")
		cont.pressed.connect(Session.continue_run)
		b.add_child(cont)
		b.move_child(cont, 0)
	b.get_node("Gallery").pressed.connect(func(): Scenes.go("res://scenes/dev/art_gallery.tscn"))
	b.get_node("Quit").pressed.connect(get_tree().quit)
	# en Android se sale con el botón atrás
	b.get_node("Quit").visible = not Session.mobile
	_spawn_floaters()
	Parallax.register($Center, 3.0)
	Parallax.register($Version, 1.0)
	if Session.records["arcade"] > 0 or Session.records["run"] > 0:
		$Version.text = tr("RECORD ARCADE %d  ·  RUN %d") % [Session.records["arcade"], Session.records["run"]]
	if Session.demo:
		$Version.text = "DEMO  ·  " + $Version.text
	# la galería de arte se desbloquea con el logro del minijuego del menú
	b.get_node("Gallery").visible = _gallery_open()
	Progress.achieved.connect(func(id: String):
		if id == "JUGGLER" and is_inside_tree():
			b.get_node("Gallery").visible = _gallery_open()
			UI.pop_in(b.get_node("Gallery")))
	b.get_node("Arcade").grab_focus()


func _gallery_open() -> bool:
	return (OS.is_debug_build() or Progress.achievements.has("JUGGLER")) and not Session.demo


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
		var spot := Vector2(randf_range(14, 150) if left else randf_range(478, 578), randf_range(28, 270))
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
		if Rect2(c.position, CardView.SIZE).grow(4).has_point(p):
			return c
	return null


## Coger una carta. Se mira en _input porque el menú (Control a pantalla
## completa) se quedaría el clic; los botones del panel tienen prioridad.
func _try_grab(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _drag == null:
		var p: Vector2 = _decor.make_input_local(event).position
		var c := _card_at(p)
		if c == null or $Center/Panel.get_global_rect().has_point(event.position):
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
	var center := c.position + CardView.SIZE / 2
	# deja la carta donde la sueltas (dentro de la pantalla)
	var pos := c.position.clamp(Vector2(4, 4), Vector2(640, 360) - CardView.SIZE - Vector2(4, 4))
	c.set_meta("base", pos)
	c.set_meta("rest", clampf(c.rotation, -0.3, 0.3))
	var target: CardView = null
	for o in _floaters:
		if o != c and (o.position + CardView.SIZE / 2).distance_to(center) < 34.0:
			target = o
			break
	if target == null:
		return
	if target.value == c.value:
		_match(c, target)
	else:
		# no es pareja: se acaba el combo
		_combo = 0
		_combo_left = 0.0
		Audio.play_sfx("scratch", -8.0)
		var tw := create_tween()
		for k in 4:
			tw.tween_property(c, "rotation", c.rotation + (0.15 if k % 2 == 0 else -0.15), 0.05)
		tw.tween_property(c, "rotation", c.get_meta("rest"), 0.05)


func _match(a: CardView, b: CardView) -> void:
	_combo = _combo + 1 if _combo_left > 0.0 else 1
	_combo_left = COMBO_WINDOW
	var mid := (a.position + b.position) / 2 + CardView.SIZE / 2
	_floaters.erase(a)
	_floaters.erase(b)
	a.matched = true
	b.matched = true
	UI.burst(self, mid)
	Audio.play_sfx("match", -4.0, 1.0 + 0.03 * mini(_combo, 12))
	Platform.buzz(20)
	if _combo >= 2:
		var lvl := mini(_combo, 8)
		Audio.play_combo_voice(lvl)
		ComboText.spawn(self, lvl, GameEngine.combo_name(_combo) + "!", mid)
	Progress.record_max("menu_combo", _combo)
	for c: CardView in [a, b]:
		c.z_index = 40
		var tw := c.create_tween().set_parallel()
		tw.tween_property(c, "position", mid - CardView.SIZE / 2, 0.18).set_trans(Tween.TRANS_QUAD)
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
