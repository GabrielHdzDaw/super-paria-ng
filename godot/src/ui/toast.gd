extends CanvasLayer
## Avisos de "¡DESBLOQUEADO!" que bajan desde arriba, en cola.

var _queue: Array = []
var _busy := false


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	Progress.unlocked.connect(func(id, kind): _queue.append([id, kind]); _next())


## Aviso de texto suelto, con la misma animación.
func say(text: String) -> void:
	_queue.append([text, "text"])
	_next()


func _next() -> void:
	if _busy or _queue.is_empty():
		return
	_busy = true
	var item: Array = _queue.pop_front()
	var id: String = item[0]
	var kind: String = item[1]
	var panel := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	if kind == "text":
		row.add_child(UI.title(id, 20, Palette.GOLD))
	elif kind == "joker":
		var jv := JokerView.make("joker", id)
		jv.floating = false
		row.add_child(jv)
	elif kind == "deck":
		var back := TextureRect.new()
		back.texture = load("res://assets/art/placeholder/cards/back_%s.png" % id)
		row.add_child(back)
	else:
		var cv := CardView.from_data(CardData.new("H", "7", id), true)
		cv.tilt_enabled = false
		row.add_child(cv)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	if kind != "text":
		_fill(v, id, kind)
	add_child(panel)
	await get_tree().process_frame
	panel.position = Vector2(round(320 - panel.size.x / 2), -panel.size.y - 4)
	Audio.play_sfx("wow" if kind != "text" else "click", -2.0)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "position:y", 8.0, 0.4)
	tw.tween_interval(2.6)
	tw.tween_property(panel, "position:y", -panel.size.y - 4, 0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	await tw.finished
	panel.queue_free()
	_busy = false
	_next()


func _fill(v: VBoxContainer, id: String, kind: String) -> void:
	v.add_child(UI.title("DESBLOQUEADO!", 20, Palette.GOLD))
	var data: Dictionary = {"joker": Catalog.JOKERS, "deck": Catalog.DECKS}.get(kind, Catalog.SPECIAL_CARDS)[id]
	var label: String = {"joker": "COMODIN ", "deck": "MAZO "}.get(kind, "CARTA ")
	v.add_child(UI.text(tr(label) + tr(data["name"]).to_upper(), Palette.CREAM))
	var desc := UI.text(tr(data["desc"]), Palette.PARCHMENT)
	v.add_child(desc)
