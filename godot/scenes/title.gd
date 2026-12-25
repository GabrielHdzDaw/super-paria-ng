extends Control
## Pantalla de título, después de la intro del estudio: primeros planos del
## logo con la cámara en movimiento (tres pasadas al azar), el logo cae con un estallido, la pantalla se queda en blanco y al aclararse
## aparece el título con un fondo al azar y "PULSA START".
## Pulsar durante la secuencia salta al estallido; después, lleva al menú.

const NEXT := "res://scenes/main_menu.tscn"
const START_DELAY := 0.45   # la cortinilla todavía se está abriendo
## Cuánto dura cada pasada de la cámara por el logo, cada vez más corta.
const SHOT_TIMES := [1.25, 1.05, 0.85]
const FALL := 0.42          # lo que tarda en caer
const HUSH := 0.22          # pausa a oscuras antes de caer
const WHITE_HOLD := 0.18
const WHITE_FADE := 1.9
const LOGO_AT := Vector2(320, 150)
const BAR := 30.0           # franjas de cine en los planos
const BLINK := 1.1
const COLORS := [Palette.GOLD, Palette.MAGENTA, Palette.CYAN, Palette.ORANGE, Palette.MINT, Palette.RED,
	Palette.ORCHID, Palette.INK]

enum { SHOW, FALLING, TITLE }

var _stage := SHOW
var _t := -START_DELAY
var _shot := -1
## Pasadas: [segundos, desde, hasta, zoom inicial, zoom final]. Los puntos son
## fracciones del logo; el zoom, sobre big.png (4 veces el tamaño del menú).
var _shots: Array = []
var _big: Texture2D
var _bg: Control
var _logo := TextureRect.new()
var _white := ColorRect.new()
var _cine := Control.new()   # planos y caída: tapa todo lo demás
var _fx := Control.new()     # partículas y ondas, por encima del blanco
var _start: Label
var _bits: Array[Dictionary] = []
var _burst := -1.0           # segundos desde el estallido
var _leaving := false


func _ready() -> void:
	Cursor.visible = false
	var design := Logos.queue_design()
	_shots = _random_shots()
	_big = load("%s%s/big.png" % [Logos.ART, design])

	_bg = _random_background()
	add_child(_bg)

	_logo.texture = load("%s%s/title.png" % [Logos.ART, design])
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo.size = _logo.texture.get_size()
	_logo.pivot_offset = (_logo.size / 2).floor()
	_logo.position = LOGO_AT - _logo.pivot_offset
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)

	_start = UI.text("PULSA START", Palette.CREAM, 24)
	_start.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_start.add_theme_constant_override("outline_size", 6)
	_start.add_theme_color_override("font_outline_color", Palette.INK)
	_start.position = Vector2(0, 306)
	_start.size = Vector2(640, 32)
	_start.visible = false
	add_child(_start)

	for c: Control in [_white, _cine, _fx]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.size = Scenes.SIZE
		add_child(c)
	_white.color = Color.TRANSPARENT
	_cine.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cine.draw.connect(_draw_cine)
	_fx.draw.connect(_draw_fx)
	_cover()
	get_viewport().size_changed.connect(_cover, CONNECT_DEFERRED)
	_cover.call_deferred()


func _exit_tree() -> void:
	Cursor.visible = true


## Uno de los fondos del juego, con estilo y paleta al azar.
func _random_background() -> Control:
	if randf() < 0.5:
		return BattleBackground.new("menu")
	var mist := MistBackground.new()
	mist.show_look(randi() % 6, BattleBackground.PALETTES.keys().pick_random(), 0.0)
	return mist


## Lo que ve la cámara puede ser más grande que 640x360 (móviles y tablets).
func _visible_area() -> Rect2:
	var vis := get_viewport_rect().size
	var off := ((vis - Scenes.SIZE) / 2).round()
	return Rect2(-off, vis)


func _cover() -> void:
	var r := _visible_area()
	if _bg is MistBackground:
		_bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_bg.position = r.position
		_bg.size = r.size
	# de sobra, para que el temblor no enseñe el borde
	_white.position = r.position - Vector2(20, 20)
	_white.size = r.size + Vector2(40, 40)


func _process(delta: float) -> void:
	# un tirón al cargar no se come la secuencia
	delta = minf(delta, 1.0 / 20.0)
	_t += delta
	match _stage:
		SHOW:
			_run_shots()
			_cine.queue_redraw()
		FALLING:
			if _t >= FALL:
				_impact()
			_cine.queue_redraw()
		TITLE:
			_logo.position = (LOGO_AT - _logo.pivot_offset + Vector2(0, sin(_t * 1.6) * 3.0)).round()
			if not _leaving:
				_start.visible = _t > WHITE_HOLD + WHITE_FADE * 0.75 and fmod(_t, BLINK) < BLINK * 0.65
	if _burst >= 0.0:
		_burst += delta
		_move_bits(delta)
		_fx.queue_redraw()


# --- planos -----------------------------------------------------------------------

## Tres pasadas en direcciones al azar, pero bien distintas entre sí, cada una
## por una zona del logo. El zoom se acerca o se aleja.
func _random_shots() -> Array:
	var out := []
	var size := Vector2(1100, 550)  # tamaño aproximado de big.png
	var zones := [0.28, 0.5, 0.72]
	zones.shuffle()
	var ang := randf() * TAU
	for i in SHOT_TIMES.size():
		var dir := Vector2.from_angle(ang)
		var mid := Vector2(zones[i], randf_range(0.4, 0.62))
		# a lo ancho hay más logo que recorrer que a lo alto
		var half := dir * lerpf(150.0, 270.0, absf(dir.x)) / size
		var from := (mid - half).clamp(Vector2(0.1, 0.15), Vector2(0.9, 0.88))
		var to := (mid + half).clamp(Vector2(0.1, 0.15), Vector2(0.9, 0.88))
		var near := randf_range(1.7, 2.1)
		var far := randf_range(1.15, 1.4)
		out.append([SHOT_TIMES[i], from, to, far, near] if randf() < 0.5 else [SHOT_TIMES[i], from, to, near, far])
		# la siguiente gira entre 60 y 120 grados, a un lado o al otro
		ang += randf_range(PI / 3, TAU / 3) * (1 if randf() < 0.5 else -1)
	return out


func _run_shots() -> void:
	var left := _t
	for i in _shots.size():
		if left < _shots[i][0]:
			if i != _shot and left >= 0.0:
				_shot = i
				Audio.play_sfx("woosh", -9.0, 0.85 + i * 0.08)
			return
		left -= _shots[i][0]
	_shot = _shots.size()
	if left >= HUSH:
		_stage = FALLING
		_t = 0.0
		Audio.play_sfx("woosh", -2.0, 0.55)


func _draw_cine() -> void:
	var area := _visible_area().grow(20)
	if _stage == TITLE:
		return
	_cine.draw_rect(area, Palette.INK)
	var size := _big.get_size()
	if _stage == FALLING:
		# viene de encima de la cámara: enorme y cada vez más deprisa
		var k := pow(clampf(_t / FALL, 0.0, 1.0), 2.6)
		var z := lerpf(3.4, 0.5, k)
		_cine.draw_set_transform(LOGO_AT.lerp(Vector2(320, 130), 1.0 - k).round(), lerpf(-0.22, 0.0, k), Vector2(z, z))
		_cine.draw_texture(_big, -size / 2, Color(1, 1, 1, clampf(_t / 0.1, 0.0, 1.0)))
		_cine.draw_set_transform(Vector2.ZERO)
		return
	if _shot >= _shots.size():
		return
	var i := maxi(_shot, 0)
	var s: Array = _shots[i]
	var before := 0.0
	for j in i:
		before += _shots[j][0]
	var u := clampf((_t - before) / s[0], 0.0, 1.0)
	var a: Vector2 = s[1] * size
	var b: Vector2 = s[2] * size
	_speed_lines(area, (b - a).normalized(), i)
	# arranca rápido y no llega a pararse: el corte llega en movimiento
	var e := lerpf(u, 1.0 - pow(1.0 - u, 2.0), 0.55)
	var zoom := lerpf(s[3], s[4], e)
	_cine.draw_set_transform((Vector2(320, 180) - a.lerp(b, e) * zoom).round(), 0.0, Vector2(zoom, zoom))
	_cine.draw_texture(_big, Vector2.ZERO)
	_cine.draw_set_transform(Vector2.ZERO)
	_cine.draw_rect(Rect2(area.position, Vector2(area.size.x, BAR - area.position.y)), Palette.INK)
	_cine.draw_rect(Rect2(area.position.x, 360 - BAR, area.size.x, area.end.y - 360 + BAR), Palette.INK)


## Rayas de velocidad en contra de la cámara, detrás del logo.
func _speed_lines(area: Rect2, dir: Vector2, seed_value: int) -> void:
	var tone: Color = [Palette.PLUM, Palette.NAVY, Palette.MAROON][seed_value % 3]
	_cine.draw_rect(area, tone.lerp(Palette.INK, 0.55))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	var side := dir.orthogonal()
	var reach := area.size.length()
	for i in 46:
		var speed := rng.randf_range(500, 1300)
		var length := rng.randf_range(60, 240)
		var along := reach / 2 - fposmod(rng.randf() * reach + _t * speed, reach + length)
		var at := (Vector2(320, 180) + side * rng.randf_range(-reach, reach) / 2 + dir * along).round()
		_cine.draw_line(at, at + dir * length, tone.lerp(Palette.ORCHID, rng.randf() * 0.4), [2.0, 2.0, 4.0][i % 3])


# --- estallido ----------------------------------------------------------------------

func _impact() -> void:
	_stage = TITLE
	_t = 0.0
	_cine.queue_redraw()
	Cursor.visible = true
	Audio.play_sfx("boom", 0.0)
	Audio.play_sfx("match", -6.0, 0.7)
	Audio.play_music("menu")
	UI.shake(self, 18.0, 1.2)
	if Session.settings.get("vibration", true) and Session.mobile:
		Input.vibrate_handheld(220)
	# con los destellos bajados en Opciones, el "blanco" se va oscureciendo
	_white.color = Palette.NIGHT.lerp(Color.WHITE, Session.fx("flashes"))
	var tw := create_tween()
	tw.tween_interval(WHITE_HOLD)
	tw.tween_property(_white, "color:a", 0.0, WHITE_FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_logo.scale = Vector2(1.12, 1.12)
	create_tween().tween_property(_logo, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_burst = 0.0
	for i in 220:
		var ang := randf() * TAU
		# salen del borde del logo, no del centro
		var from := LOGO_AT + Vector2(cos(ang) * 200.0, sin(ang) * 80.0) * randf_range(0.4, 1.0)
		var card := i % 9 == 0
		_bits.append({"pos": from, "vel": Vector2(cos(ang), sin(ang) * 0.8) * randf_range(90, 520) + Vector2(0, -90),
			"size": 14.0 if card else [4.0, 6.0, 8.0].pick_random(), "card": card,
			"col": COLORS.pick_random(), "rot": randf() * TAU, "spin": randf_range(-9, 9),
			"life": randf_range(0.9, 2.2), "age": 0.0})


func _move_bits(delta: float) -> void:
	for b in _bits:
		b["age"] += delta
		b["vel"] = b["vel"] * pow(0.25, delta) + Vector2(0, 420.0 * delta)
		b["pos"] += b["vel"] * delta
		b["rot"] += b["spin"] * delta
	_bits = _bits.filter(func(b): return b["age"] < b["life"])


func _draw_fx() -> void:
	if _burst < 0.0:
		return
	# picos del estallido: un fotograma de cómic que se abre y se va
	var k := clampf(_burst / 0.45, 0.0, 1.0)
	if k < 1.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 26:
			var ang := (i + rng.randf_range(-0.3, 0.3)) / 26.0 * TAU
			var dir := Vector2(cos(ang), sin(ang))
			var inner := lerpf(60.0, 420.0, k)
			var outer := lerpf(220.0, 620.0, sqrt(k)) * rng.randf_range(0.8, 1.1)
			if outer <= inner:
				continue
			var w := dir.orthogonal() * lerpf(16.0, 2.0, k)
			_fx.draw_colored_polygon([LOGO_AT + dir * inner - w, LOGO_AT + dir * outer, LOGO_AT + dir * inner + w],
				COLORS[i % 4])
	# ondas expansivas
	for i in 3:
		var r := (_burst - i * 0.09) / 0.75
		if r > 0.0 and r < 1.0:
			_fx.draw_arc(LOGO_AT, 40.0 + 460.0 * (1.0 - pow(1.0 - r, 3.0)), 0, TAU, 64,
				Color([Palette.MAGENTA, Palette.GOLD, Palette.CYAN][i], 1.0 - r), lerpf(14.0, 2.0, r))
	for b in _bits:
		# al final encogen en vez de volverse transparentes
		var s: float = ceilf(b["size"] * clampf((b["life"] - b["age"]) / 0.35, 0.0, 1.0))
		_fx.draw_set_transform((b["pos"] as Vector2).round(), b["rot"])
		if b["card"]:
			_fx.draw_rect(Rect2(-s / 2 - 1, -s * 0.7 - 1, s + 2, s * 1.4 + 2), Palette.INK)
			_fx.draw_rect(Rect2(-s / 2, -s * 0.7, s, s * 1.4), Palette.CREAM)
			_fx.draw_rect(Rect2(-s / 6, -s / 6, s / 3, s / 3), Palette.RED)
		else:
			_fx.draw_rect(Rect2(-s / 2, -s / 2, s, s), b["col"])
	_fx.draw_set_transform(Vector2.ZERO)


# --- entrada ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if not pressed or _leaving:
		return
	# el mando manda además un clic: que esa misma pulsación no cuente dos veces
	if _stage != TITLE:
		if _t > 0.0 or _stage == FALLING:
			_impact()
	elif _t > 0.35:
		_leave()
	if event is InputEventMouseButton or event is InputEventKey:
		get_viewport().set_input_as_handled()


func _leave() -> void:
	_leaving = true
	Audio.play_sfx("match", -4.0)
	_start.visible = true
	_start.add_theme_color_override("font_color", Palette.GOLD)
	var tw := create_tween().set_loops(3)
	tw.tween_property(_start, "modulate:a", 0.0, 0.0).set_delay(0.06)
	tw.tween_property(_start, "modulate:a", 1.0, 0.0).set_delay(0.06)
	tw.finished.connect(func(): Scenes.go(NEXT, Scenes.Kind.IRIS))
