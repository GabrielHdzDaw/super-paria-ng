class_name Avatar
extends Control
## Tu personaje, montado por piezas: piel, peinado, color de pelo, ojos,
## cejas, boca, sombrero, ropa, cuello y complemento. Se dibuja en píxeles a
## cualquier escala: retrato (48x48) o figurita del mapa (12x20, «walker»).
## Se guarda en Session.settings["avatar"].

const SKINS := ["#f0b089", "#e8b090", "#d99a6c", "#c98a5c", "#a86a44", "#7a4632", "#fff3d9", "#8af0c8"]
const COLORS := ["#140b1f", "#7a4632", "#c9762a", "#ffcc4d", "#fff3d9", "#d9363e", "#e0468f", "#ff86b0",
	"#a74fb0", "#6e2f8a", "#3d5ad6", "#6fd6ff", "#22b5a5", "#8af0c8", "#8b8579", "#f2853a"]

## Piezas y sus opciones (en el editor salen por este orden).
const PARTS := {
	"skin": SKINS,
	"hair_style": ["short", "long", "bun", "spiky", "bald", "afro", "slick", "bob"],
	"hair": COLORS,
	"eyes": ["dot", "wide", "glasses", "shades", "closed", "visor"],
	"brows": ["none", "angry", "up"],
	"mouth": ["smile", "grin", "open", "flat", "smirk", "red"],
	"hat": ["none", "cap", "beret", "top", "headset", "turban", "bandana"],
	"hat_col": COLORS,
	"body": COLORS,
	"collar": ["none", "shirt", "tie", "ruff", "scarf"],
	"extra": ["none", "earring", "chain", "star", "flower", "phone", "plaster"],
	"bg": COLORS,
}
const PART_NAMES := {
	"skin": "PIEL", "hair_style": "PEINADO", "hair": "COLOR DE PELO", "eyes": "OJOS", "brows": "CEJAS",
	"mouth": "BOCA", "hat": "SOMBRERO", "hat_col": "COLOR DEL SOMBRERO", "body": "ROPA",
	"collar": "CUELLO", "extra": "COMPLEMENTO", "bg": "FONDO",
}
const OPTION_NAMES := {
	"short": "CORTO", "long": "LARGO", "bun": "MOÑO", "spiky": "PINCHOS", "bald": "CALVO", "afro": "AFRO",
	"slick": "TUPE", "bob": "MELENITA", "dot": "NORMALES", "wide": "ABIERTOS", "glasses": "GAFAS",
	"shades": "GAFAS DE SOL", "closed": "CERRADOS", "visor": "VISOR", "none": "NADA", "angry": "ENFADADAS",
	"up": "ARQUEADAS", "smile": "SONRISA", "grin": "DIENTES", "open": "ABIERTA", "flat": "SERIA",
	"smirk": "PICARA", "red": "PINTADA", "cap": "GORRA", "beret": "BOINA", "top": "CHISTERA",
	"headset": "CASCOS", "turban": "TURBANTE", "bandana": "PAÑUELO", "shirt": "CAMISA", "tie": "CORBATA",
	"ruff": "GORGUERA", "scarf": "BUFANDA", "earring": "PENDIENTE", "chain": "CADENA", "star": "ESTRELLA",
	"flower": "FLOR", "phone": "MOVIL", "plaster": "TIRITA",
}

## Personajes ya hechos.
const PRESETS := [
	{"name": "SUPER PARIA", "skin": "#f0b089", "hair_style": "spiky", "hair": "#fff3d9", "eyes": "visor", "brows": "angry",
		"mouth": "smirk", "hat": "none", "hat_col": "#d9363e", "body": "#d9363e", "collar": "scarf", "extra": "none", "bg": "#3d5ad6"},
	{"name": "LA NOVATA", "skin": "#e8b090", "hair_style": "bob", "hair": "#7a4632", "eyes": "wide", "brows": "up",
		"mouth": "grin", "hat": "none", "hat_col": "#ffcc4d", "body": "#22b5a5", "collar": "shirt", "extra": "plaster", "bg": "#ffcc4d"},
	{"name": "EL MAÑAS", "skin": "#c98a5c", "hair_style": "short", "hair": "#140b1f", "eyes": "dot", "brows": "none",
		"mouth": "smile", "hat": "cap", "hat_col": "#3d5ad6", "body": "#f2853a", "collar": "none", "extra": "phone", "bg": "#8af0c8"},
	{"name": "LA REINA DEL TUTE", "skin": "#f0b089", "hair_style": "bun", "hair": "#8b8579", "eyes": "glasses", "brows": "up",
		"mouth": "red", "hat": "none", "hat_col": "#a74fb0", "body": "#6e2f8a", "collar": "ruff", "extra": "earring", "bg": "#e0468f"},
	{"name": "EL ELEGANTE", "skin": "#a86a44", "hair_style": "slick", "hair": "#140b1f", "eyes": "shades", "brows": "none",
		"mouth": "smirk", "hat": "top", "hat_col": "#140b1f", "body": "#140b1f", "collar": "tie", "extra": "chain", "bg": "#c9762a"},
	{"name": "LA DJ", "skin": "#7a4632", "hair_style": "afro", "hair": "#e0468f", "eyes": "closed", "brows": "none",
		"mouth": "smile", "hat": "headset", "hat_col": "#140b1f", "body": "#a74fb0", "collar": "none", "extra": "star", "bg": "#6fd6ff"},
]

const INK := Color("#140b1f")
const C_CREAM := Color("#fff3d9")
const C_CYAN := Color("#6fd6ff")
const C_GOLD := Color("#ffcc4d")
const C_MAROON := Color("#8a1c3c")
const C_MINT := Color("#8af0c8")
const C_PINK := Color("#ff86b0")
const C_RED := Color("#d9363e")
const C_STONE := Color("#8b8579")

var spec: Dictionary = {}
## "portrait" (48x48) o "walker" (12x20, figurita del mapa).
var kind := "portrait"
var px := 1.0
## Animación de andar del walker.
var walking := false
var _t := 0.0


static func make(p_spec: Dictionary, p_kind := "portrait", p_px := 1.0) -> Avatar:
	var a := Avatar.new()
	a.spec = p_spec
	a.kind = p_kind
	a.px = p_px
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base := Vector2(48, 48) if p_kind == "portrait" else Vector2(12, 20)
	a.custom_minimum_size = base * p_px
	a.size = a.custom_minimum_size
	return a


## El tuyo (de la partida guardada), o el primero de los hechos.
static func current() -> Dictionary:
	var session := _session()
	var s: Variant = session.settings.get("avatar", {}) if session else {}
	if s is Dictionary and not (s as Dictionary).is_empty():
		return normalize(s)
	return normalize(PRESETS[0])


static func save(s: Dictionary) -> void:
	var session := _session()
	session.settings["avatar"] = normalize(s)
	session.save_settings()


## Session sin nombrarla (los tests cargan esta clase sin autoloads).
static func _session() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("/root/Session") if tree else null


## Completa las piezas que falten y quita las que no existan.
static func normalize(s: Dictionary) -> Dictionary:
	var out := {}
	for k in PARTS:
		var opts: Array = PARTS[k]
		out[k] = s[k] if s.has(k) and opts.has(s[k]) else PRESETS[0][k]
	out["name"] = s.get("name", "")
	return out


## Mezcla piezas al azar (botón ALEATORIO).
static func random_spec(rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	for k in PARTS:
		var opts: Array = PARTS[k]
		out[k] = opts[rng.randi() % opts.size()]
	# que no quede demasiado recargado: sombrero y complemento, a veces nada
	if rng.randf() < 0.4:
		out["hat"] = "none"
	if rng.randf() < 0.4:
		out["extra"] = "none"
	out["name"] = ""
	return out


func _process(delta: float) -> void:
	if walking or kind == "walker":
		_t += delta
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(px, px))
	if kind == "walker":
		_draw_walker()
	else:
		_draw_portrait()


# --- primitivas en píxeles -------------------------------------------------------

func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)


## Elipse rellena por filas (sin antialias), con contorno de tinta.
func _ell(x0: int, y0: int, x1: int, y1: int, c: Color, outline := true, from_y := -1000, to_y := 1000) -> void:
	var cx := (x0 + x1) / 2.0
	var cy := (y0 + y1) / 2.0
	var rx := (x1 - x0) / 2.0
	var ry := (y1 - y0) / 2.0
	for y in range(y0, y1 + 1):
		if y < from_y or y > to_y:
			continue
		var t := (y + 0.5 - cy) / ry
		if absf(t) > 1.0:
			continue
		var hw := rx * sqrt(1.0 - t * t)
		var a := roundi(cx - hw)
		var b := roundi(cx + hw)
		if outline:
			_r(a, y, b - a, 1, INK)
			_r(a + 1, y, maxi(0, b - a - 2), 1, c)
		else:
			_r(a, y, b - a, 1, c)
	if outline:
		# tapas de arriba y abajo
		var top := maxi(y0, from_y)
		var bot := mini(y1, to_y)
		var t2 := (top + 0.5 - cy) / ry
		if absf(t2) <= 1.0:
			var hw2 := rx * sqrt(1.0 - t2 * t2)
			_r(roundi(cx - hw2), top, roundi(2 * hw2), 1, INK)
		var t3 := (bot + 0.5 - cy) / ry
		if absf(t3) <= 1.0 and bot == y1:
			var hw3 := rx * sqrt(1.0 - t3 * t3)
			_r(roundi(cx - hw3), bot, roundi(2 * hw3), 1, INK)


func _box(x: int, y: int, w: int, h: int, c: Color) -> void:
	_r(x, y, w, h, INK)
	_r(x + 1, y + 1, w - 2, h - 2, c)


func _col(k: String) -> Color:
	return Color(spec.get(k, "#ffffff"))


# --- retrato -------------------------------------------------------------------------

func _draw_portrait() -> void:
	var bg := _col("bg")
	_r(0, 0, 48, 48, INK)
	_r(1, 1, 46, 46, bg.darkened(0.35))
	for k in range(0, 68, 4):
		draw_line(Vector2(k, 1), Vector2(k - 20, 47), bg.darkened(0.25))
	var skin := _col("skin")
	var hair := _col("hair")
	var style: String = spec.get("hair_style", "short")
	# pelo de detrás
	match style:
		"long":
			_box(10, 10, 28, 38, hair)
		"bun":
			_ell(17, 2, 31, 14, hair)
		"bob":
			_box(11, 8, 26, 26, hair)
		"afro":
			_ell(6, 2, 42, 28, hair)
	# cuerpo
	var body := _col("body")
	_box(8, 38, 32, 14, body)
	match spec.get("collar", "none"):
		"shirt":
			for k in 6:
				_r(18 + k, 38 + k, 12 - 2 * k, 1, C_CREAM)
		"tie":
			_box(22, 38, 4, 10, C_RED)
		"ruff":
			for k in range(10, 38, 4):
				_ell(k, 35, k + 6, 41, C_CREAM)
		"scarf":
			_box(12, 35, 24, 6, _col("hat_col"))
			_box(26, 38, 5, 10, _col("hat_col"))
	_box(20, 34, 8, 6, skin)
	# cara
	_ell(13, 12, 35, 37, skin)
	# ojos
	var eyes: String = spec.get("eyes", "dot")
	match eyes:
		"shades":
			_r(15, 21, 19, 5, INK)
			_r(16, 22, 4, 1, C_CYAN)
			_r(27, 22, 4, 1, C_CYAN)
		"glasses":
			for ex in [19, 28]:
				draw_rect(Rect2(ex - 3, 20, 7, 7), INK, false, 1.0)
				_r(ex - 1, 22, 2, 3, INK)
			_r(23, 22, 2, 1, INK)
		"closed":
			for ex in [19, 28]:
				_r(ex - 2, 23, 1, 1, INK)
				_r(ex - 1, 24, 3, 1, INK)
				_r(ex + 2, 23, 1, 1, INK)
		"wide":
			for ex in [19, 28]:
				_ell(ex - 3, 20, ex + 3, 27, C_CREAM)
				_r(ex - 1, 22, 3, 3, INK)
		"visor":
			_box(13, 20, 23, 7, _col("hat_col").lerp(C_MINT, 0.5))
			_r(15, 22, 19, 1, C_CREAM)
		_:
			for ex in [19, 28]:
				_r(ex - 1, 22, 3, 4, C_CREAM)
				_r(ex, 23, 2, 3, INK)
	match spec.get("brows", "none"):
		"angry":
			draw_line(Vector2(16, 19), Vector2(21, 21), INK)
			draw_line(Vector2(31, 19), Vector2(26, 21), INK)
		"up":
			draw_line(Vector2(16, 19), Vector2(21, 18), INK)
			draw_line(Vector2(26, 18), Vector2(31, 19), INK)
	_r(17, 29, 1, 1, C_PINK)
	_r(30, 29, 1, 1, C_PINK)
	match spec.get("mouth", "smile"):
		"smile":
			_r(21, 31, 1, 1, C_MAROON)
			_r(22, 32, 4, 1, C_MAROON)
			_r(26, 31, 1, 1, C_MAROON)
		"grin":
			_r(20, 30, 9, 4, INK)
			_r(21, 31, 7, 2, C_CREAM)
		"open":
			_ell(21, 29, 26, 34, C_MAROON)
		"flat":
			_r(21, 31, 6, 1, INK)
		"smirk":
			draw_line(Vector2(21, 31), Vector2(27, 30), INK)
		"red":
			_ell(21, 29, 27, 33, C_RED)
	# pelo de arriba
	match style:
		"short", "long", "bun":
			_ell(12, 7, 36, 27, hair, true, -1000, 17)
		"bob":
			_ell(12, 7, 36, 27, hair, true, -1000, 17)
			_r(14, 15, 20, 3, hair)
		"spiky":
			for k in range(12, 36, 5):
				draw_colored_polygon(PackedVector2Array([Vector2(k, 16), Vector2(k + 3, 4), Vector2(k + 6, 16)]), hair)
				draw_polyline(PackedVector2Array([Vector2(k, 16), Vector2(k + 3, 4), Vector2(k + 6, 16)]), INK)
			_ell(12, 9, 36, 25, hair, false, -1000, 16)
		"bald":
			_box(12, 20, 4, 7, hair)
			_box(32, 20, 4, 7, hair)
			_r(18, 14, 4, 1, skin.lightened(0.4))
		"afro":
			_ell(10, 4, 38, 22, hair, false, -1000, 15)
		"slick":
			_ell(12, 6, 36, 26, hair, true, -1000, 16)
			draw_colored_polygon(PackedVector2Array([Vector2(14, 15), Vector2(30, 9), Vector2(37, 16)]), hair)
	# sombreros
	var hc := _col("hat_col")
	match spec.get("hat", "none"):
		"cap":
			_ell(12, 6, 36, 24, hc, true, -1000, 15)
			_box(28, 13, 15, 4, hc)
		"beret":
			_ell(11, 6, 35, 17, hc)
			_r(22, 4, 2, 3, INK)
		"top":
			_box(14, 0, 20, 15, INK)
			_r(10, 13, 28, 3, INK)
			_r(15, 10, 18, 2, hc)
		"headset":
			draw_arc(Vector2(24, 23), 13, PI, TAU, 16, INK, 2.0)
			_box(9, 22, 5, 7, C_STONE)
			_box(34, 22, 5, 7, C_STONE)
			draw_line(Vector2(12, 28), Vector2(20, 32), INK)
		"turban":
			_ell(10, 4, 38, 22, hc)
			_ell(21, 8, 27, 14, C_GOLD)
		"bandana":
			_ell(11, 6, 37, 26, hc, true, -1000, 16)
			for k in range(14, 36, 5):
				_r(k, 12, 1, 1, Color("#fff3d9"))
			draw_colored_polygon(PackedVector2Array([Vector2(34, 16), Vector2(42, 12), Vector2(40, 22)]), hc)
	match spec.get("extra", "none"):
		"earring":
			_ell(12, 28, 15, 32, C_GOLD)
		"chain":
			draw_arc(Vector2(24, 40), 7, 0.3, PI - 0.3, 10, C_GOLD, 2.0)
		"star":
			var c := Vector2(39, 9)
			var pts := PackedVector2Array()
			for i in 10:
				var rad := 5.0 if i % 2 == 0 else 2.2
				var a := -PI / 2 + i * PI / 5
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, C_GOLD)
		"flower":
			_ell(30, 10, 36, 16, C_RED)
			_r(32, 12, 2, 2, C_GOLD)
		"phone":
			_r(34, 24, 6, 12, INK)
			_r(35, 25, 4, 8, C_CYAN)
		"plaster":
			_r(28, 27, 5, 2, C_CREAM)
			_r(30, 26, 1, 4, C_CREAM)


# --- figurita del mapa ---------------------------------------------------------------

func _draw_walker() -> void:
	var skin := _col("skin")
	var hair := _col("hair")
	var body := _col("body")
	var step := int(_t * 8.0) % 2 if walking else 0
	var bob := 1 if walking and step == 1 else 0
	# sombra
	_r(2, 19, 8, 1, Color(INK, 0.4))
	# piernas
	_r(3 + step, 14, 2, 5, INK)
	_r(7 - step, 14, 2, 5, INK)
	# cuerpo
	_box(2, 8 - bob, 8, 7, body)
	if spec.get("collar", "none") == "scarf":
		_r(3, 8 - bob, 6, 2, _col("hat_col"))
	# cabeza
	_box(3, 2 - bob, 6, 6, skin)
	var style: String = spec.get("hair_style", "short")
	if style != "bald":
		_r(3, 1 - bob, 6, 2, hair)
		if style in ["long", "bob", "afro"]:
			_r(2, 2 - bob, 1, 5 if style != "bob" else 3, hair)
			_r(9, 2 - bob, 1, 5 if style != "bob" else 3, hair)
		if style == "afro":
			_r(2, 0 - bob, 8, 2, hair)
		if style == "spiky":
			_r(4, 0 - bob, 1, 1, hair)
			_r(7, 0 - bob, 1, 1, hair)
	match spec.get("eyes", "dot"):
		"shades", "visor":
			_r(4, 4 - bob, 4, 1, INK)
		_:
			_r(4, 4 - bob, 1, 1, INK)
			_r(7, 4 - bob, 1, 1, INK)
	match spec.get("hat", "none"):
		"cap", "beret", "bandana", "turban":
			_r(3, 0 - bob, 6, 2, _col("hat_col"))
		"top":
			_r(3, -3 - bob, 6, 4, INK)
		"headset":
			_r(2, 3 - bob, 1, 2, C_STONE)
			_r(9, 3 - bob, 1, 2, C_STONE)
