extends CanvasLayer
## Cambio de escena con cortinillas en píxeles: barrido, círculo (se cierra
## donde hiciste clic), rombos, persianas y disolución. Sin tipo, elige una
## al azar distinta de la anterior.

enum Kind { SWEEP, IRIS, DIAMONDS, BLINDS, DISSOLVE }

const DURATION := 0.4
const SIZE := Vector2(640, 360)

var _curtain := ColorRect.new()
var _mat := ShaderMaterial.new()
var _busy := false
var _last := -1


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat.shader = load("res://src/ui/transition.gdshader")
	_mat.set_shader_parameter("ink", Palette.INK)
	_mat.set_shader_parameter("size", SIZE)
	_curtain.material = _mat
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.visible = false
	add_child(_curtain)


func _pick() -> int:
	var k := randi() % Kind.size()
	if k == _last:
		k = (k + 1 + randi() % (Kind.size() - 1)) % Kind.size()
	return k


func go(path: String, kind := -1) -> void:
	if _busy:
		return
	_busy = true
	var k := _pick() if kind < 0 else kind
	_last = k
	var accents := [Palette.MAGENTA, Palette.GOLD, Palette.CYAN, Palette.MINT]
	_mat.set_shader_parameter("kind", k)
	# la franja de color solo queda bien en los bordes continuos
	_mat.set_shader_parameter("band", 0.04 if k in [Kind.SWEEP, Kind.IRIS] else 0.0)
	_mat.set_shader_parameter("accent", accents[randi() % accents.size()])
	# el círculo se cierra sobre el puntero y se abre desde el centro
	var mouse := get_viewport().get_mouse_position()
	_mat.set_shader_parameter("center", mouse.clamp(Vector2.ZERO, SIZE))
	_mat.set_shader_parameter("leaving", false)
	_mat.set_shader_parameter("progress", 0.0)
	_curtain.visible = true
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_method(_set_progress, 0.0, 1.0, DURATION)
	await tw.finished
	# los efectos largos (aplausos, voces) no pasan a la pantalla siguiente
	Audio.stop_sfx()
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	_mat.set_shader_parameter("leaving", true)
	_mat.set_shader_parameter("center", SIZE / 2)
	var tw2 := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw2.tween_method(_set_progress, 1.0, 0.0, DURATION)
	await tw2.finished
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func _set_progress(v: float) -> void:
	_mat.set_shader_parameter("progress", v)
