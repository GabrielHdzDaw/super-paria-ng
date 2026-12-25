class_name Logos
extends RefCounted
## Logo del menú: SUPER encima y PARIA debajo, con sus dos A convertidas en una
## pareja de ases. El dibujo es siempre el mismo (tools/gen_logo.py); lo que
## cambia al azar en cada arranque es cómo se mueve.

const ALL := [PairLogo, WaveLogo, ShuffleLogo, NeonLogo, BlinkLogo, DropLogo, SquishLogo,
	FloatLogo, PunchLogo, HopLogo, GlitchLogo]

## Para no repetir el del arranque anterior.
static var _last := -1


static func make_random() -> LogoBase:
	var i := randi() % ALL.size()
	if i == _last:
		i = (i + 1) % ALL.size()
	_last = i
	return make(i)


static func make(i: int) -> LogoBase:
	return ALL[posmod(i, ALL.size())].new()


# =============================================================================

class LogoBase extends Control:
	const ART := "res://assets/art/logo/"
	const SIZE := Vector2(640, 144)
	const CENTER := Vector2(320, 68)
	## Pieza y esquina superior izquierda de cada letra (las da gen_logo.py).
	const PIECES := [["0_s", Vector2(250, 3)], ["1_u", Vector2(277, 3)], ["2_p", Vector2(305, 3)],
		["3_e", Vector2(333, 3)], ["4_r", Vector2(358, 3)], ["5_p", Vector2(178, 46)],
		["6_a", Vector2(229, 37)], ["7_r", Vector2(305, 46)], ["8_i", Vector2(361, 46)],
		["9_a", Vector2(386, 37)]]
	## Los dos ases dentro de PIECES.
	const ACES := [6, 9]
	## De atrás adelante: letras grandes, ases y SUPER por encima.
	const DRAW_ORDER := [5, 7, 8, 6, 9, 0, 1, 2, 3, 4]

	## Cada letra: tex, home (centro), off, rot, scale, col (tinte), alpha, i.
	var letters: Array[Dictionary] = []
	var t := 0.0
	var rng := RandomNumberGenerator.new()

	func _init() -> void:
		size = SIZE
		mouse_filter = Control.MOUSE_FILTER_PASS
		rng.randomize()
		for i in PIECES.size():
			var tex: Texture2D = load(ART + PIECES[i][0] + ".png")
			letters.append({"tex": tex, "home": PIECES[i][1] + (tex.get_size() / 2).floor(),
				"off": Vector2.ZERO, "rot": 0.0, "scale": Vector2.ONE, "col": Color.WHITE,
				"alpha": 1.0, "i": i})
		setup()

	# --- para las versiones ---
	func setup() -> void:
		pass

	func tick(_delta: float) -> void:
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
			clicked(event.position, letter_at(event.position))

	## Solo cuentan las letras: el resto deja pasar el ratón a las cartas del menú.
	func _has_point(p: Vector2) -> bool:
		return letter_at(p) >= 0

	func letter_at(p: Vector2) -> int:
		for k in range(DRAW_ORDER.size() - 1, -1, -1):
			var l := letters[DRAW_ORDER[k]]
			var half: Vector2 = l["tex"].get_size() / 2
			if Rect2(l["home"] + l["off"] - half, half * 2).has_point(p):
				return l["i"]
		return -1

	func _draw() -> void:
		for i in DRAW_ORDER:
			draw_letter(letters[i])
		draw_set_transform(Vector2.ZERO)

	func draw_letter(l: Dictionary) -> void:
		if l["alpha"] <= 0.01:
			return
		var tex: Texture2D = l["tex"]
		draw_set_transform((l["home"] + l["off"]).round(), l["rot"], l["scale"])
		draw_texture(tex, -(tex.get_size() / 2).floor(), Color(l["col"], l["alpha"]))

	func sfx(key: String, db := -8.0, pitch := 1.0) -> void:
		Audio.play_sfx(key, db, pitch)


# La pareja: los ases se ponen boca abajo y se destapan uno tras otro, como en
# el juego; al coincidir, dan un salto. Pulsar un as le da la vuelta.
class PairLogo extends LogoBase:
	const CYCLE := 7.0
	var _faces := {}
	var _backs := {}
	var _cycle := 0.0
	var _hop := 0.0

	func setup() -> void:
		for i in ACES:
			_faces[i] = letters[i]["tex"]
			_backs[i] = load(ART + "%d_back.png" % i)
			letters[i]["flip"] = 1.0  # 1 boca arriba, 0 boca abajo
			letters[i]["target"] = 1.0

	func tick(delta: float) -> void:
		var before := _cycle
		_cycle += delta
		if before < 3.0 and _cycle >= 3.0:
			for i in ACES:
				letters[i]["target"] = 0.0
		if before < 4.2 and _cycle >= 4.2:
			letters[ACES[0]]["target"] = 1.0
		if before < 4.9 and _cycle >= 4.9:
			letters[ACES[1]]["target"] = 1.0
		if before < 5.3 and _cycle >= 5.3 and _is_pair():
			_hop = 0.4
		if _cycle >= CYCLE:
			_cycle = 0.0
		_hop = maxf(0.0, _hop - delta)
		var h := sin(clampf(_hop / 0.4, 0.0, 1.0) * PI)
		for i in ACES:
			var l := letters[i]
			l["flip"] = move_toward(l["flip"], l["target"], delta * 5.0)
			var turn := cos((1.0 - l["flip"]) * PI)
			l["tex"] = _faces[i] if turn > 0.0 else _backs[i]
			l["scale"] = Vector2(maxf(absf(turn), 0.03), 1.0) * (1.0 + h * 0.08)
			l["off"] = Vector2(0, -sin(l["flip"] * PI) * 6.0 - h * 8.0)

	func _is_pair() -> bool:
		return ACES.all(func(i): return letters[i]["target"] == 1.0)

	func clicked(_at: Vector2, li: int) -> void:
		if li not in ACES:
			return
		_cycle = 0.0
		letters[li]["target"] = 1.0 - letters[li]["target"]
		if _is_pair():
			_hop = 0.4
			sfx("match", -6.0)
		else:
			sfx("flip", -4.0)


# Ola clásica: las letras suben y bajan; al pulsar una, salta.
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


# Barajado: las letras se mezclan como un mazo y caen en su sitio.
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


# Neón: las letras parpadean como tubos; al pulsar, apagón.
class NeonLogo extends LogoBase:
	const OFF := Color(0.35, 0.3, 0.45)
	var _out := -1
	var _blackout := 0.0

	func tick(delta: float) -> void:
		_blackout = maxf(0.0, _blackout - delta)
		if rng.randf() < delta * 0.8:
			_out = rng.randi_range(0, letters.size() - 1)
		elif rng.randf() < delta * 2.0:
			_out = -1
		for l in letters:
			var flick: bool = l["i"] == _out and fmod(t * 23.0, 1.0) < 0.5
			var on := not flick and (_blackout <= 0.0 or (_blackout < 0.4 and fmod(_blackout * 30.0, 1.0) < 0.5))
			l["col"] = Color.WHITE if on else OFF

	func clicked(_at: Vector2, _li: int) -> void:
		_blackout = 0.9
		sfx("scratch", -10.0, 1.6)


# Bombillas: las letras se encienden una tras otra como una marquesina.
class BlinkLogo extends LogoBase:
	var _fast := 0.0

	func tick(delta: float) -> void:
		_fast = maxf(0.0, _fast - delta)
		var speed := 18.0 if _fast > 0.0 else 6.0
		var head := int(t * speed) % (letters.size() + 3)
		for l in letters:
			var lit := absi(l["i"] - head) <= 1
			l["col"] = Color.WHITE if lit else Color(0.72, 0.68, 0.78)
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
		for l in letters:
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


# Ingravidez: las letras flotan y giran despacio; al pulsar una, sube y vuelve.
class FloatLogo extends LogoBase:
	func setup() -> void:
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

	func tick(delta: float) -> void:
		_punch = maxf(0.0, _punch - delta)
		if rng.randf() < delta * 0.15:
			_punch = 0.6
		var s := 1.0 + sin(clampf(_punch / 0.6, 0.0, 1.0) * PI) * 0.12
		for l in letters:
			l["scale"] = Vector2(s, s)
			l["off"] = (l["home"] - CENTER) * (s - 1.0)

	func clicked(_at: Vector2, _li: int) -> void:
		_punch = 0.6
		sfx("score", -6.0)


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

	func tick(delta: float) -> void:
		_big = maxf(0.0, _big - delta)
		var g := 1.0 if (rng.randf() < 0.06 or _big > 0.0) else 0.0
		for l in letters:
			l["off"] = Vector2(rng.randf_range(-6, 6) * g * (2.0 if _big > 0.0 else 1.0), 0)
			l["col"] = Color.WHITE if g == 0.0 else (Color("#ff71ce") if l["i"] % 2 == 0 else Color("#01cdfe"))

	func clicked(_at: Vector2, _li: int) -> void:
		_big = 0.5
		sfx("scratch", -6.0, 0.6)
