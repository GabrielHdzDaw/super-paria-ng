extends CanvasLayer
## Capa de postproceso (filtro CRT). Se activa en Opciones.

var _rect := ColorRect.new()


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/ui/crt.gdshader")
	_rect.material = mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	refresh()


func refresh() -> void:
	_rect.visible = Session.settings.get("crt", false)
