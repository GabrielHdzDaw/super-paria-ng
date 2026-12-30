class_name BattleBackground
extends ColorRect
## Fondo animado del juego. `set_preset()` cambia de fondo con una transición
## de onda (cross-fade + distorsión fuerte), como al entrar en combate.
##
## El shader se dibuja en un SubViewport a la resolución lógica (640x360 o lo
## que ocupe en pantalla) y se escala con filtro "nearest". El patrón ya está
## cuantizado a esa rejilla, así que se ve igual, pero en un móvil a 2400x1080
## con escalado HD el shader corre en ~9 veces menos píxeles.

const SHADER: Shader = preload("res://src/ui/battle_background.gdshader")

## Rampas de 4 colores de la paleta, de oscuro a claro.
const PALETTES := {
	"fever": ["INK", "PLUM", "MAROON", "MAGENTA"],
	"purple": ["INK", "NIGHT", "PLUM", "VIOLET"],
	"orchid": ["INK", "PLUM", "ORCHID", "PINK"],
	"neon": ["NIGHT", "VIOLET", "MAGENTA", "PINK"],
	"ocean": ["INK", "NAVY", "BLUE", "CYAN"],
	"teal": ["INK", "NAVY", "TEAL", "MINT"],
	"mint": ["NIGHT", "TEAL", "MINT", "SKY"],
	"fire": ["INK", "MAROON", "RED", "ORANGE"],
	"sun": ["BROWN", "AMBER", "ORANGE", "GOLD"],
	"gold": ["NIGHT", "PLUM", "MAGENTA", "GOLD"],
	"candy": ["PLUM", "MAGENTA", "PINK", "CREAM"],
	"sky": ["NAVY", "BLUE", "CYAN", "SKY"],
	"dusk": ["INK", "DUSK", "STONE", "PARCHMENT"],
	"blood": ["INK", "NIGHT", "MAROON", "RED"],
	"earth": ["INK", "BROWN", "SKIN", "PARCHMENT"],
	# paletas propias de los fondos (hex), oscuro -> claro
	"lagoon": ["#0b1a2a", "#124e66", "#2e9e9e", "#b8f2e6"],
	"sunset": ["#2b0f3a", "#8a2d5b", "#f06b4b", "#ffd27a"],
	"lavender": ["#1d1433", "#4b3a7a", "#9b86d6", "#e6dcff"],
	"forest": ["#0f1f14", "#1f4d2b", "#4f9a3e", "#c4e86a"],
	"rust": ["#1a0e0a", "#5c2a17", "#b5562a", "#f2b66d"],
	"bubblegum": ["#3a1444", "#c2407e", "#ff8fc1", "#ffe0f0"],
	"arctic": ["#0e1726", "#2b4a73", "#7fb2e5", "#eaf6ff"],
	"toxic": ["#0d1408", "#2e5214", "#7bd12f", "#e8ff7a"],
	"cherry": ["#1f0710", "#6b1030", "#d4245a", "#ffb3c7"],
	"grape": ["#170a24", "#3f1a66", "#7d3fc4", "#c9a2ff"],
	"peach": ["#3a1b2a", "#b45a5a", "#f2a07b", "#ffe3c2"],
	"mono": ["#101010", "#3a3a46", "#8a8a99", "#e6e6ee"],
	"pocket": ["#0f380f", "#306230", "#8bac0f", "#c4d64a"],
	"vapor": ["#1b1035", "#b967ff", "#01cdfe", "#fffb96"],
	"coral": ["#1a1030", "#2f5f8a", "#ff7f6b", "#ffd3b0"],
	"olive": ["#1c1a0e", "#4d4a1f", "#9a9440", "#e5dc9a"],
	"ember": ["#12060a", "#4a0f14", "#c23b1a", "#ffb02e"],
	"mintchoc": ["#1e120c", "#4a2e20", "#6fd8b0", "#d9fff0"],
	"royal": ["#0c0a2a", "#2a1f7a", "#d4a72c", "#fff0b3"],
	"slime": ["#10142a", "#1f6f6f", "#5fe0a0", "#d0ffb0"],
	"strawberry": ["#2a0a14", "#e0465a", "#ff9aa8", "#fff0d9"],
	"midnight": ["#05060f", "#141a3a", "#2e3f80", "#7d8fd9"],
	"autumn": ["#1a0d07", "#7a3418", "#d97a1e", "#f7d06b"],
	"lime": ["#0a0a14", "#1b3b2a", "#2ee86f", "#c8ff3a"],
	"icepink": ["#241830", "#6c5a9e", "#e89ad9", "#fff5fd"],
	"desert": ["#2a1a12", "#8c5a36", "#d9a46a", "#f5e1b8"],
	"abyss": ["#04050a", "#0b2a3a", "#1a7f8f", "#7ff0e0"],
	"magma": ["#0d0405", "#5a0a1a", "#e0461a", "#ffe066"],
	"cotton": ["#2e2a4a", "#8f7fd0", "#f7a8d8", "#fff8f0"],
	"jungle": ["#0a1a10", "#1f5a2a", "#e0a82e", "#f5f0b0"],
	"steel": ["#0f1218", "#2f3a4a", "#6f8aa8", "#d0e0f0"],
	"wine": ["#14060c", "#4a0f2a", "#8a2a5a", "#e09ab8"],
}


## Color de una paleta: nombre de la paleta del juego o "#rrggbb".
static func col(c: String) -> Color:
	return Color(c) if c.begins_with("#") else Palette.named(c)

const ALL_PATTERNS := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]
const ALL_DISTORTIONS := [0, 1, 2, 3, 4, 5]

## Familias de fondos: cada pantalla o modo tiene la suya. Cada vez que se
## crea un fondo se combina al azar dentro de su familia (paleta, dos
## patrones, distorsión, escalas, velocidad), así casi nunca se repite.
const FAMILIES := {
	"fever": {"palettes": ["fever"], "patterns": [5, 7, 9], "dist": [1, 3], "speed": [1.9, 2.2], "amp": [6.0, 9.0]},
	"menu": {"palettes": [],  # [] = todas
		"patterns": ALL_PATTERNS, "dist": ALL_DISTORTIONS, "speed": [0.6, 1.1], "amp": [4.0, 8.0]},
	# Arcade: neón y geometría rápida
	"arcade": {"palettes": ["neon", "purple", "candy", "orchid", "gold", "vapor", "toxic", "lime", "bubblegum", "pocket", "cotton"],
		"patterns": [0, 2, 3, 8, 9, 10, 11], "dist": [0, 1, 3, 5], "speed": [0.9, 1.3], "amp": [4.0, 7.0]},
	# Zen: fríos, orgánicos y lentos
	"zen": {"palettes": ["teal", "mint", "sky", "ocean", "lagoon", "forest", "arctic", "mintchoc", "slime", "lavender", "abyss"],
		"patterns": [1, 4, 6, 12, 13, 14], "dist": [0, 2, 3, 4], "speed": [0.2, 0.4], "amp": [2.0, 4.0]},
	# Run: un color por ante
	"ante1": {"palettes": ["ocean", "teal", "sky", "lagoon", "arctic", "midnight", "coral", "abyss", "steel"], "patterns": ALL_PATTERNS, "dist": ALL_DISTORTIONS, "speed": [0.6, 0.9], "amp": [4.0, 6.0]},
	"ante2": {"palettes": ["orchid", "purple", "candy", "lavender", "bubblegum", "grape", "vapor", "icepink", "cotton", "wine"], "patterns": ALL_PATTERNS, "dist": ALL_DISTORTIONS, "speed": [0.7, 1.0], "amp": [4.0, 7.0]},
	"ante3": {"palettes": ["sun", "fire", "earth", "sunset", "rust", "peach", "autumn", "desert", "jungle"], "patterns": ALL_PATTERNS, "dist": ALL_DISTORTIONS, "speed": [0.8, 1.1], "amp": [5.0, 8.0]},
	# Jefe: rojo, agresivo, hacia el centro
	"boss": {"palettes": ["blood", "fire", "ember", "cherry", "magma", "wine"], "patterns": [1, 5, 7, 8, 13], "dist": [1, 3, 4], "speed": [1.3, 1.7], "amp": [8.0, 12.0]},
	"win": {"palettes": ["gold", "candy", "sun", "neon", "royal", "peach", "sunset", "strawberry", "cotton"], "patterns": [1, 5, 8, 9], "dist": [0, 3, 4], "speed": [1.0, 1.3], "amp": [5.0, 7.0]},
	"lose": {"palettes": ["dusk", "purple", "blood", "mono", "midnight", "olive", "steel"], "patterns": [0, 1, 4, 14], "dist": [0, 2], "speed": [0.25, 0.4], "amp": [2.0, 4.0]},
	# Colección y opciones: tranquilos
	"collection": {"palettes": ["teal", "dusk", "orchid", "earth", "olive", "desert", "forest", "mono", "jungle"], "patterns": [0, 3, 11, 12], "dist": [0, 2, 5], "speed": [0.35, 0.55], "amp": [3.0, 5.0]},
	"options": {"palettes": ["purple", "orchid", "ocean", "dusk", "lavender", "midnight", "coral", "mono", "steel"], "patterns": [0, 2, 9, 12, 14], "dist": [0, 1, 2], "speed": [0.4, 0.7], "amp": [3.0, 6.0]},
}

var _mat := ShaderMaterial.new()
## El fondo va a favor del ratón (en Angular +1 px; aquí la mitad que el contenido).
var parallax_depth := -6.0


var family := "menu"
var _time := 0.0
## Movimiento según el ajuste "fondos": velocidad y amplitud.
const MOTION := {"full": [1.0, 1.0], "soft": [0.3, 0.4], "still": [0.0, 0.0]}
var _last := {}
var _cycle_timer: Timer


func _init(p_family := "menu") -> void:
	_mat.shader = SHADER
	color = Color.TRANSPARENT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(LowRes.wrap(_shader_rect(), 1), false, Node.INTERNAL_MODE_FRONT)
	family = p_family
	_time = randf() * 100.0
	_apply(family)


func _shader_rect() -> ColorRect:
	var r := ColorRect.new()
	r.material = _mat
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	return r


## Material del shader (va en el SubViewport, no en este nodo).
func shader_material() -> ShaderMaterial:
	return _mat


## Combinación al azar dentro de una familia, distinta de la anterior en
## paleta y patrón principal.
func random_preset(fam: String) -> Dictionary:
	if fam == "fever":
		return {"pal": fam, "colors": PALETTES[fam], "a": 5, "b": 1,
			"sa": 56.0, "sb": 64.0, "dist": 3, "amp": 7.0, "mix": 0.25, "speed": 1.95}
	var f: Dictionary = FAMILIES.get(fam, FAMILIES["menu"])
	var pals: Array = f["palettes"] if not f["palettes"].is_empty() else PALETTES.keys()
	var pal: String = pals.pick_random()
	var a: int = f["patterns"].pick_random()
	for _i in 6:
		if pal != _last.get("pal", "") and a != _last.get("a", -1):
			break
		pal = pals.pick_random()
		a = f["patterns"].pick_random()
	var b: int = ALL_PATTERNS.pick_random()
	var colors: Array = PALETTES[pal].duplicate()
	if randf() < 0.3:
		colors.reverse()  # a veces la rampa va de claro a oscuro
	var p := {"pal": pal, "colors": colors, "a": a, "b": b,
		"sa": float(randi_range(3, 8) * 8), "sb": float(randi_range(3, 8) * 8),
		"dist": f["dist"].pick_random(), "amp": randf_range(f["amp"][0], f["amp"][1]),
		"mix": [0.0, 0.25, 0.35, 0.5].pick_random(), "speed": randf_range(f["speed"][0], f["speed"][1])}
	_last = p
	return p


## Cambia de fondo cada `seconds` (menú principal), con una onda corta.
func cycle(seconds := 5.0) -> void:
	if _cycle_timer:
		_cycle_timer.queue_free()
		_cycle_timer = null
	# fondos tranquilos: cambia la mitad de veces; quietos: no cambia
	match Session.settings.get("bg_motion", "full"):
		"soft":
			seconds *= 2.0
		"still":
			return
	_cycle_timer = Timer.new()
	_cycle_timer.wait_time = seconds
	_cycle_timer.autostart = true
	_cycle_timer.timeout.connect(func(): set_preset(family, true, 0.35))
	add_child(_cycle_timer)


func _process(delta: float) -> void:
	_mat.set_shader_parameter("parallax", Parallax.offset(parallax_depth))
	var m: Array = MOTION.get(Session.settings.get("bg_motion", "full"), MOTION["full"])
	_time = fmod(_time + delta * float(_mat.get_shader_parameter("speed")) * m[0], 900.0)
	_mat.set_shader_parameter("t_now", _time)
	_mat.set_shader_parameter("amp_scale", m[1])


func _apply(fam: String) -> void:
	var p := random_preset(fam)
	for i in 4:
		_mat.set_shader_parameter("c%d" % i, col(p["colors"][i]))
	_mat.set_shader_parameter("pattern_a", p["a"])
	_mat.set_shader_parameter("pattern_b", p["b"])
	_mat.set_shader_parameter("scale_a", p["sa"])
	_mat.set_shader_parameter("scale_b", p["sb"])
	_mat.set_shader_parameter("distortion", p["dist"])
	_mat.set_shader_parameter("amplitude", p["amp"])
	_mat.set_shader_parameter("layer_mix", p["mix"])
	_mat.set_shader_parameter("speed", p["speed"])
	_mat.set_shader_parameter("dim_color", Palette.INK)


## Fija un fondo concreto (galería dev): paleta, patrón y distorsión.
## Con b = -1 solo se ve el patrón principal.
func show_combo(pal: String, a: int, dist: int, b := -1, mix := 0.0, speed := 0.8, amp := 6.0) -> void:
	var colors: Array = PALETTES[pal]
	for i in 4:
		_mat.set_shader_parameter("c%d" % i, col(colors[i]))
	_mat.set_shader_parameter("pattern_a", a)
	_mat.set_shader_parameter("pattern_b", a if b < 0 else b)
	_mat.set_shader_parameter("scale_a", 32.0)
	_mat.set_shader_parameter("scale_b", 48.0)
	_mat.set_shader_parameter("distortion", dist)
	_mat.set_shader_parameter("amplitude", amp)
	_mat.set_shader_parameter("layer_mix", mix if b >= 0 else 0.0)
	_mat.set_shader_parameter("speed", speed)
	_mat.set_shader_parameter("dim_color", Palette.INK)


## Tamaño de referencia del patrón (para fondos que no ocupan la pantalla).
func set_resolution(r: Vector2) -> void:
	_mat.set_shader_parameter("resolution", r)


## Cambia a otro fondo de la familia con la onda de transición
## (por defecto 1,4 s, como al entrar en combate).
func set_preset(fam: String, animate := true, half := 0.7) -> void:
	family = fam
	if not animate or Session.settings.get("bg_motion", "full") == "still":
		_apply(fam)
		return
	var tw := create_tween()
	tw.tween_method(func(v): _mat.set_shader_parameter("wave", v), 0.0, 1.0, half).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_apply.bind(fam))
	tw.tween_method(func(v): _mat.set_shader_parameter("wave", v), 1.0, 0.0, half).set_trans(Tween.TRANS_SINE)
