class_name Logos
extends RefCounted
## Logo del menú: "SUPER PARIA" con cada letra en una carta. Hay varias
## versiones sencillas (cómo se reparten, se voltean o se mueven las cartas),
## una al azar cada vez que arranca el juego. Pulsar una carta la voltea.

## Las cartas (estilos 0..7 de CardLogo) y las versiones de solo letras.
const ALL := [0, 1, 2, 3, 4, 5, 6, 7, WaveLogo, ShuffleLogo, NeonLogo, BlinkLogo, DropLogo,
	SquishLogo, HeatLogo, FrostLogo, FloatLogo, PunchLogo, BlocksLogo, HopLogo, GlitchLogo, ComboLogo]

## Para no repetir el del arranque anterior.
static var _last := -1


static func make_random() -> LogoBase:
	var i := randi() % ALL.size()
	if i == _last:
		i = (i + 1) % ALL.size()
	_last = i
	return _build(ALL[i])


static func make(i: int) -> LogoBase:
	return _build(ALL[posmod(i, ALL.size())])


static func _build(e: Variant) -> LogoBase:
	return CardLogo.new(e) if e is int else e.new()


# =============================================================================

class LogoBase extends Control:
	const FONT: FontFile = preload("res://assets/fonts/Jersey10-Regular.ttf")
	const TEXT := "SUPER PARIA"
	const SIZE := Vector2(640, 112)
	const FONT_SIZE := 84
	const BASE_Y := 58.0  # centro vertical de las letras

	## Cada letra: ch, home (centro), off, rot, scale, col, alpha, w.
	var letters: Array[Dictionary] = []
	var t := 0.0
	var shadow := Palette.MAGENTA
	var outline := Palette.INK
	var rng := RandomNumberGenerator.new()

	func _init() -> void:
		size = SIZE
		mouse_filter = Control.MOUSE_FILTER_PASS
		rng.randomize()
		var total := 0.0
		var widths: Array[float] = []
		for ch in TEXT:
			var w: float = FONT.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			if ch == " ":
				w = 22.0
			widths.append(w + 2.0)
			total += w + 2.0
		var x := SIZE.x / 2 - total / 2
		for i in TEXT.length():
			var ch := TEXT[i]
			letters.append({"ch": ch, "home": Vector2(x + widths[i] / 2, BASE_Y), "off": Vector2.ZERO,
				"rot": 0.0, "scale": Vector2.ONE, "col": Palette.CYAN if i < 5 else Palette.GOLD,
				"alpha": 1.0, "w": widths[i], "i": i})
			x += widths[i]
		setup()

	# --- para las versiones ---
	func setup() -> void:
		pass

	func tick(_delta: float) -> void:
		pass

	func draw_under() -> void:
		pass

	func draw_over() -> void:
		pass

	func clicked(_at: Vector2, _letter: int) -> void:
		pass

	# --- común ---
	func _process(delta: float) -> void:
		t += delta
		tick(delta)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var li := letter_at(event.position)
			clicked(event.position, li)

	func letter_at(p: Vector2) -> int:
		for l in letters:
			if l["ch"] != " " and absf(p.x - (l["home"] + l["off"]).x) < l["w"] / 2 + 2 and absf(p.y - BASE_Y) < 40:
				return l["i"]
		return -1

	func _draw() -> void:
		draw_under()
		for l in letters:
			draw_letter(l)
		draw_over()
		draw_set_transform(Vector2.ZERO)

	func draw_letter(l: Dictionary) -> void:
		if l["ch"] == " " or l["alpha"] <= 0.01:
			return
		var c: Vector2 = l["home"] + l["off"]
		draw_set_transform(c.round(), l["rot"], l["scale"])
		var w: float = l["w"]
		var p := Vector2(-w / 2 + 1, 26)
		var a: float = l["alpha"]
		draw_string_outline(FONT, p + Vector2(0, 4), l["ch"], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 8, Color(shadow, a))
		draw_string(FONT, p + Vector2(0, 4), l["ch"], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(shadow, a))
		draw_string_outline(FONT, p, l["ch"], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 8, Color(outline, a))
		draw_string(FONT, p, l["ch"], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(l["col"], a))
		draw_set_transform(Vector2.ZERO)

	func sfx(key: String, db := -8.0, pitch := 1.0) -> void:
		Audio.play_sfx(key, db, pitch)

	## Rectángulo que ocupan las letras.
	func text_rect() -> Rect2:
		var a: Vector2 = letters[0]["home"]
		var b: Vector2 = letters[-1]["home"]
		return Rect2(a.x - 26, BASE_Y - 36, b.x - a.x + 52, 74)


# 1. Ola clásica: las letras suben y bajan; al pulsar una, salta.

# =============================================================================

## Las letras en cartas. style:
##   0 cadena: se dan la vuelta una tras otra y luego vuelven boca abajo
##   1 reparto: salen de un mazo una a una y se voltean todas a la vez
##   2 ola: boca arriba, suben y bajan en ola
##   3 mano: abiertas en abanico como una mano de cartas, que se mece
##   4 parejas: boca abajo, se destapan de dos en dos como en el juego
##   5 caída: caen desde arriba con rebote
##   6 giro: boca arriba; cada poco una carta da una vuelta entera
##   7 baraja: vuelan desde sitios al azar, se colocan y se voltean
class CardLogo extends LogoBase:
	const BACKS := [["#e0468f", "#43185a"], ["#3d5ad6", "#1c2466"], ["#22b5a5", "#0d3b3a"], ["#d9363e", "#5a0a1a"]]
	var style := 0
	var back := Color("#e0468f")
	var back_dark := Color("#43185a")
	var _cycle := 0.0
	var _pair: Array = []
	var _pair_t := 0.0
	var _done := {}

	func _init(p_style := 0) -> void:
		style = p_style
		super()

	func setup() -> void:
		shadow = Palette.NIGHT
		outline = Palette.CREAM
		var b: Array = BACKS[rng.randi_range(0, BACKS.size() - 1)]
		back = Color(b[0])
		back_dark = Color(b[1])
		for l in letters:
			l["col"] = Palette.INK if l["i"] < 5 else Palette.RED
			l["flip"] = 1.0 if style in [2, 3, 5, 6] else 0.0
			l["target"] = l["flip"]
			l["spin"] = 0.0
			l["lift"] = 0.0
			l["pos"] = Vector2.ZERO

	func _cards() -> Array:
		return letters.filter(func(l): return l["ch"] != " ")

	func tick(delta: float) -> void:
		_cycle += delta
		var n := letters.size()
		match style:
			0:
				var cyc := fmod(_cycle, 7.0)
				for l in letters:
					if not l.has("manual"):
						l["target"] = 1.0 if cyc > 0.3 + l["i"] * 0.12 and cyc < 5.6 + l["i"] * 0.05 else 0.0
			1:
				var cyc := fmod(_cycle, 9.0)
				var deck := Vector2(-letters[0]["home"].x + 30.0, 0)
				for l in letters:
					var k := clampf((cyc - l["i"] * 0.16) / 0.35, 0.0, 1.0)
					var e := 1.0 - pow(1.0 - k, 3.0)
					var start := deck + Vector2(letters[0]["home"].x - l["home"].x, 0)
					l["pos"] = start.lerp(Vector2.ZERO, e) + Vector2(0, -sin(k * PI) * 12.0)
					l["alpha_card"] = 1.0 if k > 0.0 else 0.0
					if not l.has("manual"):
						l["target"] = 1.0 if cyc > n * 0.16 + 0.6 and cyc < 8.2 else 0.0
			2:
				for l in letters:
					l["pos"] = Vector2(0, sin(_cycle * 3.0 + l["i"] * 0.6) * 5.0)
					l["rot"] = sin(_cycle * 3.0 + l["i"] * 0.6 + 1.2) * 0.05
			3:
				var mid := (n - 1) / 2.0
				for l in letters:
					var d: float = l["i"] - mid
					l["rot"] = d * 0.045 + sin(_cycle * 1.2) * 0.03
					l["pos"] = Vector2(0, d * d * 0.9 - 4.0)
			4:
				_pair_t -= delta
				if _pair_t <= 0.0:
					for i in _pair:
						if not _done.has(i):
							letters[i]["target"] = 0.0
					_pair.clear()
					var hidden: Array = _cards().filter(func(l): return not _done.has(l["i"]))
					if hidden.size() < 2:
						# todo destapado: se queda así un rato y vuelta a empezar
						if _pair_t < -3.0:
							_done.clear()
							for l in letters:
								l["target"] = 0.0
							_pair_t = 1.0
						return
					hidden.shuffle()
					for k in 2:
						_pair.append(hidden[k]["i"])
						letters[hidden[k]["i"]]["target"] = 1.0
					# de vez en cuando "aciertan" y se quedan destapadas
					if rng.randf() < 0.45:
						for i in _pair:
							_done[i] = true
					_pair_t = 1.1
			5:
				var cyc := fmod(_cycle, 10.0)
				for l in letters:
					var k := clampf((cyc - l["i"] * 0.12) / 0.55, 0.0, 1.0)
					var bounce := absf(sin(k * PI * 2.5)) * (1.0 - k) * 16.0
					l["pos"] = Vector2(0, -150.0 * (1.0 - k) * (1.0 - k) - bounce) if k < 1.0 else Vector2.ZERO
					l["alpha_card"] = 1.0 if k > 0.0 else 0.0
			6:
				var who := int(_cycle / 0.9) % n
				if letters[who]["ch"] != " " and letters[who]["spin"] == 0.0 and fmod(_cycle, 0.9) < delta * 1.5:
					letters[who]["spin"] = 0.001
			7:
				var cyc := fmod(_cycle, 9.0)
				for l in letters:
					if not l.has("from"):
						l["from"] = Vector2(rng.randf_range(-250, 250), rng.randf_range(-70, 30))
					var k := clampf((cyc - l["i"] * 0.06) / 0.6, 0.0, 1.0)
					var e := 1.0 - pow(1.0 - k, 3.0)
					l["pos"] = (l["from"] as Vector2).lerp(Vector2.ZERO, e)
					l["rot"] = (1.0 - e) * (l["i"] % 3 - 1) * 2.0
					if not l.has("manual"):
						l["target"] = 1.0 if cyc > 1.6 and cyc < 8.3 else 0.0
					if cyc < delta:
						l["from"] = Vector2(rng.randf_range(-250, 250), rng.randf_range(-70, 30))
		for l in letters:
			l["flip"] = move_toward(l["flip"], l["target"], delta * 5.0)
			if l["spin"] > 0.0:
				l["spin"] += delta * 1.6
				if l["spin"] >= 1.0:
					l["spin"] = 0.0
			l["lift"] = maxf(0.0, l["lift"] - delta * 3.0)
			var a := _angle(l)
			var face := cos(a) > 0.0
			l["off"] = l["pos"] + Vector2(0, -sin(l["flip"] * PI) * 8.0 - sin(l["lift"] * PI) * 10.0)
			l["scale"] = Vector2(absf(cos(a)) * 0.8 + 0.02, 0.8)
			l["alpha"] = (1.0 if face else 0.0) * l.get("alpha_card", 1.0)

	func _angle(l: Dictionary) -> float:
		return (1.0 - l["flip"]) * PI + l["spin"] * TAU

	func draw_under() -> void:
		for l in letters:
			if l["ch"] == " " or l.get("alpha_card", 1.0) <= 0.0:
				continue
			var a := _angle(l)
			var w: float = (l["w"] - 2.0) * (absf(cos(a)) + 0.02)
			var c: Vector2 = l["home"] + l["off"]
			draw_set_transform(c.round(), l["rot"])
			var r := Rect2(-w / 2, -30, w, 60)
			draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.25))
			draw_rect(r.grow(1), Palette.INK)
			if cos(a) > 0.0:
				draw_rect(r, Palette.CREAM)
				draw_rect(Rect2(r.position.x, r.end.y - 3, r.size.x, 3), Palette.PARCHMENT)
			else:
				draw_rect(r, back)
				if r.size.x > 8:
					draw_rect(r.grow(-3), back_dark, false, 1.0)
					draw_rect(Rect2(-2, -4, 4, 8), back_dark)
			draw_set_transform(Vector2.ZERO)

	func clicked(_at: Vector2, li: int) -> void:
		if li < 0:
			return
		var l: Dictionary = letters[li]
		if style in [2, 3, 5, 6]:
			l["spin"] = 0.001
		else:
			l["manual"] = true
			l["target"] = 1.0 - l["target"]
		l["lift"] = 1.0
		sfx("flip", -4.0)


# --- Versiones sin cartas: solo se animan las letras ---------------------------

# 1. Ola clásica: las letras suben y bajan; al pulsar una, salta.
class WaveLogo extends LogoBase:
	func tick(delta: float) -> void:
		for l in letters:
			var j: float = l.get("jump", 0.0)
			if j > 0.0:
				l["jump"] = j - delta
			var hop := -sin(clampf(j / 0.45, 0.0, 1.0) * PI) * 22.0 if j > 0.0 else 0.0
			l["off"] = Vector2(0, sin(t * 3.0 + l["i"] * 0.55) * 5.0 + hop)
			l["rot"] = sin(t * 3.0 + l["i"] * 0.55 + 1.0) * 0.04

	func clicked(_at: Vector2, li: int) -> void:
		if li >= 0:
			letters[li]["jump"] = 0.45
			sfx("blip", -6.0, 1.0 + li * 0.05)


# 3. Barajado: las letras se mezclan como un mazo y caen en su sitio.
class ShuffleLogo extends LogoBase:
	var _from: Array[Vector2] = []
	var _start := 0.0

	func setup() -> void:
		_shuffle()

	func _shuffle() -> void:
		_from.clear()
		for l in letters:
			_from.append(Vector2(rng.randf_range(-260, 260), rng.randf_range(-60, 40)))
		_start = t

	func tick(_delta: float) -> void:
		if t - _start > 9.0:
			_shuffle()
		for l in letters:
			var k := clampf((t - _start - 0.2 - l["i"] * 0.07) / 0.55, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - k, 3.0)
			var arc := sin(k * PI) * -30.0
			l["off"] = _from[l["i"]].lerp(Vector2.ZERO, e) + Vector2(0, arc)
			l["rot"] = (1.0 - e) * (l["i"] % 3 - 1) * 2.5

	func clicked(_at: Vector2, _li: int) -> void:
		_shuffle()
		sfx("deal", -4.0)


# 18. Combo: las letras cambian por los colores de los combos y al pulsarlas
# se encadena un combo con su nombre.
class ComboLogo extends LogoBase:
	var _combo := 0
	var _left := 0.0
	var _label := ""
	var _lt := 0.0

	func tick(delta: float) -> void:
		_left = maxf(0.0, _left - delta)
		if _left <= 0.0:
			_combo = 0
		_lt = maxf(0.0, _lt - delta)
		var cols := Palette.COMBO_COLORS
		for l in letters:
			var k := int(t * 4.0 + l["i"]) % cols.size()
			l["col"] = cols[k]
			var j: float = l.get("pop", 0.0)
			if j > 0.0:
				l["pop"] = j - delta
			var s := 1.0 + sin(clampf(j / 0.3, 0.0, 1.0) * PI) * 0.3
			l["scale"] = Vector2(s, s)

	func draw_over() -> void:
		if _lt > 0.0:
			var a := clampf(_lt / 0.3, 0.0, 1.0)
			var p := Vector2(SIZE.x / 2 + 150, BASE_Y - 34 - (1.0 - _lt) * 10.0)
			draw_string_outline(FONT, p, _label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color(Palette.INK, a))
			draw_string(FONT, p, _label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(Palette.GOLD, a))

	func clicked(_at: Vector2, li: int) -> void:
		if li < 0:
			return
		_combo = _combo + 1 if _left > 0.0 else 1
		_left = 1.5
		letters[li]["pop"] = 0.3
		if _combo >= 2:
			_label = GameEngine.combo_name(_combo) + "!"
			_lt = 1.0
		sfx("match", -6.0, 1.0 + 0.05 * mini(_combo, 12))



# Neón: las letras parpadean como tubos; al pulsar, apagón.
class NeonLogo extends LogoBase:
	var _out := -1
	var _blackout := 0.0

	func setup() -> void:
		shadow = Color("#ff2fa0")
		outline = Color("#2a0030")

	func tick(delta: float) -> void:
		_blackout = maxf(0.0, _blackout - delta)
		if rng.randf() < delta * 0.8:
			_out = rng.randi_range(0, letters.size() - 1)
		elif rng.randf() < delta * 2.0:
			_out = -1
		for l in letters:
			var flick: bool = l["i"] == _out and fmod(t * 23.0, 1.0) < 0.5
			var on := not flick and (_blackout <= 0.0 or (_blackout < 0.4 and fmod(_blackout * 30.0, 1.0) < 0.5))
			var base := Color("#7ff6ff") if l["i"] < 5 else Color("#ff8de0")
			l["col"] = base if on else base.darkened(0.75)

	func clicked(_at: Vector2, _li: int) -> void:
		_blackout = 0.9
		sfx("scratch", -10.0, 1.6)


# Bombillas: las letras se encienden una tras otra como una marquesina.
class BlinkLogo extends LogoBase:
	var _fast := 0.0

	func setup() -> void:
		shadow = Palette.MAROON

	func tick(delta: float) -> void:
		_fast = maxf(0.0, _fast - delta)
		var speed := 18.0 if _fast > 0.0 else 6.0
		var head := int(t * speed) % (letters.size() + 3)
		for l in letters:
			var lit := absi(l["i"] - head) <= 1
			l["col"] = Palette.CREAM if lit else Palette.GOLD
			l["scale"] = Vector2.ONE * (1.08 if l["i"] == head else 1.0)

	func clicked(_at: Vector2, _li: int) -> void:
		_fast = 2.0
		sfx("blip", -6.0, 1.5)


# Caída: las letras caen una a una y rebotan; al pulsar una, vuelve a caer.
class DropLogo extends LogoBase:
	func setup() -> void:
		for l in letters:
			l["drop"] = -0.15 * l["i"]

	func tick(delta: float) -> void:
		for l in letters:
			l["drop"] = l["drop"] + delta
			var k := clampf(l["drop"] / 0.5, 0.0, 1.0)
			var bounce := absf(sin(k * PI * 2.5)) * (1.0 - k) * 14.0
			l["off"] = Vector2(0, -160.0 * (1.0 - k) * (1.0 - k) - bounce) if k < 1.0 else Vector2.ZERO
			l["rot"] = (1.0 - k) * 0.4 * (1 if l["i"] % 2 == 0 else -1)

	func clicked(_at: Vector2, li: int) -> void:
		if li >= 0:
			letters[li]["drop"] = 0.0
			sfx("deal", -6.0, 0.7)


# Gelatina: las letras se aplastan y estiran; al pulsar, tiemblan.
class SquishLogo extends LogoBase:
	func setup() -> void:
		shadow = Color("#1f6f2f")
		for l in letters:
			l["col"] = Color("#9cff5f") if l["i"] < 5 else Color("#5fe0a0")
			l["wob"] = 0.0

	func tick(delta: float) -> void:
		for l in letters:
			l["wob"] = maxf(0.0, l["wob"] - delta)
			var w : float = sin(t * 4.0 + l["i"] * 0.7) * 0.06 + sin(t * 30.0) * l["wob"] * 0.25
			l["scale"] = Vector2(1.0 + w, 1.0 - w)
			l["off"] = Vector2(0, w * 20.0)

	func clicked(_at: Vector2, li: int) -> void:
		if li >= 0:
			letters[li]["wob"] = 0.6
			sfx("blip", -6.0, 0.6)


# Calor: las letras cambian de oro a naranja y vibran; al pulsar, saltan.
class HeatLogo extends LogoBase:
	func setup() -> void:
		shadow = Palette.MAROON
		for l in letters:
			l["jump"] = 0.0

	func tick(delta: float) -> void:
		for l in letters:
			l["jump"] = maxf(0.0, l["jump"] - delta)
			var heat := 0.5 + 0.5 * sin(t * 6.0 + l["i"] * 1.3)
			l["col"] = Palette.GOLD.lerp(Palette.ORANGE, heat * 0.7)
			l["off"] = Vector2(sin(t * 40.0 + l["i"]) * 0.6, sin(t * 9.0 + l["i"]) * 1.0 - sin(clampf(l["jump"] / 0.4, 0.0, 1.0) * PI) * 16.0)

	func clicked(_at: Vector2, li: int) -> void:
		for l in letters:
			l["jump"] = 0.4 if li < 0 or absi(l["i"] - li) <= 1 else l["jump"]
		sfx("woosh", -6.0)


# Escarcha: un brillo frío recorre las letras; al pulsar, tiritan.
class FrostLogo extends LogoBase:
	var _shake := 0.0

	func setup() -> void:
		shadow = Color("#2b4a73")
		outline = Color("#0e1726")

	func tick(delta: float) -> void:
		_shake = maxf(0.0, _shake - delta)
		var sweep := fmod(t * 0.6, 1.6) * letters.size()
		for l in letters:
			var near := clampf(1.0 - absf(l["i"] - sweep) / 1.5, 0.0, 1.0)
			l["col"] = Color("#9fd8ff").lerp(Palette.CREAM, near)
			l["off"] = Vector2(sin(t * 50.0 + l["i"]) * 2.0 * _shake, 0)

	func clicked(_at: Vector2, _li: int) -> void:
		_shake = 0.5
		sfx("scratch", -8.0, 1.8)


# Ingravidez: las letras flotan y giran despacio; al pulsar una, sube y vuelve.
class FloatLogo extends LogoBase:
	func setup() -> void:
		shadow = Palette.VIOLET
		for l in letters:
			l["up"] = 0.0

	func tick(delta: float) -> void:
		for l in letters:
			l["up"] = maxf(0.0, l["up"] - delta)
			var lift := -sin(clampf(l["up"] / 1.6, 0.0, 1.0) * PI) * 30.0
			l["off"] = Vector2(sin(t * 0.7 + l["i"]) * 2.0, cos(t * 0.9 + l["i"] * 1.3) * 3.0 + lift)
			l["rot"] = sin(t * 0.5 + l["i"]) * 0.08 + (sin(l["up"] * 4.0) * 0.3 if l["up"] > 0.0 else 0.0)

	func clicked(_at: Vector2, li: int) -> void:
		if li >= 0:
			letters[li]["up"] = 1.6
			sfx("woah", -12.0)


# Puñetazo: de vez en cuando el título da un golpe de zoom, como en un cómic.
class PunchLogo extends LogoBase:
	var _punch := 0.6

	func setup() -> void:
		shadow = Palette.INK
		for l in letters:
			l["col"] = Palette.GOLD if l["i"] < 5 else Palette.CREAM

	func tick(delta: float) -> void:
		_punch = maxf(0.0, _punch - delta)
		if rng.randf() < delta * 0.15:
			_punch = 0.6
		var s := 1.0 + sin(clampf(_punch / 0.6, 0.0, 1.0) * PI) * 0.18
		for l in letters:
			l["scale"] = Vector2(s, s)
			l["rot"] = -0.06
			l["off"] = (l["home"] - Vector2(SIZE.x / 2, BASE_Y)) * (s - 1.0)

	func clicked(_at: Vector2, _li: int) -> void:
		_punch = 0.6
		sfx("score", -6.0)


# Bloques: las letras bajan a saltos, como piezas que caen, en verde de
# consola; al pulsar se invierten los colores.
class BlocksLogo extends LogoBase:
	var _inv := false
	var _start := 0.0
	const G := ["#0f380f", "#306230", "#8bac0f", "#c4d64a"]

	func setup() -> void:
		_apply()

	func _apply() -> void:
		shadow = Color(G[1])
		outline = Color(G[0] if not _inv else G[3])
		for l in letters:
			l["col"] = Color(G[2] if not _inv else G[0])

	func tick(_delta: float) -> void:
		var e := t - _start
		if e > 10.0:
			_start = t
		for l in letters:
			var k := clampf((e - l["i"] * 0.15) / 0.3, 0.0, 1.0)
			l["off"] = Vector2(0, -round((1.0 - k) * 8.0) * 8.0)
			l["alpha"] = 1.0 if k > 0.0 else 0.0

	func clicked(_at: Vector2, _li: int) -> void:
		_inv = not _inv
		_apply()
		sfx("blip", -4.0, 2.0)


# Saltos: un salto recorre las letras de una en una, de izquierda a derecha.
class HopLogo extends LogoBase:
	var _start := 0.0

	func tick(_delta: float) -> void:
		var e := fmod(t - _start, 4.0)
		for l in letters:
			var k := clampf((e - l["i"] * 0.12) / 0.32, 0.0, 1.0)
			var h := sin(k * PI)
			l["off"] = Vector2(0, -h * 18.0)
			l["scale"] = Vector2(1.0 - h * 0.08, 1.0 + h * 0.1) if k > 0.0 and k < 1.0 else Vector2.ONE

	func clicked(_at: Vector2, _li: int) -> void:
		_start = t
		sfx("blip", -8.0, 1.2)


# Glitch: las letras se descolocan y cambian de color a ratos; al pulsar,
# se rompe del todo un momento.
class GlitchLogo extends LogoBase:
	var _big := 0.0

	func setup() -> void:
		shadow = Color("#01cdfe")

	func tick(delta: float) -> void:
		_big = maxf(0.0, _big - delta)
		var g := 1.0 if (rng.randf() < 0.06 or _big > 0.0) else 0.0
		for l in letters:
			l["off"] = Vector2(rng.randf_range(-6, 6) * g * (2.0 if _big > 0.0 else 1.0), 0)
			l["col"] = Palette.CREAM if g == 0.0 else (Color("#ff71ce") if l["i"] % 2 == 0 else Color("#fffb96"))
		shadow = Color("#01cdfe") if g == 0.0 else Color("#b967ff")

	func clicked(_at: Vector2, _li: int) -> void:
		_big = 0.5
		sfx("scratch", -6.0, 0.6)
