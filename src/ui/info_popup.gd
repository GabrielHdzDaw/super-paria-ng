extends CanvasLayer
## Recuadro flotante con la información de una carta, comodín o mejora. Sale
## al lado de lo que tienes bajo el ratón, con una flechita que lo señala:
## entra deslizándose desde la carta con un pequeño rebote y las líneas
## aparecen una tras otra. Sigue a la carta si se mueve (flotación, tilt).
##
##   InfoPopup.attach(control, func(): return InfoPopup.joker_info(id))
##
## Cada línea es [texto, color] o [texto, color, tamaño]; la primera es el título.

const WIDTH := 150.0
const GAP := 8.0

var _panel: PanelContainer
var _box: VBoxContainer
var _arrow: Control
var _target: Control
var _side := 1  # 1 = a la derecha de la carta, -1 = a la izquierda
var _tw: Tween


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 1)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_box)
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.draw.connect(_draw_arrow)
	_arrow.visible = false
	add_child(_arrow)


## Enseña el recuadro al pasar el ratón por `c`. `build` devuelve las líneas.
func attach(c: Control, build: Callable) -> void:
	c.tooltip_text = ""
	c.mouse_entered.connect(func(): show_for(c, build.call()))
	c.mouse_exited.connect(func(): hide_for(c))
	c.tree_exiting.connect(func(): hide_for(c, true))


func show_for(c: Control, lines: Array) -> void:
	if lines.is_empty():
		return
	_target = c
	for ch in _box.get_children():
		_box.remove_child(ch)
		ch.queue_free()
	var first := true
	for ln in lines:
		var size: int = ln[2] if ln.size() > 2 else 8
		var l: Label
		if first:
			l = UI.title(ln[0], 20, ln[1], 4)
		else:
			l = UI.text(ln[0], ln[1], size)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(WIDTH, 0)
		_box.add_child(l)
		first = false
	_panel.reset_size()
	_panel.size = Vector2(WIDTH + 12, 0)
	_panel.reset_size()
	var end := _place()
	# entrada: desde la carta, encogido y transparente, con rebote
	if _tw:
		_tw.kill()
	_panel.visible = true
	_arrow.visible = true
	_panel.pivot_offset = Vector2(0 if _side > 0 else _panel.size.x, _panel.size.y / 2)
	_panel.position = end - Vector2(10 * _side, 0)
	_panel.scale = Vector2(0.8, 0.9)
	_panel.modulate.a = 0.0
	_arrow.modulate.a = 0.0
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(_panel, "position", end, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_property(_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_property(_panel, "modulate:a", 1.0, 0.12)
	_tw.tween_property(_arrow, "modulate:a", 1.0, 0.12).set_delay(0.08)
	var i := 0
	for l in _box.get_children():
		l.modulate.a = 0.0
		_tw.tween_property(l, "modulate:a", 1.0, 0.14).set_delay(0.05 + 0.04 * i)
		i += 1
	Audio.play_sfx("ui_hover", -14.0, 1.25)


func hide_for(c: Control, now := false) -> void:
	if c != _target:
		return
	_target = null
	if _tw:
		_tw.kill()
	if now or not is_inside_tree():
		_panel.visible = false
		_arrow.visible = false
		return
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(_panel, "modulate:a", 0.0, 0.1)
	_tw.tween_property(_arrow, "modulate:a", 0.0, 0.08)
	_tw.tween_property(_panel, "position:x", _panel.position.x - 6 * _side, 0.1)
	_tw.chain().tween_callback(func():
		if _target == null:
			_panel.visible = false
			_arrow.visible = false)


## Calcula dónde va el recuadro (al lado que quepa) y coloca la flecha.
func _place() -> Vector2:
	var r := _target_rect()
	var s := _panel.size
	_side = 1
	var x := r.end.x + GAP
	if x + s.x > 636:
		_side = -1
		x = r.position.x - GAP - s.x
	var y := clampf(r.position.y + r.size.y / 2 - s.y / 2, 4, 356 - s.y)
	var cy := clampf(r.position.y + r.size.y / 2, y + 8, y + s.y - 8)
	_arrow.position = Vector2(x if _side > 0 else x + s.x, cy).round()
	_arrow.queue_redraw()
	return Vector2(x, y).round()


func _target_rect() -> Rect2:
	var xf := _target.get_global_transform_with_canvas()
	return Rect2(xf.origin, _target.size * xf.get_scale())


func _process(_d: float) -> void:
	if _target == null:
		return
	if not is_instance_valid(_target) or not _target.is_visible_in_tree():
		hide_for(_target, true)
		return
	# sigue a la carta (flota, se inclina) sin cortar la animación de entrada
	if _tw == null or not _tw.is_running():
		_panel.position = _place()
	else:
		_place()


func _draw_arrow() -> void:
	# triángulo que apunta a la carta, con borde crema como el panel
	var d := -_side
	_arrow.draw_colored_polygon(PackedVector2Array([Vector2(0, -5), Vector2(6 * d, 0), Vector2(0, 5)]), Palette.CREAM)
	_arrow.draw_colored_polygon(PackedVector2Array([Vector2(-1 * d, -3), Vector2(3 * d, 0), Vector2(-1 * d, 3)]), Palette.NIGHT)


# --- Contenido -----------------------------------------------------------------

static func _t(s: String) -> String:
	return CardStyle.words(TranslationServer.translate(s))


static func joker_info(id: String, edition := "", run: RoguelikeRun = null, owned := false) -> Array:
	var d: Dictionary = Catalog.JOKERS[id]
	var lines: Array = [[_t(d["name"]).to_upper(), Palette.RARITY[d["rarity"]]]]
	var rar: String = {"common": "COMUN", "uncommon": "POCO COMUN", "rare": "RARO", "legendary": "LEGENDARIO"}.get(d["rarity"], "")
	lines.append([_t("COMODIN ") + _t(rar), Palette.STONE])
	lines.append([_t(d["desc"]), Palette.CREAM])
	var tag: String = d["tag"]
	if tag == "leyenda":
		lines.append([_t("LEGENDARIO · SOLO UNO POR RUN"), Palette.GOLD])
	else:
		var tname := _t(Catalog.TAGS[tag]["name"]).to_upper()
		if run:
			var have: int = Catalog.tag_counts(run.jokers).get(tag, 0) + (0 if run.jokers.has(id) else 1)
			lines.append(["%s %d/%d" % [tname, mini(have, Catalog.SET_SIZE), Catalog.SET_SIZE], Palette.MINT if have >= Catalog.SET_SIZE else Palette.CYAN])
		else:
			lines.append([_t("ETIQUETA: ") + tname, Palette.CYAN])
		lines.append([_t("SET: ") + _t(Catalog.TAGS[tag]["bonus"]), Palette.STONE])
	if edition != "" and Catalog.JOKER_EDITIONS.has(edition):
		var e: Dictionary = Catalog.JOKER_EDITIONS[edition]
		lines.append([(_t("EDICION ") + _t(e["name"])).to_upper() + ": " + _t(e["desc"]), Palette.ORCHID])
	if run and run.jokers.has(id):
		var rank := mini(3, run.rank_of(id) + (0 if owned else 1))
		if rank >= 2:
			lines.append(["II   +10% " + _t("Combos"), Palette.GOLD])
		if rank == 3:
			var effect: String = {"oro": "+10 " + _t("Oro"), "tiempo": "+3 s", "vista": _t("Ojo") + " ×2", "guardia": _t("Escudo")}.get(tag, "+7500")
			effect = {"lucky_seven": "7000 / 14000 / 35000", "greed": "+7500  (≤10 s  +30000)", "elephant_memory": effect + " · " + _t("0 fallos") + " +15000"}.get(id, effect)
			lines.append(["III   ×3  >  " + effect, Palette.MINT])
	if run and owned:
		lines.append([_t("SE VENDE POR %d") % GameUnits.amount(run.sell_price(id)), Palette.GOLD])
	return lines


static func buff_info(id: String) -> Array:
	var d: Dictionary = Catalog.BUFFS[id]
	return [[_t(d["name"]).to_upper(), Palette.GOLD], [_t("MEJORA PERMANENTE"), Palette.STONE], [_t(d["desc"]), Palette.CREAM]]


## Carta de la tienda: nueva, mejora o edición.
static func shop_card_info(item: Dictionary) -> Array:
	var c: CardData = item["card"]
	if item["kind"] == "edition":
		var e: Dictionary = Catalog.EDITIONS[item["edition"]]
		return [[_t(e["name"]).to_upper() + " " + c.pretty(CardStyle.square()), Palette.ORCHID],
			[_t("EDICION PARA UNA CARTA DE TU MAZO"), Palette.STONE], [_t(e["desc"]), Palette.CREAM]]
	var s: Dictionary = Catalog.SPECIAL_CARDS[item["special"]]
	var head := _t("NUEVA ") if item["kind"] == "new" else _t("MEJORA ")
	var sub := _t("CARTA NUEVA PARA EL MAZO: ") + c.pretty(CardStyle.square()) if item["kind"] == "new" else _t("CONVIERTE TU ") + c.pretty(CardStyle.square())
	return [[head + _t(s["name"]).to_upper(), Palette.CYAN], [sub, Palette.STONE], [_t(s["desc"]), Palette.CREAM]]


## Carta del mazo (pestaña Mazo): especial y edición si las tiene.
static func deck_card_info(c: CardData) -> Array:
	var lines: Array = [[c.pretty(CardStyle.square()), Palette.CREAM]]
	if c.special != "":
		var s: Dictionary = Catalog.SPECIAL_CARDS[c.special]
		lines.append([_t(s["name"]).to_upper() + ": " + _t(s["desc"]), Palette.CYAN])
	if c.edition != "":
		var e: Dictionary = Catalog.EDITIONS[c.edition]
		lines.append([_t(e["name"]).to_upper() + ": " + _t(e["desc"]), Palette.ORCHID])
	if lines.size() == 1:
		lines.append([_t("CARTA NORMAL"), Palette.STONE])
	return lines
