class_name CardTilt
extends RefCounted
## Estado del tilt 3D de una carta (mismos números que card.ts de Angular).
## La vista llama a motion() / leave() con el ratón y a update() cada frame.

const SHADER: Shader = preload("res://src/cards/card_tilt.gdshader")
const MAX_TILT := 18.0
const MAX_GLARE := 0.45
const HOVER_SCALE := 1.05
const TRANSITION := 0.2        # transition: transform 0.2s ease
const GLARE_TRANSITION := 0.15 # transition: opacity 0.15s ease-out
## perspective(600px) sobre una carta de ~104 px en la web -> 600 * 48 / 104
const PERSPECTIVE_RATIO := 600.0 / 104.0

var material := ShaderMaterial.new()
var _size: Vector2
var _rot := Vector2.ZERO
var _target_rot := Vector2.ZERO
var _scale := 1.0
var _target_scale := 1.0
var _glare := 0.0
var _target_glare := 0.0
var active := false


func _init(size: Vector2) -> void:
	_size = size
	material.shader = SHADER
	material.set_shader_parameter("rect_size", size)
	material.set_shader_parameter("perspective", size.x * PERSPECTIVE_RATIO)


func resize(size: Vector2) -> void:
	_size = size
	material.set_shader_parameter("rect_size", size)
	material.set_shader_parameter("perspective", size.x * PERSPECTIVE_RATIO)


func motion(local: Vector2) -> void:
	var rel := (local / _size) * 2.0 - Vector2.ONE
	rel = rel.clamp(Vector2(-1, -1), Vector2(1, 1))
	_target_rot = Vector2(-rel.y * MAX_TILT, rel.x * MAX_TILT)
	_target_scale = HOVER_SCALE
	_target_glare = rel.length() / sqrt(2.0) * MAX_GLARE
	material.set_shader_parameter("glare_pos", (local / _size).clamp(Vector2.ZERO, Vector2.ONE))
	active = true


func leave() -> void:
	_target_rot = Vector2.ZERO
	_target_scale = 1.0
	_target_glare = 0.0


## Devuelve true mientras sigue animando.
func update(delta: float) -> bool:
	# aproximación exponencial a "ease" de 0,2 s
	var k := 1.0 - exp(-delta * 4.6 / TRANSITION)
	var kg := 1.0 - exp(-delta * 4.6 / GLARE_TRANSITION)
	_rot = _rot.lerp(_target_rot, k)
	_scale = lerpf(_scale, _target_scale, k)
	_glare = lerpf(_glare, _target_glare, kg)
	material.set_shader_parameter("rot_x", _rot.x)
	material.set_shader_parameter("rot_y", _rot.y)
	material.set_shader_parameter("card_scale", _scale)
	material.set_shader_parameter("glare_opacity", _glare)
	var moving := _rot.distance_to(_target_rot) > 0.05 or absf(_scale - _target_scale) > 0.001 or absf(_glare - _target_glare) > 0.002
	if not moving and _target_scale == 1.0:
		active = false
	return moving or active


func is_hovered() -> bool:
	return _target_scale > 1.0
