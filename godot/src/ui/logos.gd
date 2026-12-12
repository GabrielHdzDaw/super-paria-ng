class_name Logos
extends RefCounted
## Logos del menú: el título "SUPER PARIA" en 18 versiones temáticas, una al
## azar cada vez que arranca el juego. Todos dibujan las letras una a una (así
## cada letra se puede mover, girar o esconder) y casi todos reaccionan al clic.

const ALL := [WaveLogo, CardFlipLogo, ShuffleLogo, NeonLogo, MarqueeLogo, TowerLogo,
	SlimeLogo, FireLogo, IceLogo, SpaceLogo, CatLogo, ComicLogo, PocketLogo, JesterLogo,
	ChipsLogo, KnightLogo, GlitchLogo, ComboLogo]

## Para no repetir el del arranque anterior.
static var _last := -1


static func make_random() -> LogoBase:
	var i := randi() % ALL.size()
	if i == _last:
		i = (i + 1) % ALL.size()
	_last = i
	return ALL[i].new()


static func make(i: int) -> LogoBase:
	return ALL[posmod(i, ALL.size())].new()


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


# 2. Cartas: cada letra es una carta que se da la vuelta en cadena.
class CardFlipLogo extends LogoBase:
	func setup() -> void:
		shadow = Palette.NIGHT
		for l in letters:
			l["flip"] = 0.0  # 0 = boca abajo, 1 = boca arriba
			l["target"] = 0.0
			l["col"] = Palette.INK if l["i"] < 5 else Palette.RED
			outline = Palette.CREAM

	func tick(delta: float) -> void:
		var cyc := fmod(t, 7.0)
		for l in letters:
			if not l.has("manual"):
				l["target"] = 1.0 if cyc > 0.3 + l["i"] * 0.12 and cyc < 5.6 + l["i"] * 0.05 else 0.0
			l["flip"] = move_toward(l["flip"], l["target"], delta * 5.0)
			var k: float = l["flip"]
			l["scale"] = Vector2(absf(cos(k * PI)) * 0.8 + 0.05, 0.8)
			l["alpha"] = 1.0 if k > 0.5 else 0.0
			l["off"] = Vector2(0, -sin(k * PI) * 8.0)

	func draw_under() -> void:
		for l in letters:
			if l["ch"] == " ":
				continue
			var k: float = l["flip"]
			var w: float = 40.0 * (absf(cos(k * PI)) + 0.05)
			var c: Vector2 = l["home"] + l["off"]
			var r := Rect2(c.x - w / 2, c.y - 28, w, 56)
			draw_rect(r.grow(1), Palette.INK)
			if k > 0.5:
				draw_rect(r, Palette.CREAM)
			else:
				draw_rect(r, Palette.MAGENTA)
				draw_rect(r.grow(-3), Palette.PLUM, false, 1.0)

	func clicked(_at: Vector2, li: int) -> void:
		if li >= 0:
			letters[li]["manual"] = true
			letters[li]["target"] = 1.0 - letters[li]["target"]
			sfx("flip", -4.0)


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


# 4. Neón: tubos que parpadean; al pulsar, apagón y vuelve a encenderse.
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
		for l in letters:
			var flick: bool = l["i"] == _out and fmod(t * 23.0, 1.0) < 0.5
			var on := not flick and (_blackout <= 0.0 or (_blackout < 0.4 and fmod(_blackout * 30.0, 1.0) < 0.5))
			var base := Color("#7ff6ff") if l["i"] < 5 else Color("#ff8de0")
			l["col"] = base if on else base.darkened(0.75)
			l["alpha"] = 1.0
		if rng.randf() < delta * 2.0:
			_out = -1

	func draw_under() -> void:
		var r := text_rect().grow(12)
		var glow := 0.25 + 0.05 * sin(t * 8.0)
		if _blackout > 0.4:
			glow = 0.05
		for i in 4:
			draw_rect(r.grow(-i * 4), Color("#ff2fa0", glow * 0.12), true)
		draw_rect(r, Color("#7ff6ff", 0.5), false, 1.0)

	func clicked(_at: Vector2, _li: int) -> void:
		_blackout = 0.9
		sfx("scratch", -10.0, 1.6)


# 5. Marquesina de casino: bombillas que corren alrededor del título.
class MarqueeLogo extends LogoBase:
	var _rainbow := 0.0

	func setup() -> void:
		shadow = Palette.MAROON
		for l in letters:
			l["col"] = Palette.GOLD

	func tick(delta: float) -> void:
		_rainbow = maxf(0.0, _rainbow - delta)
		for l in letters:
			l["off"] = Vector2(0, sin(t * 2.0 + l["i"]) * 1.5)

	func draw_under() -> void:
		var r := text_rect().grow_individual(14, 10, 14, 10)
		draw_rect(r.grow(3), Palette.INK)
		draw_rect(r, Color("#5a0a1a"))
		draw_rect(r.grow(-4), Color("#2a0610"))
		var n := 0
		var bulbs: Array[Vector2] = []
		var x := r.position.x
		while x <= r.end.x:
			bulbs.append(Vector2(x, r.position.y))
			bulbs.append(Vector2(x, r.end.y))
			x += 12
		var y := r.position.y + 12
		while y < r.end.y:
			bulbs.append(Vector2(r.position.x, y))
			bulbs.append(Vector2(r.end.x, y))
			y += 12
		var speed := 30.0 if _rainbow > 0.0 else 8.0
		for b in bulbs:
			var on := int(t * speed + n) % 3 == 0
			var col := Color.from_hsv(fmod(n * 0.08 + t, 1.0), 0.7, 1.0) if _rainbow > 0.0 else Palette.GOLD
			draw_circle(b, 3.0, Palette.INK)
			draw_circle(b, 2.0, col if on else col.darkened(0.7))
			n += 1

	func clicked(_at: Vector2, _li: int) -> void:
		_rainbow = 2.0
		sfx("applause", -14.0)


# 6. Torre: las letras caen como bloques de piedra y se apilan; al pulsar
# una, se cae y vuelve a su sitio.
class TowerLogo extends LogoBase:
	func setup() -> void:
		shadow = Color("#4b4640")
		for l in letters:
			l["col"] = Color("#d9d0bb")
			l["drop"] = -0.15 * l["i"]

	func tick(delta: float) -> void:
		for l in letters:
			l["drop"] = l["drop"] + delta
			var k := clampf(l["drop"] / 0.5, 0.0, 1.0)
			var bounce := absf(sin(k * PI * 2.5)) * (1.0 - k) * 14.0
			l["off"] = Vector2(0, -160.0 * (1.0 - k) * (1.0 - k) - bounce) if k < 1.0 else Vector2.ZERO
			l["rot"] = (1.0 - k) * 0.4 * (1 if l["i"] % 2 == 0 else -1)

	func draw_under() -> void:
		var r := text_rect()
		draw_rect(Rect2(r.position.x - 10, BASE_Y + 40, r.size.x + 20, 6), Color("#4f9a3e"))
		for i in 6:
			draw_rect(Rect2(r.position.x + i * (r.size.x / 6.0), BASE_Y + 38, 10, 4), Color("#3e6b2e"))

	func clicked(_at: Vector2, li: int) -> void:
		if li >= 0:
			letters[li]["drop"] = 0.0
			sfx("deal", -6.0, 0.7)


# 7. Baba: gotas que cuelgan y caen de las letras.
class SlimeLogo extends LogoBase:
	var drops: Array = []

	func setup() -> void:
		shadow = Color("#1f6f2f")
		for l in letters:
			l["col"] = Color("#9cff5f") if l["i"] < 5 else Color("#5fe0a0")

	func tick(delta: float) -> void:
		if rng.randf() < delta * 2.5:
			_spawn(letters[rng.randi_range(0, letters.size() - 1)]["home"].x + rng.randf_range(-8, 8))
		for d in drops:
			d["y"] += d["v"] * delta
			d["v"] += 120.0 * delta if d["y"] > BASE_Y + 40 else 4.0 * delta
		drops = drops.filter(func(d): return d["y"] < SIZE.y + 10)
		for l in letters:
			l["scale"] = Vector2(1.0 + sin(t * 4.0 + l["i"]) * 0.03, 1.0 - sin(t * 4.0 + l["i"]) * 0.03)

	func _spawn(x: float) -> void:
		drops.append({"x": x, "y": BASE_Y + 32.0, "v": 6.0})

	func draw_over() -> void:
		for d in drops:
			var top := BASE_Y + 32.0
			if d["y"] < BASE_Y + 40:
				draw_rect(Rect2(d["x"] - 2, top, 4, d["y"] - top), Color("#5fe0a0"))
			draw_circle(Vector2(d["x"], d["y"]), 3.0, Color("#9cff5f"))
			draw_rect(Rect2(d["x"] - 1, d["y"] - 2, 1, 1), Palette.CREAM)

	func clicked(at: Vector2, _li: int) -> void:
		for i in 3:
			_spawn(at.x + rng.randf_range(-10, 10))
		sfx("blip", -6.0, 0.6)


# 8. Fuego: llamas de píxeles que suben de las letras.
class FireLogo extends LogoBase:
	var sparks: Array = []

	func setup() -> void:
		shadow = Palette.MAROON

	func tick(delta: float) -> void:
		for i in int(delta * 90.0) + 1:
			_spawn(rng.randf_range(text_rect().position.x, text_rect().end.x), 1.0)
		for s in sparks:
			s["p"] += s["v"] * delta
			s["life"] -= delta
		sparks = sparks.filter(func(s): return s["life"] > 0.0)
		for l in letters:
			var heat := 0.5 + 0.5 * sin(t * 6.0 + l["i"] * 1.3)
			l["col"] = Palette.GOLD.lerp(Palette.ORANGE, heat * 0.6)
			l["off"] = Vector2(0, sin(t * 9.0 + l["i"]) * 0.8)

	func _spawn(x: float, power: float) -> void:
		sparks.append({"p": Vector2(x, BASE_Y - 24 + rng.randf_range(-6, 6)), "v": Vector2(rng.randf_range(-8, 8), -rng.randf_range(20, 50) * power), "life": rng.randf_range(0.4, 0.9), "max": 0.9})

	func draw_under() -> void:
		for s in sparks:
			var k: float = s["life"] / s["max"]
			var col := Palette.GOLD.lerp(Palette.RED, 1.0 - k)
			draw_rect(Rect2(s["p"].round(), Vector2(2, 2) * (1.0 + k)), Color(col, k))

	func clicked(at: Vector2, _li: int) -> void:
		for i in 40:
			_spawn(at.x + rng.randf_range(-20, 20), 2.0)
		sfx("woosh", -6.0)


# 9. Hielo: letras heladas con brillos y carámbanos; al pulsar, se agrietan.
class IceLogo extends LogoBase:
	var _crack := 0.0
	var shards: Array = []

	func setup() -> void:
		shadow = Color("#2b4a73")
		outline = Color("#0e1726")
		for l in letters:
			l["col"] = Color("#c4f0ff") if l["i"] % 2 == 0 else Color("#eaf6ff")

	func tick(delta: float) -> void:
		_crack = maxf(0.0, _crack - delta)
		for l in letters:
			l["off"] = Vector2(sin(t * 50.0 + l["i"]) * 2.0 * _crack, 0)
		for s in shards:
			s["p"] += s["v"] * delta
			s["v"].y += 200.0 * delta
		shards = shards.filter(func(s): return s["p"].y < SIZE.y)

	func draw_over() -> void:
		for l in letters:
			if l["ch"] == " ":
				continue
			var c: Vector2 = l["home"] + l["off"]
			var h := 6.0 + fmod(l["i"] * 7.0, 8.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 32), c + Vector2(4, 32), c + Vector2(0, 32 + h)]), Color("#c4f0ff", 0.85))
			var tw := sin(t * 3.0 + l["i"] * 2.0)
			if tw > 0.8:
				var sp := c + Vector2(-8 + fmod(l["i"] * 13.0, 16.0), -14)
				draw_line(sp + Vector2(-3, 0), sp + Vector2(3, 0), Palette.CREAM, 1.0)
				draw_line(sp + Vector2(0, -3), sp + Vector2(0, 3), Palette.CREAM, 1.0)
		for s in shards:
			draw_rect(Rect2(s["p"], Vector2(2, 3)), Color("#eaf6ff"))

	func clicked(at: Vector2, _li: int) -> void:
		_crack = 0.5
		for i in 12:
			shards.append({"p": at, "v": Vector2(rng.randf_range(-80, 80), rng.randf_range(-120, -30))})
		sfx("scratch", -8.0, 1.8)


# 10. Espacio: estrellas, letras flotando sin gravedad y un ovni que de vez
# en cuando abduce una letra.
class SpaceLogo extends LogoBase:
	var _ufo_t := -1.0
	var _target := 2
	var stars: Array = []

	func setup() -> void:
		shadow = Palette.VIOLET
		for i in 50:
			stars.append(Vector2(rng.randf_range(0, SIZE.x), rng.randf_range(0, SIZE.y)))

	func tick(delta: float) -> void:
		if _ufo_t < 0.0 and rng.randf() < delta * 0.12:
			_call_ufo()
		if _ufo_t >= 0.0:
			_ufo_t += delta
			if _ufo_t > 5.0:
				_ufo_t = -1.0
		for l in letters:
			var lift := 0.0
			if _ufo_t >= 0.0 and l["i"] == _target:
				lift = -sin(clampf((_ufo_t - 1.5) / 2.0, 0.0, 1.0) * PI) * 40.0
			l["off"] = Vector2(sin(t * 0.7 + l["i"]) * 2.0, cos(t * 0.9 + l["i"] * 1.3) * 3.0 + lift)
			l["rot"] = sin(t * 0.5 + l["i"]) * 0.08

	func _call_ufo() -> void:
		_ufo_t = 0.0
		_target = rng.randi_range(0, letters.size() - 1)
		if letters[_target]["ch"] == " ":
			_target = 0

	func draw_under() -> void:
		for i in stars.size():
			var s: Vector2 = stars[i]
			var x := fmod(s.x - t * (4.0 + i % 3 * 3.0), SIZE.x)
			if x < 0:
				x += SIZE.x
			draw_rect(Rect2(x, s.y, 1, 1), Color(Palette.CREAM, 0.4 + 0.3 * (i % 3)))
		if _ufo_t >= 0.0:
			var tx: float = letters[_target]["home"].x
			var x := lerpf(-40.0, tx, clampf(_ufo_t / 1.4, 0.0, 1.0)) if _ufo_t < 3.6 else lerpf(tx, SIZE.x + 40.0, (_ufo_t - 3.6) / 1.4)
			var p := Vector2(x, 10 + sin(t * 4.0) * 2.0)
			if _ufo_t > 1.4 and _ufo_t < 3.6:
				draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 4), p + Vector2(5, 4), p + Vector2(20, 90), p + Vector2(-20, 90)]), Color(Palette.MINT, 0.18))
			draw_circle(p + Vector2(0, -2), 5.0, Color("#7fb2e5"))
			draw_rect(Rect2(p.x - 14, p.y, 28, 5), Palette.STONE)
			draw_rect(Rect2(p.x - 14, p.y, 28, 1), Palette.CREAM)
			for k in 3:
				draw_rect(Rect2(p.x - 9 + k * 8, p.y + 2, 2, 2), Palette.GOLD if fmod(t * 6.0 + k, 2.0) < 1.0 else Palette.RED)

	func clicked(_at: Vector2, li: int) -> void:
		if _ufo_t < 0.0:
			_call_ufo()
			if li >= 0 and letters[li]["ch"] != " ":
				_target = li
			sfx("woah", -10.0)


# 11. Historieta del gato: un gato pasea por encima de las letras, empuja la
# P al vacío, baja a por ella y la vuelve a poner. Al pulsar, salta.
class CatLogo extends LogoBase:
	var _cx := -30.0
	var _jump := 0.0
	var _phase := 0  # 0 paseo, 1 empuja, 2 se ha caído la P, 3 la devuelve
	var _pt := 0.0
	const P := 6  # índice de la P de PARIA

	func setup() -> void:
		shadow = Palette.PLUM

	func tick(delta: float) -> void:
		_jump = maxf(0.0, _jump - delta)
		var px: float = letters[P]["home"].x
		match _phase:
			0:
				_cx += delta * 40.0
				if _cx >= px - 4.0:
					_phase = 1
					_pt = 0.0
			1:
				_pt += delta
				letters[P]["rot"] = sin(_pt * 20.0) * 0.1
				if _pt > 0.8:
					_phase = 2
					_pt = 0.0
					sfx("woosh", -8.0)
			2:
				_pt += delta
				var k := clampf(_pt / 0.6, 0.0, 1.0)
				letters[P]["off"] = Vector2(k * 6.0, k * k * 70.0)
				letters[P]["rot"] = k * 1.4
				letters[P]["alpha"] = 1.0 - maxf(0.0, (k - 0.7) / 0.3)
				if _pt > 1.6:
					_phase = 3
					_pt = 0.0
			3:
				_pt += delta
				var k := clampf(_pt / 0.5, 0.0, 1.0)
				var e := 1.0 - pow(1.0 - k, 3.0)
				letters[P]["off"] = Vector2(0, -sin(k * PI) * 30.0 + (1.0 - e) * 40.0)
				letters[P]["rot"] = (1.0 - e) * -1.0
				letters[P]["alpha"] = 1.0
				_cx += delta * 40.0
				if k >= 1.0:
					letters[P]["off"] = Vector2.ZERO
					letters[P]["rot"] = 0.0
					_phase = 0
		if _cx > SIZE.x + 30:
			_cx = -30.0

	func draw_over() -> void:
		var y := BASE_Y - 29.0 - sin(clampf(_jump / 0.5, 0.0, 1.0) * PI) * 22.0
		draw_set_transform(Vector2(_cx, y).round(), 0.0, Vector2(2, 2))
		var c := Vector2.ZERO
		var step := int(t * 8.0) % 2
		var fur := Color("#f2853a")
		draw_rect(Rect2(c.x - 8, c.y - 6, 14, 6), Palette.INK)
		draw_rect(Rect2(c.x - 7, c.y - 5, 12, 4), fur)
		draw_rect(Rect2(c.x + 3, c.y - 10, 7, 7), Palette.INK)
		draw_rect(Rect2(c.x + 4, c.y - 9, 5, 5), fur)
		draw_rect(Rect2(c.x + 4, c.y - 11, 2, 2), Palette.INK)
		draw_rect(Rect2(c.x + 8, c.y - 11, 2, 2), Palette.INK)
		draw_rect(Rect2(c.x + 7, c.y - 8, 1, 1), Palette.INK)
		var tail := sin(t * 5.0) * 2.0
		draw_line(c + Vector2(-8, -4), c + Vector2(-13, -9 + tail), Palette.INK, 2.0)
		for k in 2:
			draw_rect(Rect2(c.x - 6 + k * 8 + (step if k == 0 else -step), c.y, 2, 2), Palette.INK)

	func clicked(_at: Vector2, _li: int) -> void:
		_jump = 0.5
		sfx("blip", -6.0, 1.4)


# 12. Cómic: estallido de puntos detrás y un "¡POW!" con zoom.
class ComicLogo extends LogoBase:
	var _punch := 0.0

	func setup() -> void:
		shadow = Palette.INK
		for l in letters:
			l["col"] = Palette.GOLD if l["i"] < 5 else Palette.CREAM
		_punch = 0.6

	func tick(delta: float) -> void:
		_punch = maxf(0.0, _punch - delta)
		if rng.randf() < delta * 0.15:
			_punch = 0.6
		var s := 1.0 + sin(clampf(_punch / 0.6, 0.0, 1.0) * PI) * 0.18
		for l in letters:
			l["scale"] = Vector2(s, s)
			l["rot"] = -0.06
			l["off"] = (l["home"] - Vector2(SIZE.x / 2, BASE_Y)) * (s - 1.0)

	func draw_under() -> void:
		var c := Vector2(SIZE.x / 2, BASE_Y)
		var pts := PackedVector2Array()
		for i in 24:
			var a := i * TAU / 24 + t * 0.2
			var r := (150.0 if i % 2 == 0 else 110.0) * (1.0 + 0.05 * sin(t * 3.0 + i))
			pts.append(c + Vector2(cos(a) * r, sin(a) * r * 0.36))
		draw_colored_polygon(pts, Palette.INK)
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(c + (p - c) * 0.95)
		draw_colored_polygon(inner, Palette.RED)
		for y in range(int(BASE_Y - 40), int(BASE_Y + 40), 6):
			for x in range(int(c.x - 140), int(c.x + 140), 6):
				var d := Vector2(x, y).distance_to(c) / 140.0
				if d < 1.0 and Geometry2D.is_point_in_polygon(Vector2(x, y), inner):
					draw_rect(Rect2(x, y, 2.0 * (1.0 - d) + 1.0, 2.0 * (1.0 - d) + 1.0), Palette.ORANGE)
		if _punch > 0.0:
			for i in 10:
				var a := i * TAU / 10 + 0.3
				var a0 := c + Vector2(cos(a) * 170, sin(a) * 60)
				draw_line(a0, a0 + Vector2(cos(a) * 30, sin(a) * 10), Palette.CREAM, 2.0)

	func clicked(_at: Vector2, _li: int) -> void:
		_punch = 0.6
		sfx("score", -6.0)


# 13. Consola de bolsillo: pantalla verde con líneas; las letras caen como
# piezas, una a una, y al pulsar se invierten los colores.
class PocketLogo extends LogoBase:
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

	func draw_under() -> void:
		var r := text_rect().grow_individual(20, 12, 20, 12)
		draw_rect(r.grow(4), Palette.STONE.darkened(0.4))
		draw_rect(r, Color(G[3] if not _inv else G[0]))
		for y in range(int(r.position.y), int(r.end.y), 2):
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0, 0, 0, 0.08), 1.0)

	func clicked(_at: Vector2, _li: int) -> void:
		_inv = not _inv
		_apply()
		sfx("blip", -4.0, 2.0)


# 14. Bufón: un gorro de comodín sobre la P con cascabeles que se balancean.
class JesterLogo extends LogoBase:
	var _ring := 0.0

	func setup() -> void:
		shadow = Palette.VIOLET

	func tick(delta: float) -> void:
		_ring = maxf(0.0, _ring - delta)
		for l in letters:
			l["off"] = Vector2(0, sin(t * 2.0 + l["i"] * 0.7) * 2.0)

	func draw_over() -> void:
		var base: Vector2 = letters[6]["home"] + letters[6]["off"] + Vector2(0, -38)
		draw_set_transform(base, 0.0, Vector2(1.5, 1.5))
		base = Vector2.ZERO
		var amp := 0.25 + _ring * 0.8
		var cols := [Palette.MAGENTA, Palette.GOLD, Palette.CYAN]
		for k in 3:
			var a := -PI / 2 + (k - 1) * 0.9 + sin(t * (3.0 + _ring * 6.0) + k) * amp
			var tip := base + Vector2(cos(a), sin(a)) * 30.0 + Vector2(0, 6)
			var pts := PackedVector2Array([base + Vector2(-10 + k * 7, 2), tip, base + Vector2(-3 + k * 7, 2)])
			draw_colored_polygon(pts, Palette.INK)
			var inner := PackedVector2Array([base + Vector2(-9 + k * 7, 1), tip + Vector2(0, 1), base + Vector2(-4 + k * 7, 1)])
			draw_colored_polygon(inner, cols[k])
			draw_circle(tip, 4.0, Palette.INK)
			draw_circle(tip, 3.0, Palette.GOLD)
		draw_rect(Rect2(base.x - 14, base.y, 28, 5), Palette.INK)
		draw_rect(Rect2(base.x - 13, base.y + 1, 26, 3), Palette.CREAM)
		draw_set_transform(Vector2.ZERO)

	func clicked(_at: Vector2, _li: int) -> void:
		_ring = 1.2
		sfx("ui_toggle_on", -4.0, 1.5)


# 15. Fichas: llueven fichas de casino que rebotan en las letras.
class ChipsLogo extends LogoBase:
	var chips: Array = []

	func setup() -> void:
		shadow = Palette.MAROON

	func tick(delta: float) -> void:
		if rng.randf() < delta * 3.0:
			_spawn(rng.randf_range(text_rect().position.x, text_rect().end.x), -10.0)
		for c in chips:
			c["v"].y += 300.0 * delta
			c["p"] += c["v"] * delta
			c["spin"] += delta * 10.0
			if c["p"].y > BASE_Y - 40 and c["p"].y < BASE_Y - 30 and c["v"].y > 0 and not c["bounced"]:
				c["v"].y *= -0.55
				c["v"].x += rng.randf_range(-40, 40)
				c["bounced"] = true
		chips = chips.filter(func(c): return c["p"].y < SIZE.y + 10)

	func _spawn(x: float, y: float) -> void:
		var cols := [Palette.RED, Palette.BLUE, Palette.GOLD, Palette.MINT]
		chips.append({"p": Vector2(x, y), "v": Vector2(rng.randf_range(-20, 20), rng.randf_range(0, 40)), "spin": rng.randf() * TAU, "bounced": false, "col": cols[rng.randi_range(0, 3)]})

	func draw_over() -> void:
		for c in chips:
			var w := absf(cos(c["spin"])) * 9.0 + 1.0
			draw_rect(Rect2(c["p"].x - w - 1, c["p"].y - 10, w * 2 + 2, 20), Palette.INK)
			draw_rect(Rect2(c["p"].x - w, c["p"].y - 9, w * 2, 18), c["col"])
			if w > 4:
				draw_rect(Rect2(c["p"].x - 2, c["p"].y - 9, 4, 18), Palette.CREAM)
				draw_rect(Rect2(c["p"].x - w, c["p"].y - 1, w * 2, 2), Palette.CREAM)

	func clicked(at: Vector2, _li: int) -> void:
		for i in 6:
			_spawn(at.x + rng.randf_range(-12, 12), at.y - 30)
		sfx("score", -10.0, 1.3)


# 16. Caballero: salta de letra en letra hasta la última y clava una bandera.
class KnightLogo extends LogoBase:
	var _at := -1
	var _hop := 0.0
	var _wait := 0.0
	var _flag := false

	func setup() -> void:
		shadow = Color("#3d4757")
		for l in letters:
			l["col"] = Color("#d9d0bb") if l["i"] < 5 else Palette.GOLD

	func _spot(i: int) -> Vector2:
		if i < 0:
			return Vector2(letters[0]["home"].x - 40, BASE_Y + 30)
		var l: Dictionary = letters[i]
		return l["home"] + l["off"] + Vector2(0, -28)

	func tick(delta: float) -> void:
		for l in letters:
			l["off"] = l["off"].lerp(Vector2.ZERO, minf(1.0, delta * 10.0))
		if _wait > 0.0:
			_wait -= delta
			return
		_hop += delta / 0.38
		if _hop >= 1.0:
			_hop = 0.0
			_at += 1
			if _at < letters.size() and letters[_at]["ch"] == " ":
				_at += 1
			if _at >= letters.size():
				_flag = true
				_wait = 3.0
				_at = -1
			else:
				letters[_at]["off"] = Vector2(0, 4)
				sfx("blip", -14.0, 1.0 + _at * 0.04)

	func draw_over() -> void:
		var a := _spot(_at)
		var nxt := _at + 1
		if nxt < letters.size() and letters[nxt]["ch"] == " ":
			nxt += 1
		var b := _spot(nxt) if nxt < letters.size() else a
		var p := a.lerp(b, _hop) + Vector2(0, -sin(_hop * PI) * 22.0)
		if _wait > 0.0:
			p = _spot(letters.size() - 1)
		_draw_knight(p.round())
		if _flag:
			var f: Vector2 = letters[-1]["home"] + Vector2(16, -36)
			draw_rect(Rect2(f.x, f.y - 20, 1, 20), Palette.INK)
			draw_colored_polygon(PackedVector2Array([f + Vector2(1, -20), f + Vector2(12, -16 + sin(t * 6.0)), f + Vector2(1, -12)]), Palette.RED)

	func _draw_knight(at: Vector2) -> void:
		draw_set_transform(at, 0.0, Vector2(2, 2))
		var p := Vector2.ZERO
		draw_rect(Rect2(p.x - 5, p.y - 12, 10, 12), Palette.INK)
		draw_rect(Rect2(p.x - 4, p.y - 11, 8, 6), Palette.STONE)
		draw_rect(Rect2(p.x - 2, p.y - 9, 5, 1), Palette.INK)
		draw_rect(Rect2(p.x - 4, p.y - 5, 8, 5), Palette.BLUE)
		draw_rect(Rect2(p.x - 1, p.y - 15, 2, 3), Palette.RED)
		draw_line(p + Vector2(5, -6), p + Vector2(11, -14), Palette.CREAM, 1.0)
		draw_set_transform(Vector2.ZERO)

	func clicked(_at: Vector2, _li: int) -> void:
		_wait = 0.0
		_flag = false
		_hop = maxf(_hop, 0.6)


# 17. Glitch: el título se rompe en franjas y separa colores, como una cinta
# de vídeo; al pulsar, se rompe del todo un momento.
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

	func draw_over() -> void:
		var r := text_rect()
		for i in 4:
			if rng.randf() < 0.3 or _big > 0.0:
				var y := rng.randf_range(r.position.y, r.end.y)
				draw_rect(Rect2(r.position.x + rng.randf_range(-20, 20), y, r.size.x, rng.randf_range(1, 3)), Color(Color("#01cdfe"), 0.5))
		for y in range(int(r.position.y - 6), int(r.end.y + 6), 3):
			draw_line(Vector2(r.position.x - 10, y), Vector2(r.end.x + 10, y), Color(0, 0, 0, 0.12), 1.0)

	func clicked(_at: Vector2, _li: int) -> void:
		_big = 0.5
		sfx("scratch", -6.0, 0.6)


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
