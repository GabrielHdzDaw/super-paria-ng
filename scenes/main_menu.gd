extends Control
## Menú principal: logo y botones a la izquierda, y a la derecha una imagen
## grande del modo señalado con su nombre y una frase. Al pasar por cada botón
## cambian la imagen y el fondo; en pantallas táctiles el primer toque lo
## enseña y el segundo (o JUGAR) entra. Las cartas que asoman detrás de la
## imagen se pueden arrastrar y emparejar (minijuego, logro JUGGLER).

## Fondo de cada opción: [estilo de niebla, paleta].
const LOOKS := {
	"run": [4, "sunset"], "arcade": [2, "neon"], "zen": [0, "lagoon"],
	"versus": [1, "cherry"], "records": [5, "royal"], "upgrades": [3, "ocean"], "collection": [3, "grape"],
	"gallery": [1, "vapor"], "combat": [4, "cherry"],
}
const PLAY_MODES := ["run", "combat", "arcade", "zen", "versus"]

const LEFT := 12.0                 # columna de botones
const BUTTON_W := 236.0
const COLUMN_W := 288.0            # la fila de botones pequeños la ocupa entera
const COLUMN_RIGHT := 306.0
const BUTTONS_TOP := 146.0
const BUTTONS_BOTTOM := 344.0
const PICTURE_POS := Vector2(338, 42)
## El logo dibuja sus letras centradas en un control de 640: se corre para que
## caigan sobre los botones (ocupan 289 x 138).
const LOGO_POS := Vector2(-168, 2)
## Al cambiar de paso, lo que tardan los botones en volver a responder.
const STAGE_TIME := 0.25

## Última opción elegida, para volver al menú en el mismo sitio.
static var _last_mode := "run"

var _bg: MistBackground
var _behind: Control               # cartas sin tocar, detrás de la imagen
var _decor: Control                # cartas ya movidas, por delante
var _ui: Control
var _picture: ModePicture
var _title: Label
var _desc: Label
var _go: Button                    # JUGAR, solo en pantallas táctiles
var _column: Control
var _buttons: Array[ModeButton] = []
## Botones por filas, para moverse con el teclado.
var _rows: Array[Array] = []
var _selected := ""
## Pasos del menú: "mode" (modos y pantallas), "style" (CLASICA o ILUSTRADA
## tras elegir un modo de juego) y "size" (tamaño de mesa de Arcade).
var _stage := "mode"
## Modo de juego elegido en el primer paso.
var _mode := ""
var _busy := false
var _t := 0.0
var _floaters: Array[CardView] = []


func _ready() -> void:
	Session.restore_interrupted_board()
	Session.use_chosen_style()
	Audio.play_music("menu")
	_bg = MistBackground.new()
	add_child(_bg)
	_behind = _layer(self)
	_picture = ModePicture.new()
	_picture.position = PICTURE_POS
	_picture.pressed.connect(_activate)
	add_child(_picture)
	Parallax.register(_picture, 2.0)
	_decor = _layer(self)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact.mount(self, _ui, 0.8)
	add_child(_impact)
	Parallax.register(_ui, 3.0)

	var logo := Logos.make_random()
	logo.position = LOGO_POS
	_ui.add_child(logo)
	_column = _layer(_ui)

	# nombre y frase del modo, debajo de la imagen
	_title = UI.title("", 40, Palette.CREAM, 8)
	_title.position = Vector2(PICTURE_POS.x, PICTURE_POS.y + ModePicture.SIZE.y + 6)
	_ui.add_child(_title)
	_desc = UI.text("")
	_desc.add_theme_color_override("font_outline_color", Palette.INK)
	_desc.add_theme_constant_override("outline_size", 4)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.position = _title.position + Vector2(0, 44)
	_desc.size = Vector2(ModePicture.SIZE.x - 60, 40)
	_ui.add_child(_desc)
	_go = UI.button("JUGAR", _activate)
	_go.size = Vector2(84, 28)
	_go.position = PICTURE_POS + ModePicture.SIZE + Vector2(-_go.size.x, 14)
	_go.visible = Session.mobile
	_ui.add_child(_go)

	# esquina: opciones y salir
	var gear := IconButton.new("gear")
	gear.position = Vector2(640 - 34 if Session.mobile else 640 - 64, 360 - 34)
	gear.pressed.connect(func(): Scenes.go("res://scenes/options/options.tscn"))
	_ui.add_child(gear)
	var quit := IconButton.new("exit")
	quit.position = Vector2(640 - 34, 360 - 34)
	quit.pressed.connect(get_tree().quit)
	quit.visible = not Session.mobile  # en Android se sale con el botón atrás
	_ui.add_child(quit)
	if Session.demo:
		var d := UI.text("DEMO", Palette.STONE)
		d.position = Vector2(PICTURE_POS.x, 342)
		_ui.add_child(d)

	var first := _last_mode
	if first == "run" and Session.has_run():
		first = "continue"
	_enter_stage("mode", first, false)
	_spawn_floaters()
	Progress.achieved.connect(func(id: String):
		if id == "JUGGLER" and is_inside_tree() and _stage == "mode" and _gallery_open() and not _button("gallery"):
			_build_buttons(false)
			_mark())


func _layer(parent: Node) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


func _gallery_open() -> bool:
	return (OS.is_debug_build() or Progress.achievements.has("JUGGLER")) and not Session.demo


func _over_ui(p: Vector2) -> bool:
	for c: Node in _ui.get_children() + _buttons:
		if c is BaseButton and c.visible and (c as Control).get_global_rect().has_point(p):
			return true
	return false


# --- Botones --------------------------------------------------------------------

## Opciones del paso actual: [filas grandes, fila de abajo con las pequeñas].
func _stage_options() -> Array:
	match _stage:
		"style":
			return [CardStyle.ALL, ["back"]]
		"size":
			return [Session.ARCADE_SIZES.keys().map(func(z): return "size_" + z), ["back"]]
	var big := ["run", "combat", "arcade", "zen"]
	if not Session.demo:
		big.append("versus")
	if Session.has_run():
		big.push_front("continue")
	var little := ["upgrades", "records", "collection"]
	if _gallery_open():
		little.append("gallery")
	return [big, little]


func _build_buttons(animate: bool) -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	_rows.clear()
	var opts := _stage_options()
	var big: Array = opts[0]
	var little: Array = opts[1]
	# las filas se reparten el alto que deja el logo
	var room := BUTTONS_BOTTOM - ModeButton.SMALL_HEIGHT - BUTTONS_TOP
	var step := minf(38.0, floorf(room / big.size()))
	var y := BUTTONS_TOP
	for kind: String in big:
		var b := _add_button(kind, Rect2(LEFT, y, BUTTON_W, minf(ModeButton.HEIGHT, step - 4)), false)
		_rows.append([b])
		y += step
	var gap := 5.0
	var row := []
	for kind: String in little:
		row.append(_add_button(kind, Rect2(LEFT, y + 2, 110, ModeButton.SMALL_HEIGHT), true))
	var width := func(sum: float, b: ModeButton) -> float: return sum + b.text_width()
	var text_w: float = row.reduce(width, 0.0)
	if text_w + (gap + 6.0) * row.size() > COLUMN_W:
		row.map(func(b: ModeButton): b.shrink_text())
		text_w = row.reduce(width, 0.0)
	if row.size() > 1:
		# cada uno según lo largo de su nombre, hasta ocupar toda la columna
		var pad := (COLUMN_W - gap * (row.size() - 1) - text_w) / row.size()
		var x := LEFT
		for b: ModeButton in row:
			var w := floorf(b.text_width() + pad)
			b.place(Rect2(x, b.position.y, w, b.size.y))
			x += w + gap
	_rows.append(row)
	if not animate:
		return
	for i in _buttons.size():
		var b := _buttons[i]
		var home := b.position.x
		b.position.x = home - 60.0
		b.modulate.a = 0.0
		var tw := b.create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "position:x", home, STAGE_TIME).set_delay(0.03 * i)
		tw.tween_property(b, "modulate:a", 1.0, STAGE_TIME * 0.7).set_delay(0.03 * i)


func _add_button(kind: String, r: Rect2, little: bool) -> ModeButton:
	var back := kind == "back"
	var th: Dictionary = {"title": "VOLVER", "color": "#fff3d9"} if back else ModePicture.THEMES[kind]
	var b := ModeButton.new(kind, th["title"], Color(th["color"]), little)
	b.place(r)
	if back:
		b.set_meta("sfx", "back")
		b.mouse_entered.connect(func(): b.chosen = true)
		b.mouse_exited.connect(func(): b.chosen = false)
		b.pressed.connect(go_back)
	else:
		if not Session.mobile:
			b.mouse_entered.connect(_select.bind(kind))
		b.pressed.connect(_press.bind(kind))
	_column.add_child(b)
	_buttons.append(b)
	return b


func _button(kind: String) -> ModeButton:
	for b in _buttons:
		if b.kind == kind:
			return b
	return null


## Con ratón o mando el botón ya está señalado al pulsarlo. Con el dedo, el
## primer toque lo señala y el segundo entra.
func _press(kind: String) -> void:
	if _busy:
		return
	if Session.mobile and _selected != kind:
		_select(kind)
		return
	_select(kind)
	_activate()


## Señala una opción: cambia la imagen, el fondo y el texto.
func _select(kind: String, animate := true) -> void:
	if _selected == kind:
		return
	_selected = kind
	_mark()
	var th: Dictionary = ModePicture.THEMES[kind]
	_picture.show_kind(kind, animate)
	var look: Array = LOOKS["run" if kind == "continue" else kind] if _stage == "mode" else LOOKS[_mode]
	_bg.show_look(look[0], look[1], 0.45 if animate else 0.0)
	_title.text = th["title"]
	_title.label_settings.font_color = Color(th["color"]).lightened(0.25)
	_desc.text = _describe(kind)
	if _stage == "mode":
		_last_mode = "run" if kind == "continue" else kind
	if _stage == "style" and Session.active_style != kind:
		# las cartas del fondo enseñan la modalidad que tienes delante
		Session.active_style = kind
		_respawn_floaters()


func _mark() -> void:
	for b in _buttons:
		b.chosen = b.kind == _selected
		if b.chosen:
			b.add_to_group("gamepad_first")
		elif b.is_in_group("gamepad_first"):
			b.remove_from_group("gamepad_first")


func _describe(kind: String) -> String:
	if kind == "continue":
		return tr(Districts.name_of(Session.run.ante)) + "  ·  " + tr("%d PTS") % GameUnits.amount(Session.run.score)
	if kind.begins_with("size_"):
		return tr("%d SEGUNDOS") % int(Session.ARCADE_SIZES[kind.trim_prefix("size_")])
	if _stage == "style" and _mode == "combat":
		return "EL PALO DICE QUÉ HACE CADA CARTA Y EL NÚMERO, CUÁNTO." if kind == CardStyle.CLASSIC else "EL COLOR DICE QUÉ HACE CADA CARTA Y EL NÚMERO, CUÁNTO."
	return ModePicture.THEMES[kind]["desc"]


## Cambia de paso: los botones nuevos entran desde la izquierda.
func _enter_stage(stage: String, choice: String, animate := true) -> void:
	_stage = stage
	_selected = ""
	_build_buttons(animate)
	_select(choice if _button(choice) else _buttons[0].kind, animate)
	_go.text = "ENTRAR" if stage == "mode" else ("ELEGIR" if stage == "style" and _mode == "arcade" else "JUGAR")
	if animate:
		_busy = true
		get_tree().create_timer(STAGE_TIME).timeout.connect(func(): _busy = false)


## Clic derecho, Esc o VOLVER: un paso atrás.
func go_back() -> void:
	if _busy or _stage == "mode":
		return
	if _stage == "size":
		_enter_stage("style", Session.chosen_style())
		return
	Session.use_chosen_style()
	_respawn_floaters()
	_enter_stage("mode", _mode)


func _activate() -> void:
	if _busy:
		return
	var kind := _selected
	if _stage == "mode" and kind in PLAY_MODES:
		# primero se elige la modalidad de cartas
		_mode = kind
		_enter_stage("style", Session.chosen_style())
		return
	if _stage == "style":
		Session.set_chosen_style(kind)
		if _mode == "arcade":
			_enter_stage("size", "size_" + Session.arcade_size())
			return
		kind = _mode
	elif _stage == "size":
		Session.settings["arcade_size"] = kind.trim_prefix("size_")
		Session.save_settings()
		kind = "arcade"
	match kind:
		"continue": Session.continue_run()
		"run": Session.setup_run()
		"combat": Session.setup_combat()
		"arcade": Session.start_arcade()
		"zen": Session.start_zen()
		"versus": Scenes.go("res://scenes/versus/lobby.tscn")
		"records": Scenes.go("res://scenes/records/records.tscn")
		"upgrades": Scenes.go("res://scenes/meta/upgrades.tscn")
		"collection": Scenes.go("res://scenes/collection/collection.tscn")
		"gallery": Scenes.go("res://scenes/dev/art_gallery.tscn")


## Teclado: arriba y abajo cambian de fila; izquierda y derecha, dentro de ella.
func _move(dir: Vector2i) -> void:
	if _busy:
		return
	var row := 0
	var col := 0
	for r in _rows.size():
		for c in _rows[r].size():
			if _rows[r][c].kind == _selected:
				row = r
				col = c
	if dir.y != 0:
		row = posmod(row + dir.y, _rows.size())
		if _rows[row][0].kind == "back":  # VOLVER no tiene imagen: es Esc
			row = posmod(row + dir.y, _rows.size())
		col = 0
	else:
		col = posmod(col + dir.x, _rows[row].size())
	if _rows[row][col].kind != _selected:
		Audio.ui("hover")
		_select(_rows[row][col].kind)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		_move(Vector2i.UP)
	elif event.is_action_pressed("ui_down"):
		_move(Vector2i.DOWN)
	elif event.is_action_pressed("ui_left"):
		_move(Vector2i.LEFT)
	elif event.is_action_pressed("ui_right"):
		_move(Vector2i.RIGHT)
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


## Centros donde asoma una carta por detrás de la imagen (arriba y a los lados).
const SPOTS := [Vector2(372, 28), Vector2(436, 24), Vector2(504, 26), Vector2(572, 28),
	Vector2(328, 92), Vector2(326, 178), Vector2(622, 104), Vector2(620, 186)]


func _respawn_floaters() -> void:
	_drag = null
	for c in _floaters:
		c.queue_free()
	_floaters.clear()
	_spawn_floaters()


func _spawn_floaters() -> void:
	for i in 3:
		_spawn_pair(false)


## Dos cartas del mismo valor, en dos huecos libres alrededor de la imagen.
func _spawn_pair(animate: bool) -> void:
	var used := {}
	for c in _floaters:
		used[c.value] = true
	var free := VALUES.filter(func(v): return not used.has(v))
	var value: String = free[randi() % free.size()]
	var suits := SUITS.duplicate()
	suits.shuffle()
	var spots := range(SPOTS.size()).filter(func(i): return not _floaters.any(func(c): return c.get_meta("spot") == i))
	spots.shuffle()
	for k in 2:
		var at: Vector2 = SPOTS[spots[k]]
		var spot := at - CardView.view_size() / 2 + Vector2(randf_range(-6, 6), randf_range(-3, 3))
		var c := CardView.new()
		c.suit = suits[k]
		c.value = value
		c.rotation = deg_to_rad(randf_range(-14, 14))
		c.tilt_enabled = false
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_meta("spot", spots[k])
		c.set_meta("base", spot)
		c.set_meta("phase", randf() * TAU)
		c.set_meta("depth", randf_range(5.0, 9.0))
		c.set_meta("rest", c.rotation)
		_behind.add_child(c)
		_floaters.append(c)
		if animate:
			# sale de detrás de la imagen
			c.set_meta("base", _picture.position + ModePicture.SIZE / 2 - CardView.view_size() / 2)
			var tw := c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_method(func(v: Vector2): c.set_meta("base", v), c.get_meta("base"), spot, 0.6).set_delay(0.1 * k)


func _card_at(p: Vector2) -> CardView:
	var covered := Rect2(_picture.position, ModePicture.SIZE).grow(4).has_point(p)
	for i in range(_floaters.size() - 1, -1, -1):
		var c := _floaters[i]
		if covered and c.get_parent() == _behind:
			continue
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
		c.set_meta("spot", -1)
		c.reparent(_decor, false)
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
	# deja la carta donde la sueltas (dentro de la pantalla y fuera de los botones)
	var pos := c.position.clamp(Vector2(COLUMN_RIGHT, 4), Vector2(640, 360) - CardView.view_size() - Vector2(4, 4))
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


