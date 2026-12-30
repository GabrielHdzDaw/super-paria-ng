extends CanvasLayer
## Cambio de escena con cortinillas en píxeles: barrido, círculo (se cierra
## donde hiciste clic), rombos, persianas y disolución. Sin tipo, elige una
## al azar distinta de la anterior.

enum Kind { SWEEP, IRIS, DIAMONDS, BLINDS, DISSOLVE }

const DURATION := 0.42
## Pausa con la pantalla tapada entre la entrada y la salida.
const HOLD := 0.06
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
	get_tree().node_added.connect(_on_node_added)
	get_tree().scene_changed.connect(fit_scene)
	get_viewport().size_changed.connect(fit_scene)
	fit_scene.call_deferred()


## La escena nueva se coloca a 640x360 centrada antes de su _ready, para que
## lo que guarda posiciones al arrancar (parallax, decorados) las guarde ya
## en su sitio.
func _on_node_added(node: Node) -> void:
	if node is Control and node.get_parent() == get_tree().root and node.scene_file_path != "":
		var vis := get_viewport().get_visible_rect().size
		if vis != SIZE:
			var c := node as Control
			c.set_anchors_preset(Control.PRESET_TOP_LEFT)
			c.position = ((vis - SIZE) / 2).round()
			c.size = SIZE


## Pantallas que no son 16:9 (móviles 20:9, tablets 4:3). En móvil la ventana
## usa aspecto "expand": se ve más mundo en vez de franjas negras. Las escenas
## están maquetadas a 640x360, así que se centran, y su fondo se estira para
## cubrir todo lo visible. En 16:9 no cambia nada.
func fit_scene() -> void:
	var scene := get_tree().current_scene as Control
	var vis := get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("size", vis)
	if scene == null:
		return
	var off := ((vis - SIZE) / 2).round()
	if off == Vector2.ZERO and scene.position == Vector2.ZERO:
		return
	scene.set_anchors_preset(Control.PRESET_TOP_LEFT)
	scene.position = off
	scene.size = SIZE
	for c in scene.get_children():
		if c is BattleBackground or c is MistBackground or (c.get_index() == 0 and (c is ColorRect or c is TextureRect)):
			var bg := c as Control
			bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
			bg.position = -off
			bg.size = vis
			if bg is BattleBackground:
				(bg as BattleBackground).set_resolution(vis)


func is_busy() -> bool:
	return _busy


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
	await _animate(0.0, 1.0, true)
	# los efectos largos (aplausos, voces) no pasan a la pantalla siguiente
	Audio.stop_sfx()
	get_tree().change_scene_to_file(path)
	# la escena nueva se monta en el siguiente fotograma, que puede ser largo:
	# se espera a que pase para que la salida no se salte de golpe
	await get_tree().process_frame
	await get_tree().process_frame
	_mat.set_shader_parameter("leaving", true)
	_mat.set_shader_parameter("center", SIZE / 2)
	await get_tree().create_timer(HOLD, true, false, true).timeout
	await _animate(1.0, 0.0, false)
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


## Avanza la cortinilla con tiempo real y pasos de como mucho 1/30 s, así
## ni un fotograma lento ni el hit-stop (time_scale) se comen la animación.
func _animate(from: float, to: float, entering: bool) -> void:
	var t := 0.0
	var last := Time.get_ticks_usec()
	while t < DURATION:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		t += minf((now - last) / 1000000.0, 1.0 / 30.0)
		last = now
		var k := clampf(t / DURATION, 0.0, 1.0)
		# entrada acelera (ease in), salida frena (ease out)
		var e := pow(k, 3.0) if entering else 1.0 - pow(1.0 - k, 3.0)
		_set_progress(lerpf(from, to, e))
	_set_progress(to)


func _set_progress(v: float) -> void:
	_mat.set_shader_parameter("progress", v)
