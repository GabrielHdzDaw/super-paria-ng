class_name JokerView
extends Control
## Carta de comodín, mejora o jefe: marco + icono. Tooltip con nombre y efecto.

signal pressed

const SIZE := Vector2(48, 64)
const ART := "res://assets/art/placeholder/"

var kind := "joker"  # joker | buff
var id := ""
var floating := true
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


static func make(p_kind: String, p_id: String) -> JokerView:
	var v := JokerView.new()
	v.kind = p_kind
	v.id = p_id
	var data: Dictionary = Catalog.JOKERS[p_id] if p_kind == "joker" else Catalog.BUFFS[p_id]
	v.tooltip_text = "%s\n%s" % [TranslationServer.translate(data["name"]).to_upper(), TranslationServer.translate(data["desc"])]
	if p_kind == "joker":
		v.tooltip_text += "\n" + TranslationServer.translate(Catalog.TAGS[data["tag"]]["name"]).to_upper()
	if p_kind == "joker":
		# un solo dibujo por comodín; la rareza la marca el borde
		v._frame_tex = load(ART + "jokers/joker_bg.png")
		v._border_tex = load(ART + "jokers/border_%s.png" % data["rarity"])
		var art := ART + "jokers/art/%s.png" % p_id
		if ResourceLoader.exists(art):
			v._art_tex = load(art)
	else:
		v._frame_tex = load(ART + "jokers/buff.png")
	v._icon_tex = load(ART + "jokers/icons/%s.png" % p_id)
	return v


## Versión bloqueada: candado y, en el tooltip, cómo se consigue.
static func make_locked(p_id: String) -> JokerView:
	var v := JokerView.new()
	v.kind = "locked"
	v.id = p_id
	v.floating = false
	var u: Dictionary = Catalog.UNLOCKS[p_id]
	var have: int = Progress.stats.get(u["stat"], 0)
	v.tooltip_text = TranslationServer.translate("BLOQUEADO") + "\n%s (%d/%d)" % [TranslationServer.translate(u["text"]), mini(have, u["goal"]), u["goal"]]
	v._frame_tex = load(ART + "jokers/locked.png")
	return v


const EDITION_CODES := {"holo": 1, "ghost": 2, "gold": 3}


## Pone la edición y la añade al tooltip.
func set_edition(e: String) -> JokerView:
	edition = e
	if e != "" and Catalog.JOKER_EDITIONS.has(e):
		var ed: Dictionary = Catalog.JOKER_EDITIONS[e]
		tooltip_text += "\n%s: %s" % [(tr("EDICION ") + tr(ed["name"])).to_upper(), tr(ed["desc"])]
	queue_redraw()
	return self


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	material = _tilt.material
	_tilt.material.set_shader_parameter("foil_dark", 1.0)


func _ready() -> void:
	mouse_entered.connect(func():
		_hover = true
		if not Session.mobile:
			Audio.play_sfx("ui_hover", -14.0, randf_range(0.85, 0.95))
		queue_redraw())
	mouse_exited.connect(func(): _hover = false; _tilt.leave(); queue_redraw())


func _process(delta: float) -> void:
	_tilt.update(delta)
	# como en Angular, la flotación se pausa al pasar el ratón
	if floating and not _hover:
		_t += delta
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_tilt.motion(get_local_mouse_position())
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
	var off := Vector2(0, round(sin(_t * 2.0) * 1.5)) if floating else Vector2.ZERO
	if _frame_tex == null:
		return
	draw_texture(_frame_tex, off)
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
