extends Control
## La racha mantiene la vibración. El golpe se disipa por separado, incluso
## cuando el motor cobra x8 y vuelve a cero en el mismo fotograma.

## Recorrido visual independiente del ritmo y la vibración física.
const TRAVEL := 0.55
const SHAKE_GAIN := 0.85
var _shake_hit := false
const SUSTAIN := [0.0, 0.0, 0.8, 1.2, 2.0, 3.2, 4.8, 6.8, 9.0]
const IMPACT := [0.0, 0.0, 5.0, 8.0, 12.0, 16.0, 21.0, 27.0, 36.0]
var chain := 0
var _level := 0
var _origin := Vector2.ZERO
var _age := 10.0
var _duration := 0.0
var _clock := 0.0
var _phase := 0.0
var _power := 0.0
var _finale := false
var _charging := false
var _layers: Array[Control] = []
var _weights: Array[float] = []
var _title: ComboText
var _pulse := 0
var _quake := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 25
	set_process(false)


## El envoltorio absorbe el temblor sin escribir en la posición que usan
## el parallax, las animaciones de reparto o los contenedores.
func mount(parent: Control, item: Control, weight: float) -> void:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(layer)
	layer.add_child(item)
	_layers.append(layer)
	_weights.append(weight)


func playing_finale() -> bool:
	return _level == 8 and is_instance_valid(_title) and _title.modulate.a > 0.5


func reset() -> void:
	chain = 0


func hit(count: int, at: Vector2, caption: String, fever_hit := false) -> void:
	chain = count
	var level := 8 if fever_hit else mini(count, 8)
	if count >= 2:
		_rumble(30 + level * level * 2, 0.25 + 0.75 * level / 8.0)
	# Una reacción en cadena puede iniciar la siguiente racha antes de que
	# caiga la última letra. Mantén el remate sin perder el nuevo contador.
	if _charging:
		if level == 8:
			_power = 36.0 + minf(count - 8, 8.0)
			_age = 0.0
		return
	_shake_hit = count >= 2
	_quake = 0.0
	_level = level
	_origin = at
	_age = 0.0
	_duration = 0.26 if _level == 1 else 0.16 + 0.047 * _level
	_power = IMPACT[_level]
	_finale = false
	_pulse += 1
	set_process(true)
	if _level < 2:
		return
	if is_instance_valid(_title):
		_title.queue_free()
	if not fever_hit:
		Audio.play_combo_voice(_level)
	if _level >= 5:
		Audio.play_sfx("woosh", -20.0 + _level, 1.65 - _level * 0.1)
	_title = ComboText.spawn(get_parent(), _level, caption, at)
	if _level == 8:
		_charging = true
		_title.slammed.connect(_detonate, CONNECT_ONE_SHOT)


## Golpe de la mesa al caer: tiembla todo, sin rótulo ni racha.
func slam() -> void:
	_shake_hit = true
	_level = 1
	_age = 0.0
	_duration = 0.55
	_power = 44.0
	_quake = 9.0
	_finale = false
	set_process(true)
	_rumble(220, 1.0)


func _detonate() -> void:
	_charging = false
	_finale = true
	_age = 0.0
	_duration = 0.83
	_power = 46.0
	_origin = _title.position
	set_process(true)
	Audio.play_sfx("woah", -6.0, 0.68)
	Audio.play_sfx("match", -5.0, 0.55)
	if not _shake_hit:
		return
	_rumble(240, 1.0)
	var pulse := _pulse
	var echo := create_tween()
	echo.tween_interval(0.31)
	echo.tween_callback(func():
		if pulse == _pulse and _shake_hit:
			_rumble(100, 0.65))


func _rumble(ms: int, strength: float) -> void:
	Platform.buzz(ms)
	Gamepad.rumble(strength, ms * 0.001)


func _process(delta: float) -> void:
	_clock += delta
	_age += delta
	var decay := maxf(0.0, 1.0 - _age / _duration)
	var n := float(mini(chain, 8))
	var sustained := float(SUSTAIN[mini(chain, 8)])
	if chain > 8:
		sustained += 3.0 * (1.0 - exp(-0.2 * (chain - 8)))
	# Conserva los movimientos de un píxel en las rachas cortas.
	var travel := lerpf(minf(sustained, 0.7), sustained + _power * decay * decay, TRAVEL)
	var amplitude := travel * Session.fx("shake") * SHAKE_GAIN if _shake_hit else 0.0
	_phase += delta * (30.0 + 5.0 * maxf(n, maxf(_level, _quake) * decay))
	for i in _layers.size():
		var t := _phase + i * 1.9
		var drift := Vector2(sin(t) + 0.33 * sin(2.7 * t), cos(1.37 * t))
		_layers[i].position = (drift * amplitude * _weights[i]).round()
	queue_redraw()
	if decay == 0.0 and chain < 2 and not _charging:
		set_process(false)


func _draw() -> void:
	var motion := Session.fx("shake")
	var light := Session.fx("flashes")
	var t := minf(1.0, _age / maxf(_duration, 0.001))
	if _level < 2 or motion <= 0.0:
		return
	var style: Dictionary = ComboText.STYLES[_level]
	var ink: Color = style["top"]
	var accent: Color = style["bottom"]
	if chain >= 4:
		_edges(ink, motion)
	if _charging:
		# Las chispas convergen en el centro justo antes de la explosión.
		var charge := clampf(_age / 0.65, 0.0, 1.0)
		for i in 36:
			var dir := Vector2.from_angle(i * TAU / 36.0 + charge * 0.65)
			var r := (1.0 - charge * charge) * (150.0 + 80.0 * sin(i * 5.3))
			var tip := _origin + dir * r
			draw_line(tip, tip + dir * 22.0, Color(Palette.GOLD, charge * motion), 2.0)
	if t >= 1.0:
		return
	var fade := (1.0 - t) * motion
	var out := 1.0 - pow(1.0 - t, 3.0)
	var radius := 14.0 + out * (430.0 if _finale else 17.0 * _level)
	var count := 96 if _finale else 4 + _level * 3
	for i in count:
		var dir := Vector2.from_angle(i * 2.39996 + _pulse)
		var dist := radius * (0.52 + 0.48 * absf(sin(i * 7.3)))
		var tip := _origin + dir * dist
		var tail := tip - dir * (4.0 + dist * 0.32 * fade)
		var col := ink if i % 3 else accent
		draw_line(tail.round(), tip.round(), Color(col, fade), 3.0 if _finale else 1.0)
		if _level >= 5:
			draw_rect(Rect2(tip.round(), Vector2.ONE * (2 + i % 4)), Color(col, fade))
	for i in 12:
		var angle := TAU * i / 12 + t
		draw_arc(_origin, radius, angle, angle + 0.42, 5, Color(ink, fade), 1.0 + _level * 0.35)
	if _level >= 7:
		_bolts(radius, accent, fade * light)
	if _finale:
		draw_arc(_origin, radius * 0.61, 0, TAU, 48, Color(Palette.ORANGE, fade), 7.0 * fade + 1.0)
		for side in [-1, 1]:
			var end := _origin + Vector2(side * radius * 1.6, 0)
			draw_line(_origin, end, Color(Palette.GOLD, fade * light), 24.0 * fade + 1.0)
			draw_line(_origin, end, Color(Palette.CREAM, fade * light), 8.0 * fade + 1.0)


func _edges(col: Color, amount: float) -> void:
	# Ráfagas en el perímetro. El centro queda libre para leer las cartas.
	var n := mini(chain, 8)
	for i in n * 4:
		var dir := Vector2.from_angle(TAU * i / (n * 4))
		var edge := dir / maxf(absf(dir.x) / 320.0, absf(dir.y) / (180.0 + TableFit.rise(self)))
		var p := fposmod(_clock * n * 0.32 + i * 0.618, 1.0)
		var tip := Vector2(320, 180) + edge - dir * p * n * 6.0
		draw_line(tip, tip + dir * n * 3.0, Color(col, (1.0 - p) * amount * 0.72), 2.0)


func _bolts(radius: float, col: Color, alpha: float) -> void:
	if alpha <= 0.0:
		return
	for i in (10 if _finale else 5):
		var dir := Vector2.from_angle(_pulse + i * 2.4)
		var points := PackedVector2Array([_origin])
		for j in range(1, 10):
			var kink := sin(i * 7.0 + j * 23.0 + floorf(_age * 15.0)) * 14.0
			points.append((_origin + dir * radius * j / 9.0 + dir.orthogonal() * kink).round())
		draw_polyline(points, Color(col, alpha * 0.7), 5.0)
		draw_polyline(points, Color(Palette.CREAM, alpha), 1.5)
