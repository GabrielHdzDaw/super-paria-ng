class_name MistBackground
extends Control
## Fondo neblinoso de degradados (mist_background.gdshader). `show_look()`
## cambia a otro estilo y paleta fundiendo uno encima del otro, sin cortes.
##
## Las capas se dibujan en un SubViewport a la mitad de la resolución lógica
## (el tramado ya iba en "píxeles" de 2x2), así el ruido fbm, que es caro, no
## se calcula para cada píxel de la pantalla del móvil.

## La niebla se pinta en bloques de SHRINK x SHRINK píxeles del juego.
const SHRINK := 2

const SHADER: Shader = preload("res://src/ui/mist_background.gdshader")

var _layers: Array[ColorRect] = []
var _time := 0.0
var _tween: Tween


var _holder := Control.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(LowRes.wrap(_holder, SHRINK), false, Node.INTERNAL_MODE_FRONT)
	for i in 2:
		var r := ColorRect.new()
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("pixel", 1.0)
		r.material = m
		_holder.add_child(r)
		_layers.append(r)
	_layers[1].visible = false
	_time = randf() * 50.0


## Estilo 0..5 (ver el shader) y paleta de BattleBackground.PALETTES.
func show_look(style: int, palette: String, fade := 0.9) -> void:
	var top := _layers[1]
	var under := _layers[0]
	_apply_look(top, style, palette)
	if fade <= 0.0 or not under.visible:
		_apply_look(under, style, palette)
		top.visible = false
		return
	if _tween:
		_tween.kill()
		# lo que se estaba fundiendo pasa a ser la base
		_copy(top, under)
	_apply_look(top, style, palette)
	top.visible = true
	(top.material as ShaderMaterial).set_shader_parameter("alpha", 0.0)
	_tween = create_tween()
	_tween.tween_method(func(a: float): (top.material as ShaderMaterial).set_shader_parameter("alpha", a), 0.0, 1.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func():
		_copy(top, under)
		top.visible = false)


func _apply_look(r: ColorRect, style: int, palette: String) -> void:
	var m := r.material as ShaderMaterial
	var cols: Array = BattleBackground.PALETTES.get(palette, BattleBackground.PALETTES["purple"])
	for i in 4:
		m.set_shader_parameter("c%d" % i, BattleBackground.col(cols[i]))
	m.set_shader_parameter("style", style)
	m.set_shader_parameter("seed", float(hash(palette) % 97))
	m.set_shader_parameter("alpha", 1.0)
	r.set_meta("look", [style, palette])


func _copy(from: ColorRect, to: ColorRect) -> void:
	var look: Array = from.get_meta("look", [0, "purple"])
	_apply_look(to, look[0], look[1])
	to.visible = true


func _process(delta: float) -> void:
	var speed: float = {"full": 1.0, "soft": 0.4, "still": 0.0}.get(Session.settings.get("bg_motion", "full"), 1.0)
	_time += delta * speed
	for r in _layers:
		var m := r.material as ShaderMaterial
		m.set_shader_parameter("time", _time)
		m.set_shader_parameter("resolution", (size / SHRINK).floor())
