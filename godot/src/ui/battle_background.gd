class_name BattleBackground
extends ColorRect
## Fondo animado del juego. `set_preset()` cambia de fondo con una transición
## de onda (cross-fade + distorsión fuerte), como al entrar en combate.

const SHADER: Shader = preload("res://src/ui/battle_background.gdshader")

## Rampas de 4 colores de la paleta, de oscuro a claro.
const PALETTES := {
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
}

const ALL_PATTERNS := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]
const ALL_DISTORTIONS := [0, 1, 2, 3, 4, 5]

## Familias de fondos: cada pantalla o modo tiene la suya. Cada vez que se
## crea un fondo se combina al azar dentro de su familia (paleta, dos
## patrones, distorsión, escalas, velocidad), así casi nunca se repite.
const FAMILIES := {
	"menu": {"palettes": ["purple", "orchid", "neon", "ocean", "teal", "mint", "fire", "sun", "gold", "candy", "sky", "earth"],
		"patterns": ALL_PATTERNS, "dist": ALL_DISTORTIONS, "speed": [0.6, 1.1], "amp": [4.0, 8.0]},
	# Arcade: neón y geometría rápida
	"arcade": {"palettes": ["neon", "purple", "candy", "orchid", "gold"],
		"patterns": [0, 2, 3, 8, 9, 10, 11], "dist": [0, 1, 3, 5], "speed": [0.9, 1.3], "amp": [4.0, 7.0]},
	# Zen: fríos, orgánicos y lentos
	"zen": {"palettes": ["teal", "mint", "sky", "ocean"],
		"patterns": [1, 4, 6, 12, 13, 14], "dist": [0, 2, 3, 4], "speed": [0.2, 0.4], "amp": [2.0, 4.0]},
	# Run: un color por ante
	"ante1": {"palettes": ["ocean", "teal", "sky"], "patterns": ALL_PATTERNS, "dist": ALL_DISTORTIONS, "speed": [0.6, 0.9], "amp": [4.0, 6.0]},
	"ante2": {"palettes": ["orchid", "purple", "candy"], "patterns": ALL_PATTERNS, "dist": ALL_DISTORTIONS, "speed": [0.7, 1.0], "amp": [4.0, 7.0]},
	"ante3": {"palettes": ["sun", "fire", "earth"], "patterns": ALL_PATTERNS, "dist": ALL_DISTORTIONS, "speed": [0.8, 1.1], "amp": [5.0, 8.0]},
	# Jefe: rojo, agresivo, hacia el centro
	"boss": {"palettes": ["blood", "fire"], "patterns": [1, 5, 7, 8, 13], "dist": [1, 3, 4], "speed": [1.3, 1.7], "amp": [8.0, 12.0]},
	"win": {"palettes": ["gold", "candy", "sun", "neon"], "patterns": [1, 5, 8, 9], "dist": [0, 3, 4], "speed": [1.0, 1.3], "amp": [5.0, 7.0]},
	"lose": {"palettes": ["dusk", "purple", "blood"], "patterns": [0, 1, 4, 14], "dist": [0, 2], "speed": [0.25, 0.4], "amp": [2.0, 4.0]},
	# Colección y opciones: tranquilos
	"collection": {"palettes": ["teal", "dusk", "orchid", "earth"], "patterns": [0, 3, 11, 12], "dist": [0, 2, 5], "speed": [0.35, 0.55], "amp": [3.0, 5.0]},
	"options": {"palettes": ["purple", "orchid", "ocean", "dusk"], "patterns": [0, 2, 9, 12, 14], "dist": [0, 1, 2], "speed": [0.4, 0.7], "amp": [3.0, 6.0]},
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
	material = _mat
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	family = p_family
	_time = randf() * 100.0
	_apply(family)


## Combinación al azar dentro de una familia, distinta de la anterior en
## paleta y patrón principal.
func random_preset(fam: String) -> Dictionary:
	var f: Dictionary = FAMILIES.get(fam, FAMILIES["menu"])
	var pal: String = f["palettes"].pick_random()
	var a: int = f["patterns"].pick_random()
	for _i in 6:
		if pal != _last.get("pal", "") and a != _last.get("a", -1):
			break
		pal = f["palettes"].pick_random()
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
		_mat.set_shader_parameter("c%d" % i, Palette.named(p["colors"][i]))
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
		_mat.set_shader_parameter("c%d" % i, Palette.named(colors[i]))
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
