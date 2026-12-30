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


## Durante un arrastre Godot puede seguir enviando movimiento a la carta
## pulsada aunque el puntero ya esté sobre otra o fuera de la ventana.
static func under_pointer(item: Control) -> bool:
	if item.get_viewport().gui_get_hovered_control() != item:
		return false
	var transform := item.get_global_transform_with_canvas()
	if not Parallax.pointer.is_finite() or is_zero_approx(transform.determinant()):
		return false
	var local := transform.affine_inverse() * Parallax.pointer
	if item is CardView:
		return item._has_point(local)
	return Rect2(Vector2.ZERO, item.size).has_point(local)


## Devuelve true mientras sigue animando.
func update(delta: float) -> bool:
	# aproximación exponencial a "ease" de 0,2 s
	var k := 1.0 - exp(-delta * 4.6 / TRANSITION)
	var kg := 1.0 - exp(-delta * 4.6 / GLARE_TRANSITION)
	_rot = _rot.lerp(_target_rot, k)
	_scale = lerpf(_scale, _target_scale, k)
	_glare = lerpf(_glare, _target_glare, kg)
	if _target_scale == 1.0 and _rot.length() < 0.05 and _scale < 1.0001 and _glare < 0.002:
		_rot = Vector2.ZERO
		_scale = 1.0
		_glare = 0.0
		active = false
	material.set_shader_parameter("rot_x", _rot.x)
	material.set_shader_parameter("rot_y", _rot.y)
	material.set_shader_parameter("card_scale", _scale)
	material.set_shader_parameter("glare_opacity", _glare)
	return active


func surface_pose() -> Vector3:
	var lift := clampf((_scale - 1.0) / (HOVER_SCALE - 1.0), 0.0, 1.0)
	return Vector3(deg_to_rad(_rot.x), deg_to_rad(_rot.y), lift)


func is_hovered() -> bool:
	return _target_scale > 1.0
