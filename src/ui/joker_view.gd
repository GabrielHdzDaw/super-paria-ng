class_name JokerView
extends Control
## Carta de comodín, mejora o jefe: marco + icono. Tooltip con nombre y efecto.
## En la modalidad ILUSTRADA (CardStyle) los comodines son boosts: no son
## cartas sino una ficha octogonal con el icono, más pequeña.

signal pressed

const SIZE := Vector2(48, 64)
const BOOST_SIZE := Vector2(38, 38)
const BOOST_ART := "res://assets/art/square/"
const ART := "res://assets/art/placeholder/"

var kind := "joker"  # joker | buff
var id := ""
var floating := true
## Ficha de boost en vez de carta.
var boost := false
## Edición del comodín (holo, ghost, gold): la pinta el shader de inclinación.
var edition := ""
var _hover := false
var _t := randf() * TAU
# las texturas se guardan en el nodo: si solo viven dentro de _draw se liberan
# y el lienzo acaba dibujando un rectángulo blanco
var _tilt := CardTilt.new(SIZE)
var _frame_tex: Texture2D
var _icon_tex: Texture2D
var _border_tex: Texture2D  # borde de rareza (encima del dibujo)
var _art_tex: Texture2D     # dibujo a carta completa, si ya existe


## Tamaño de comodines y mejoras en la modalidad activa.
static func view_size() -> Vector2:
	return BOOST_SIZE if CardStyle.square() else SIZE


static func make(p_kind: String, p_id: String) -> JokerView:
	var v := JokerView.new()
	v.kind = p_kind
	v.id = p_id
	var data: Dictionary = Catalog.JOKERS[p_id] if p_kind == "joker" else Catalog.BUFFS[p_id]
	if CardStyle.square():
		v._as_boost(load(BOOST_ART + "boost_%s.png" % (data["rarity"] if p_kind == "joker" else "buff")))
	elif p_kind == "joker":
		# un solo dibujo por comodín; la rareza la marca el borde
		v._frame_tex = load(ART + "jokers/joker_bg.png")
		v._border_tex = load(ART + "jokers/border_%s.png" % data["rarity"])
		var art := ART + "jokers/art/%s.png" % p_id
		if ResourceLoader.exists(art):
			v._art_tex = load(art)
	else:
		v._frame_tex = load(ART + "jokers/buff.png")
	v._icon_tex = load(ART + "jokers/icons/%s.png" % data.get("icon", p_id))
	return v


## Versión bloqueada: solo el candado.
static func make_locked(p_id: String) -> JokerView:
	var v := JokerView.new()
	v.kind = "locked"
	v.id = p_id
	v.floating = false
	v._frame_tex = load(ART + "jokers/locked.png")
	if CardStyle.square():
		v._as_boost(load(BOOST_ART + "boost_locked.png"))
	return v


func _as_boost(frame: Texture2D) -> void:
	boost = true
	_frame_tex = frame
	custom_minimum_size = BOOST_SIZE
	size = BOOST_SIZE
	_tilt.resize(BOOST_SIZE)


const EDITION_CODES := {"holo": 1, "ghost": 2, "gold": 3}


## Pone la edición. (Sin tooltip nativo: la info va en InfoPopup o en el panel de la pantalla.)
func set_edition(e: String) -> JokerView:
	edition = e
	queue_redraw()
	return self


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	material = _tilt.material
	_tilt.material.set_shader_parameter("foil_dark", 1.0)


func _show_links(active: bool) -> void:
	if kind != "joker" or not Catalog.JOKERS.has(id):
		return
	var tag: String = Catalog.JOKERS[id].tag
	for peer in get_tree().get_nodes_in_group("visible_jokers"):
		if peer == self or peer.get_parent() == null or peer.id == "" or not Catalog.JOKERS.has(peer.id):
			continue
		if tag != "leyenda" and Catalog.JOKERS[peer.id].tag == tag:
			peer.self_modulate = Color(1.35, 1.65, 1.35) if active else Color.WHITE

func _ready() -> void:
	if kind == "joker":
		add_to_group("visible_jokers")
	mouse_entered.connect(func():
		_hover = true
		_show_links(true)
		if not Session.mobile:
			Audio.play_sfx("ui_hover", -14.0, randf_range(0.85, 0.95))
		queue_redraw())
	mouse_exited.connect(func(): _show_links(false); _hover = false; _tilt.leave(); queue_redraw())


func surface_pose() -> Vector3:
	return _tilt.surface_pose()


func _process(delta: float) -> void:
	if _tilt.is_hovered() and not CardTilt.under_pointer(self):
		_hover = false
		_tilt.leave()
		queue_redraw()
	_tilt.update(delta)
	# como en Angular, la flotación se pausa al pasar el ratón
	if floating and not _hover:
		_t += delta
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if CardTilt.under_pointer(self):
			_tilt.motion(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()
	# táctil: al levantar el dedo el comodín deja de inclinarse
	if Session.mobile and event is InputEventMouseButton and not event.pressed:
		_hover = false
		_tilt.leave()
		queue_redraw()


func _draw() -> void:
	_tilt.material.set_shader_parameter("edition", EDITION_CODES.get(edition, 0))
	var off := Vector2(0, round(sin(_t * 2.0) * (3.0 if kind == "joker" and Catalog.JOKERS.has(id) and Catalog.is_legendary(id) else 1.5))) if floating else Vector2.ZERO
	if _frame_tex == null:
		return
	draw_texture(_frame_tex, off)
	if boost:
		if _icon_tex:
			draw_texture(_icon_tex, ((BOOST_SIZE - _icon_tex.get_size()) / 2).round() + off)
		return
	if _art_tex:
		draw_texture(_art_tex, off)
	elif _icon_tex and _border_tex:
		# mientras no hay dibujo definitivo, el icono centrado en la carta
		draw_texture(_icon_tex, ((SIZE - _icon_tex.get_size()) / 2).round() + off)
	elif _icon_tex:
		draw_texture(_icon_tex, Vector2(9, 10) + off)
	if _border_tex:
		draw_texture(_border_tex, off)


func _make_custom_tooltip(for_text: String) -> Object:
	var p := PanelContainer.new()
	var v := VBoxContainer.new()
	p.add_child(v)
	var lines := for_text.split("\n")
	v.add_child(UI.text(lines[0], Palette.GOLD))
	if lines.size() > 1:
		var d := UI.text(lines[1])
		d.autowrap_mode = TextServer.AUTOWRAP_WORD
		d.custom_minimum_size = Vector2(140, 0)
		v.add_child(d)
	if lines.size() > 2:
		v.add_child(UI.text(tr("ETIQUETA: ") + lines[2], Palette.CYAN))
	if lines.size() > 3:
		var e := UI.text(lines[3], Palette.ORCHID)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD
		e.custom_minimum_size = Vector2(140, 0)
		v.add_child(e)
	return p
