extends CanvasLayer
## Capa de postproceso: bloom y filtro CRT, con intensidad regulable en Opciones.

var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat.shader = load("res://src/ui/crt.gdshader")
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	refresh()


func refresh() -> void:
	var b := Session.fx("bloom")
	var c := Session.fx("crt")
	_mat.set_shader_parameter("bloom", b)
	_mat.set_shader_parameter("crt", c)
	_rect.visible = b > 0.0 or c > 0.0
