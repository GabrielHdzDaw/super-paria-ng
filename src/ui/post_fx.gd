extends CanvasLayer
## Capa de postproceso: bloom y filtro CRT, con intensidad regulable en Opciones.

var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()
## Contador de FPS (Opciones > Pantalla > MOSTRAR FPS), encima del bloom.
var _fps := Label.new()
var _fps_acc := 0.0


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	# en móvil se dibuja a la resolución nativa (escalado HD): el bloom de 30
	# muestras costaba más que todo el juego junto. Allí se usa una versión que
	# lee la pantalla ya desenfocada por la GPU (mipmaps) con 5 muestras.
	var path := "res://src/ui/crt_mobile.gdshader" if _cheap() else "res://src/ui/crt.gdshader"
	_mat.shader = load(path)
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_fps.position = Vector2(4, 2)
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps.add_theme_constant_override("outline_size", 4)
	add_child(_fps)
	refresh()


func _process(delta: float) -> void:
	_fps_acc += delta
	if _fps_acc >= 0.5:
		_fps_acc = 0.0
		# FPS reales y cuánto de cada fotograma se va en los scripts
		_fps.text = "%d FPS · CPU %.1f ms" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0]


func _cheap() -> bool:
	return Session.mobile or Session.handheld or OS.get_environment("SP_CHEAP_FX") == "1"


func refresh() -> void:
	var b := Session.fx("bloom")
	var c := Session.fx("crt")
	_mat.set_shader_parameter("bloom", b)
	_mat.set_shader_parameter("crt", c)
	_rect.visible = b > 0.0 or c > 0.0
	_fps.visible = bool(Session.settings.get("show_fps", false))
	set_process(_fps.visible)
