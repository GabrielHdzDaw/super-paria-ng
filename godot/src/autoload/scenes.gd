extends CanvasLayer
## Cambio de escena con transición de cortina en píxeles.

const DURATION := 0.35

var _curtain := ColorRect.new()
var _busy := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_curtain.color = Palette.INK
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.visible = false
	add_child(_curtain)


func go(path: String) -> void:
	if _busy:
		return
	_busy = true
	_curtain.visible = true
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.position = Vector2(0, -360)
	var tw := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_property(_curtain, "position:y", 0.0, DURATION)
	await tw.finished
	# los efectos largos (aplausos, voces) no pasan a la pantalla siguiente
	Audio.stop_sfx()
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	var tw2 := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw2.tween_property(_curtain, "position:y", 360.0, DURATION)
	await tw2.finished
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
