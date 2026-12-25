extends Node
## Parallax con el ratón, como #parallax-main de la versión Angular:
## el contenido va en contra del ratón y el fondo a favor, con un muelle que
## rebota un poco (cubic-bezier(0.4, 1.4, 0.6, 1) en CSS).
##
## register(nodo, profundidad): profundidad > 0 se mueve en contra del ratón,
## < 0 a favor (fondos). En píxeles de la resolución base (640 x 360).

const STIFFNESS := 260.0
const DAMPING := 22.0

var pointer := Vector2.INF
var value := Vector2.ZERO  # -1..1, suavizado
var _vel := Vector2.ZERO
var _target := Vector2.ZERO
var _nodes: Array[Dictionary] = []  # {node, depth, base}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func register(node: Control, depth: float) -> void:
	_nodes.append({"node": node, "depth": depth, "base": node.position})
	_apply_one(_nodes[-1])


## Desplazamiento para una profundidad (para quien mueve sus nodos a mano).
func offset(depth: float) -> Vector2:
	return (-value * depth).round()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var vp := get_viewport().get_visible_rect().size
		pointer = event.position
		_target = ((pointer / vp) - Vector2(0.5, 0.5)) * 2.0
		_target = _target.clamp(Vector2(-1, -1), Vector2(1, 1))


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_MOUSE_EXIT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		pointer = Vector2.INF
		_target = Vector2.ZERO


func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)
	var force := (_target * Session.fx("parallax") - value) * STIFFNESS - _vel * DAMPING
	_vel += force * delta
	value += _vel * delta
	var i := _nodes.size() - 1
	while i >= 0:
		var e := _nodes[i]
		if not is_instance_valid(e["node"]):
			_nodes.remove_at(i)
		else:
			_apply_one(e)
		i -= 1


func _apply_one(e: Dictionary) -> void:
	var n: Control = e["node"]
	if n.has_meta("shake_base"):
		return
	n.position = e["base"] + offset(e["depth"])
