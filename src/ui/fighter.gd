class_name Fighter
extends Avatar
## Un personaje de medio cuerpo sentado a la mesa: el tuyo, un rival o un
## jefe. Se dibuja con las mismas piezas que el retrato (Avatar), pero con
## brazos, gestos y caras que cambian: react("happy"), react("angry")...
## Los jefes pueden llevar una cabeza que no es humana (spec["head"]).

const BASE := Vector2(72, 58)
## Dónde cae el retrato de 48x48 dentro del dibujo.
const ORIGIN := Vector2(12, 9)
## Fotogramas por segundo del dibujo: a saltos, como un sprite, y más barato.
const FPS := 15.0

## Cada humor: cara (ojos, cejas, boca), brazos y cómo se mueve. Los brazos
## son [codo, mano] del brazo de dentro (el que da a la mesa) y del de fuera,
## en coordenadas del retrato y pensados para quien está a la izquierda.
const REST := [Vector2(43, 45), Vector2(37, 46), Vector2(5, 45), Vector2(11, 46)]
const MOODS := {
	"idle": {"arms": REST, "move": "breathe"},
	"worried": {"brows": "worried", "mouth": "wavy", "arms": REST, "move": "tremble", "mark": "sweat"},
	"happy": {"eyes": "happy", "brows": "up", "mouth": "grin",
		"arms": [Vector2(46, 41), Vector2(47, 27), Vector2(5, 45), Vector2(11, 46)], "move": "bounce"},
	"cheer": {"eyes": "happy", "brows": "up", "mouth": "shout",
		"arms": [Vector2(48, 32), Vector2(49, 16), Vector2(0, 32), Vector2(-1, 16)], "move": "jump", "mark": "stars"},
	"laugh": {"eyes": "happy", "brows": "none", "mouth": "shout",
		"arms": [Vector2(46, 40), Vector2(55, 34), Vector2(5, 45), Vector2(11, 46)], "move": "bounce", "mark": "ha"},
	"smug": {"eyes": "half", "brows": "up", "mouth": "smirk",
		"arms": [Vector2(43, 45), Vector2(28, 44), Vector2(5, 45), Vector2(20, 46)], "move": "breathe"},
	"sad": {"eyes": "down", "brows": "worried", "mouth": "frown",
		"arms": [Vector2(43, 44), Vector2(35, 35), Vector2(5, 44), Vector2(13, 35)], "move": "droop", "mark": "sweat"},
	"shock": {"eyes": "wide", "brows": "worried", "mouth": "open",
		"arms": [Vector2(47, 34), Vector2(37, 18), Vector2(1, 34), Vector2(11, 18)], "move": "tremble", "mark": "sweat"},
	"angry": {"eyes": "", "brows": "angry", "mouth": "frown",
		"arms": [Vector2(46, 43), Vector2(41, 45), Vector2(2, 43), Vector2(7, 45)], "move": "tremble", "mark": "vein"},
	"furious": {"eyes": "", "brows": "angry", "mouth": "teeth",
		"arms": [Vector2(48, 37), Vector2(45, 28), Vector2(0, 37), Vector2(3, 28)], "move": "shake", "mark": "steam", "flush": 0.45},
	"beaten": {"eyes": "cross", "brows": "worried", "mouth": "wavy",
		"arms": [Vector2(43, 46), Vector2(35, 47), Vector2(5, 46), Vector2(13, 47)], "move": "droop"},
}
## Cabezas que no son una cara: no llevan pelo, sombrero ni barba.
const HEADS := ["clock", "ghost", "mirror", "cloud", "sun", "card", "dog", "hood"]

var mood := "idle"
## Humor al que vuelve cuando se le pasa el gesto.
var rest := "idle"
## true si está a la derecha de la mesa: los brazos y las marcas van al revés.
var mirrored := false
var _left := 0.0
var _clock := randf() * 10.0
var _frame := 0.0
var _arms: Array = REST.duplicate()
var _head := Vector2.ZERO
var _body := Vector2.ZERO
var _flush := 0.0


static func seat(p_spec: Dictionary, right := false, p_px := 2.0) -> Fighter:
	var f := Fighter.new()
	f.spec = p_spec
	f.kind = "fighter"
	f.mirrored = right
	f.px = p_px
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.custom_minimum_size = BASE * p_px
	f.size = f.custom_minimum_size
	return f


## Hace un gesto y, pasado un rato, vuelve a su humor de reposo.
func react(p_mood: String, seconds := 1.4) -> void:
	if rest == "beaten" or rest == "cheer":
		return  # la mesa ya ha terminado: se queda como está
	mood = p_mood
	_left = seconds
	_clock = 0.0
	queue_redraw()


## Cambia el humor de reposo (nervioso con poco tiempo, final de la mesa...).
func settle(p_mood: String) -> void:
	if rest == p_mood:
		return
	rest = p_mood
	if _left <= 0.0 or p_mood in ["beaten", "cheer"]:
		mood = p_mood
		_left = 0.0
		_clock = 0.0


func _process(delta: float) -> void:
	_clock += delta
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			mood = rest
			_clock = 0.0
	_frame += delta
	if _frame < 1.0 / FPS:
		return
	_pose(minf(_frame, 0.2))
	_frame = 0.0
	queue_redraw()


func _pose(delta: float) -> void:
	var m: Dictionary = MOODS[mood]
	var t := _clock
	var arms: Array = (m["arms"] as Array).duplicate()
	_head = Vector2.ZERO
	_body = Vector2.ZERO
	match m["move"]:
		"breathe":
			_head.y = 1.0 if sin(t * 2.4) > 0.3 else 0.0
		"bounce":
			_head.y = -2.0 * absf(sin(t * 9.0))
			arms[1] += Vector2(0, -3.0 * absf(sin(t * 9.0)))
		"jump":
			var up := absf(sin(t * 7.0))
			_body.y = -4.0 * up
			arms[1] += Vector2(sin(t * 14.0) * 2.0, 0)
			arms[3] += Vector2(sin(t * 14.0) * 2.0, 0)
		"droop":
			_head.y = 3.0
			_head.x = 1.0 if sin(t * 3.0) > 0.0 else 0.0
		"tremble":
			_head.x = 1.0 if fmod(t, 0.16) < 0.08 else 0.0
		"shake":
			_head = Vector2(1.0 if fmod(t, 0.14) < 0.07 else -1.0, 0)
			var beat := 3.0 if fmod(t, 0.28) < 0.14 else 0.0
			arms[1] += Vector2(0, beat)
			arms[3] += Vector2(0, 3.0 - beat)
	for i in 4:
		_arms[i] = (_arms[i] as Vector2).lerp(arms[i], 1.0 - pow(0.0002, delta * 2.0))
	_flush = move_toward(_flush, m.get("flush", 0.0), delta * 2.0)


# --- Dibujo ----------------------------------------------------------------------

func _at(offset: Vector2) -> void:
	draw_set_transform((ORIGIN + offset).round() * px, 0.0, Vector2(px, px))


## La piel se enciende cuando se enfada mucho.
func _col(k: String) -> Color:
	var c := super(k)
	return c.lerp(C_RED, _flush) if k == "skin" and _flush > 0.0 else c


func _draw() -> void:
	var m: Dictionary = MOODS[mood]
	var head: String = spec.get("head", "")
	_at(_body + _head)
	if not HEADS.has(head):
		_draw_hair_back()
	_at(_body)
	_draw_torso()
	_at(_body + _head)
	if HEADS.has(head):
		_draw_head(head)
	else:
		_draw_face()
		if head == "split":
			_split_face()
	_draw_eyes(_eyes_for(m))
	if not (HEADS.has(head) and m.get("brows", "none") == "up"):
		_draw_brows(m.get("brows", spec.get("brows", "none")))
	if not HEADS.has(head):
		_draw_beard()
	_draw_mouth(m.get("mouth", spec.get("mouth", "smile")))
	if not HEADS.has(head):
		_draw_hair_top()
		_draw_hat()
	var extra: String = spec.get("extra", "none")
	if extra != "crystal" and (extra not in ["pipe", "cig"] or mood in ["idle", "smug"]):
		_draw_extra()
	if spec.has("emblem"):
		# en la frente de la capucha
		draw_texture_rect(load(spec["emblem"]), Rect2(17, 1, 15, 13), false)
	_at(_body)
	_draw_arm(_arms[2], _arms[3], Vector2(9, 41))
	_draw_arm(_arms[0], _arms[1], Vector2(38, 41))
	_at(Vector2.ZERO)
	_draw_counter()
	if extra == "crystal":
		_draw_extra()  # apoyada en la mesa
	_at(_body + _head)
	_draw_mark(m.get("mark", ""))


## Gafas, gafas de sol y visor no se quitan: la emoción va en cejas y boca.
func _eyes_for(m: Dictionary) -> String:
	var own: String = spec.get("eyes", "dot")
	var want: String = m.get("eyes", "")
	if own in ["shades", "visor"]:
		return own
	if own == "glasses":
		return "glasses" if want in ["", "wide"] else "glasses_" + want
	if want == "":
		# de vez en cuando, parpadea
		return "shut" if mood == "idle" and fmod(_clock, 3.7) > 3.55 else own
	return want


func _draw_eyes(eyes: String) -> void:
	if eyes.begins_with("glasses_"):
		for ex in [19, 28]:
			draw_rect(Rect2(ex - 3, 20, 7, 7), INK, false, 1.0)
		_r(23, 22, 2, 1, INK)
		eyes = eyes.trim_prefix("glasses_")
	match eyes:
		"happy":
			for ex in [19, 28]:
				_r(ex - 2, 24, 1, 1, INK)
				_r(ex - 1, 23, 1, 1, INK)
				_r(ex, 22, 1, 1, INK)
				_r(ex + 1, 23, 1, 1, INK)
				_r(ex + 2, 24, 1, 1, INK)
		"shut":
			for ex in [19, 28]:
				_r(ex - 1, 24, 3, 1, INK)
		"half":
			for ex in [19, 28]:
				_r(ex - 2, 22, 5, 1, INK)
				_r(ex - 1, 23, 3, 2, C_CREAM)
				_r(ex + (-1 if mirrored else 1), 23, 1, 2, INK)
		"down":
			for ex in [19, 28]:
				_r(ex - 1, 22, 3, 4, C_CREAM)
				_r(ex, 24, 2, 2, INK)
				_r(ex - 1, 22, 3, 1, INK)
		"cross":
			for ex in [19, 28]:
				for k in 5:
					_r(ex - 2 + k, 21 + k, 1, 1, INK)
					_r(ex + 2 - k, 21 + k, 1, 1, INK)
		_:
			super(eyes)


func _draw_brows(brows: String) -> void:
	match brows:
		"worried":
			_ln(16, 20, 21, 18, INK)
			_ln(26, 18, 31, 20, INK)
		"angry":
			# más gruesas que en el retrato, para que se lean de lejos
			for k in 6:
				_r(16 + k, 18 + k / 2, 1, 2, INK)
				_r(31 - k, 18 + k / 2, 1, 2, INK)
		_:
			super(brows)


func _draw_mouth(mouth: String) -> void:
	match mouth:
		"frown":
			_r(20, 33, 1, 1, INK)
			_r(21, 32, 6, 1, INK)
			_r(27, 33, 1, 1, INK)
		"shout":
			_r(20, 29, 9, 1, INK)
			_r(19, 30, 11, 3, INK)
			_r(20, 33, 9, 1, INK)
			_r(21, 34, 7, 1, INK)
			_r(20, 30, 9, 1, C_CREAM)
			_r(20, 31, 9, 2, C_MAROON)
			_r(21, 33, 7, 1, C_PINK)
		"teeth":
			_r(19, 29, 11, 5, INK)
			_r(20, 30, 9, 3, C_CREAM)
			for k in [22, 25, 27]:
				_r(k, 30, 1, 3, INK)
			_r(20, 31, 9, 1, INK)
		"wavy":
			for k in 8:
				_r(20 + k, 31 + (k / 2) % 2, 1, 1, INK)
		_:
			super(mouth)


## Hombros más anchos que los del retrato, para que salgan los brazos.
func _draw_torso() -> void:
	var body := _col("body")
	_r(9, 38, 30, 1, INK)
	_r(7, 39, 34, 7, INK)
	_r(9, 39, 30, 1, body)
	_r(8, 40, 32, 6, body)
	_r(8, 40, 1, 6, body.lightened(0.2))
	_draw_collar()
	if not HEADS.has(spec.get("head", "")):
		_box(20, 34, 8, 6, _col("skin"))


func _flip(p: Vector2) -> Vector2:
	return Vector2(48 - p.x, p.y) if mirrored else p


## Brazo de dos tramos a base de cuadros, con la mano al final.
func _draw_arm(elbow: Vector2, hand: Vector2, shoulder: Vector2) -> void:
	var a := _flip(shoulder)
	var b := _flip(elbow)
	var c := _flip(hand)
	var sleeve := _col("body").darkened(0.12)
	var pts: Array[Vector2] = []
	for seg in [[a, b], [b, c]]:
		var n := maxi(1, int((seg[0] as Vector2).distance_to(seg[1])))
		for i in n + 1:
			pts.append((seg[0] as Vector2).lerp(seg[1], float(i) / n).round())
	for p in pts:
		_r(p.x - 3, p.y - 3, 6, 6, INK)
	for p in pts:
		_r(p.x - 2, p.y - 2, 4, 4, sleeve)
	var h := c.round()
	_r(h.x - 3, h.y - 4, 7, 7, INK)
	_r(h.x - 4, h.y - 3, 9, 5, INK)
	var skin := Color(spec["glove"]) if spec.has("glove") else _col("skin")
	_r(h.x - 3, h.y - 3, 7, 5, skin)
	_r(h.x - 2, h.y - 1, 1, 3, skin.darkened(0.25))
	_r(h.x + 1, h.y - 1, 1, 3, skin.darkened(0.25))


## El borde de la mesa: corta el cuerpo por abajo.
func _draw_counter() -> void:
	_r(-10, 45, 68, 4, INK)
	_r(-9, 46, 66, 1, Color("#c9762a"))
	_r(-9, 47, 66, 1, Color("#7a4632"))


func _draw_mark(mark: String) -> void:
	var side := -1.0 if mirrored else 1.0
	var at := func(x: float) -> float: return 24.0 + side * x
	match mark:
		"sweat":
			var y := 13.0 + fmod(_clock * 9.0, 7.0)
			var x: float = at.call(15)
			_r(x - 1, y, 3, 4, INK)
			_r(x, y - 1, 1, 1, INK)
			_r(x, y, 1, 3, C_CYAN)
		"vein":
			var x: float = at.call(13)
			var big := 1.0 if fmod(_clock, 0.4) < 0.2 else 0.0
			for p in [Vector2(-3, -1), Vector2(1, -1), Vector2(-3, 2), Vector2(1, 2)]:
				_r(x + p.x, 5 + p.y - big, 3, 1, C_RED)
			for p in [Vector2(-1, -3), Vector2(1, -3), Vector2(-1, 2), Vector2(1, 2)]:
				_r(x + p.x, 5 + p.y - big, 1, 3, C_RED)
		"steam":
			for s in [-1, 1]:
				var k := fmod(_clock * 2.2 + (0.5 if s > 0 else 0.0), 1.0)
				var x: float = 24.0 + s * (13.0 + k * 7.0)
				var w: float = 3.0 + roundf(k * 3.0)
				draw_rect(Rect2(roundf(x - w / 2), roundf(9.0 - k * 7.0), w, w), Color(C_CREAM, 1.0 - k))
		"stars":
			for i in 3:
				var a := _clock * 3.0 + i * TAU / 3.0
				var p := Vector2(24 + cos(a) * 22.0, 4 + sin(a) * 6.0).round()
				_r(p.x - 1, p.y, 3, 1, C_GOLD)
				_r(p.x, p.y - 1, 1, 3, C_GOLD)
		"ha":
			for i in 2:
				var k := fmod(_clock * 1.6 + i * 0.5, 1.0)
				_ha(Vector2(at.call(14.0 + i * 6.0) - 3, 8.0 - k * 10.0).round(), Color(C_CREAM, 1.0 - k * k))


## La risa en píxeles: JA en español, HA en los demás idiomas.
func _ha(p: Vector2, c: Color) -> void:
	var rows := ["#.#.###", "#.#.#.#", "###.###", "#.#.#.#", "#.#.#.#"]
	if TranslationServer.get_locale().begins_with("es"):
		rows = ["..#.###", "..#.#.#", "..#.###", "#.#.#.#", "###.#.#"]
	for y in 5:
		var row: String = rows[y]
		for x in 7:
			if row[x] == "#":
				_r(p.x + x, p.y + y, 1, 1, c)


# --- Cabezas de los jefes ------------------------------------------------------------

func _split_face() -> void:
	# media cara de otro color, siguiendo el contorno
	var other := Color(spec.get("skin2", "#d9363e"))
	for y in range(13, 37):
		var t := (y + 0.5 - 24.5) / 12.5
		var hw := 11.0 * sqrt(maxf(0.0, 1.0 - t * t))
		_r(24, y, maxi(0, roundi(24 + hw) - 25), 1, other)


func _draw_head(head: String) -> void:
	var skin := _col("skin")
	match head:
		"clock":
			_box(21, 0, 7, 5, C_GOLD)
			_ell(8, 4, 40, 38, C_GOLD)
			_ell(11, 7, 37, 35, skin)
			for i in 12:
				var a := i * TAU / 12.0
				_r(roundf(24 + sin(a) * 11.0), roundf(20.5 - cos(a) * 11.5), 1, 1, INK)
			# el minutero, de nariz: gira más deprisa que un reloj normal
			var m := _clock * 1.5
			_ln(24, 27, roundi(24 + sin(m) * 5.0), roundi(27 - cos(m) * 5.0), C_RED)
		"ghost":
			_ell(9, 3, 39, 45, skin, true, -1000, 25)
			_r(9, 25, 31, 16, INK)
			_r(10, 25, 29, 15, skin)
			for k in 4:
				_r(12 + k * 7, 38 + (int(_clock * 4.0) + k) % 2, 4, 4, INK)
			_r(12, 14, 2, 8, skin.lightened(0.6))
		"mirror":
			_ell(8, 1, 40, 40, C_GOLD)
			_ell(11, 4, 37, 37, skin)
			for k in 8:
				_r(17 - k / 2, 8 + k, 3, 1, skin.lightened(0.6))
				_r(35 - k / 2, 26 + k, 2, 1, skin.lightened(0.5))
		"cloud":
			var drift := roundf(sin(_clock * 1.5))
			for c in [[4 + drift, 12, 22], [26 - drift, 10, 20], [12, 2, 24], [8, 20, 18], [22, 20, 18]]:
				_ell(c[0], c[1], c[0] + c[2], c[1] + 18, skin)
			for c in [[4 + drift, 12, 22], [26 - drift, 10, 20], [12, 2, 24], [8, 20, 18], [22, 20, 18]]:
				_ell(c[0] + 1, c[1] + 1, c[0] + c[2] - 1, c[1] + 17, skin, false)
		"sun":
			for i in 12:
				var a := i * TAU / 12.0 + _clock * 0.4
				var d := 18.0 + (2.0 if i % 2 == 0 else 0.0)
				var p := Vector2(24 + cos(a) * d, 21 + sin(a) * d).round()
				_box(int(p.x) - 2, int(p.y) - 2, 5, 5, Color("#f2853a"))
			_ell(9, 6, 39, 37, skin)
		"card":
			_box(10, 2, 28, 36, C_CREAM)
			_r(12, 5, 3, 3, C_RED)
			_r(13, 4, 1, 5, C_RED)
			_r(33, 32, 3, 3, C_RED)
			_r(34, 31, 1, 5, C_RED)
		"dog":
			_box(6, 10, 9, 20, skin.darkened(0.35))
			_box(33, 10, 9, 20, skin.darkened(0.35))
			_ell(11, 6, 37, 36, skin)
			_ell(16, 24, 32, 37, C_CREAM)
			_box(21, 24, 7, 4, INK)
			_box(12, 4, 24, 6, _col("hat_col"))
			_r(8, 9, 32, 3, INK)
		"hood":
			_ell(9, 3, 39, 42, skin)
			_ell(13, 10, 35, 37, INK)
			# solo se le ven los ojos y la boca
			_ell(14, 11, 34, 36, Color("#3d2a52"), false)
