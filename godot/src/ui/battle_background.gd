class_name BattleBackground
extends ColorRect
## Fondo animado del juego. `set_preset()` cambia de fondo con una transición
## de onda (cross-fade + distorsión fuerte), como al entrar en combate.

const SHADER: Shader = preload("res://src/ui/battle_background.gdshader")

## Cada preset: 4 colores de paleta, patrones, escalas, distorsión.
const PRESETS := {
	"menu": {"colors": ["INK", "NIGHT", "PLUM", "VIOLET"], "a": 0, "b": 1, "sa": 32.0, "sb": 64.0, "dist": 0, "amp": 6.0, "mix": 0.0, "speed": 0.8},
	"ante1": {"colors": ["INK", "NAVY", "BLUE", "TEAL"], "a": 4, "b": 0, "sa": 40.0, "sb": 24.0, "dist": 0, "amp": 5.0, "mix": 0.35, "speed": 0.7},
	"ante2": {"colors": ["INK", "PLUM", "ORCHID", "PINK"], "a": 1, "b": 2, "sa": 18.0, "sb": 36.0, "dist": 1, "amp": 4.0, "mix": 0.4, "speed": 0.9},
	"ante3": {"colors": ["INK", "BROWN", "ORANGE", "GOLD"], "a": 3, "b": 4, "sa": 20.0, "sb": 48.0, "dist": 2, "amp": 7.0, "mix": 0.5, "speed": 1.0},
	"boss": {"colors": ["INK", "NIGHT", "PLUM", "RED"], "a": 1, "b": 0, "sa": 24.0, "sb": 12.0, "dist": 1, "amp": 10.0, "mix": 0.0, "speed": 1.4},
	"arcade": {"colors": ["INK", "NIGHT", "PLUM", "VIOLET"], "a": 0, "b": 2, "sa": 40.0, "sb": 40.0, "dist": 1, "amp": 5.0, "mix": 0.0, "speed": 0.9},
	"zen": {"colors": ["INK", "NAVY", "TEAL", "MINT"], "a": 1, "b": 4, "sa": 30.0, "sb": 60.0, "dist": 2, "amp": 3.0, "mix": 0.5, "speed": 0.35},
	"win": {"colors": ["NIGHT", "PLUM", "MAGENTA", "GOLD"], "a": 1, "b": 0, "sa": 24.0, "sb": 32.0, "dist": 0, "amp": 6.0, "mix": 0.25, "speed": 1.1},
	"lose": {"colors": ["INK", "NIGHT", "PLUM", "NIGHT"], "a": 0, "b": 1, "sa": 48.0, "sb": 64.0, "dist": 2, "amp": 3.0, "mix": 0.0, "speed": 0.3},
}

var _mat := ShaderMaterial.new()
## El fondo va a favor del ratón (en Angular +1 px; aquí la mitad que el contenido).
var parallax_depth := -6.0


func _init(preset := "menu") -> void:
	_mat.shader = SHADER
	material = _mat
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply(preset)


func _process(_delta: float) -> void:
	_mat.set_shader_parameter("parallax", Parallax.offset(parallax_depth))


func _apply(preset: String) -> void:
	var p: Dictionary = PRESETS.get(preset, PRESETS["menu"])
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


## Cambia de fondo con la onda de transición (1,4 s).
func set_preset(preset: String, animate := true) -> void:
	if not animate:
		_apply(preset)
		return
	var tw := create_tween()
	tw.tween_method(func(v): _mat.set_shader_parameter("wave", v), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_apply.bind(preset))
	tw.tween_method(func(v): _mat.set_shader_parameter("wave", v), 1.0, 0.0, 0.7).set_trans(Tween.TRANS_SINE)
