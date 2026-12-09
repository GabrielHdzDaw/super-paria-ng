extends Control
## Galería de desarrollo en dos páginas: la baraja (52 cartas, dorso,
## especiales y marcos de comodín) y las ediciones con shader (cartas y
## comodines). Clic en una carta para voltearla. Esc para volver al menú.

const SUITS := ["H", "D", "S", "C"]
const VALUES := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]


## Página abierta (se conserva al volver a la galería).
static var page := 0

var _page_root: Control


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Palette.NIGHT
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	Audio.play_music("menu")
	_page_root = Control.new()
	_page_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page_root)
	# pestañas abajo a la derecha: baraja, ediciones y partida automática
	var tabs := HBoxContainer.new()
	tabs.name = "Tabs"
	tabs.position = Vector2(380, 336)
	tabs.add_theme_constant_override("separation", 4)
	add_child(tabs)
	for i in 3:
		var b := UI.button(["BARAJA", "EDICIONES", "PARTIDA"][i], _go.bind(i))
		b.custom_minimum_size = Vector2(80, 0)
		tabs.add_child(b)
	_build()


func _go(i: int) -> void:
	if i == 2:
		# partida que se juega sola: Zen sin errores, combo máximo, en bucle
		Session.start_autoplay()
		return
	page = i
	_build()


func _build() -> void:
	for c in _page_root.get_children():
		c.queue_free()
	var k := 0
	for b in get_node("Tabs").get_children():
		b.disabled = k == page
		k += 1
	if page == 0:
		_build_deck()
	else:
		_build_editions()


func add_child_page(n: Node) -> void:
	_page_root.add_child(n)


func _build_deck() -> void:
	for row in SUITS.size():
		for col in VALUES.size():
			var c := CardView.new()
			c.suit = SUITS[row]
			c.value = VALUES[col]
			c.position = Vector2(2 + col * 49, 2 + row * 66)
			c.pressed.connect(func(): Audio.play_sfx("flip"); c.flip(not c.face_up))
			add_child_page(c)
	var y := 2 + 4 * 66
	var extras := [["", false], ["gold", true], ["glass", true], ["clock", true], ["bomb", true]]
	for i in extras.size():
		var c := CardView.new()
		c.suit = SUITS[i % 4]
		c.value = ["7", "Q", "9", "4", "A"][i]
		c.face_up = extras[i][1]
		c.special = extras[i][0]
		c.position = Vector2(2 + i * 49, y)
		add_child_page(c)
	for i in 3:
		var r: String = ["common", "uncommon", "rare"][i]
		var t := TextureRect.new()
		t.texture = load("res://assets/art/placeholder/jokers/joker_%s.png" % r)
		t.position = Vector2(2 + (6 + i) * 49, y)
		add_child_page(t)
	var hint := Label.new()
	hint.text = tr("CLIC: VOLTEAR · DERECHO: MENU")
	hint.position = Vector2(10 * 49, y + 6)
	add_child_page(hint)


func _build_editions() -> void:
	var t := UI.title("EDICIONES (SHADER)", 20, Palette.GOLD)
	t.position = Vector2(12, 4)
	add_child_page(t)
	var hint := UI.text("PASA EL RATON PARA INCLINARLAS · CLIC: VOLTEAR", Palette.STONE)
	hint.position = Vector2(12, 28)
	add_child_page(hint)
	var cols := [["", "NORMAL"], ["holo", "HOLO"], ["ghost", "FANTASMA"], ["marked", "MARCADA"]]
	# cartas: un número y una figura por edición
	for i in cols.size():
		var x := 24 + i * 152
		var head := UI.text(tr(cols[i][1]), Palette.ORCHID if i > 0 else Palette.PARCHMENT)
		head.position = Vector2(x, 50)
		add_child_page(head)
		for k in 2:
			var c := CardView.new()
			c.suit = ["H", "S"][k]
			c.value = ["7", "K"][k]
			c.edition = cols[i][0]
			c.position = Vector2(x + k * 54, 70)
			c.pressed.connect(func(): Audio.play_sfx("flip"); c.flip(not c.face_up))
			add_child_page(c)
	# comodines: la misma fila con las ediciones de comodín
	var jcols := [["", "NORMAL"], ["holo", "HOLO"], ["ghost", "FANTASMA"], ["gold", "DORADO"]]
	for i in jcols.size():
		var x := 24 + i * 152
		var head := UI.text(tr(jcols[i][1]), Palette.ORCHID if i > 0 else Palette.PARCHMENT)
		head.position = Vector2(x, 150)
		add_child_page(head)
		var ids := ["royal_court", "photographic_memory"]
		for k in 2:
			var j := JokerView.make("joker", ids[k]).set_edition(jcols[i][0])
			j.floating = false
			j.position = Vector2(x + k * 54, 170)
			add_child_page(j)
		if jcols[i][0] != "":
			var d := UI.text(tr(Catalog.JOKER_EDITIONS[jcols[i][0]]["desc"]), Palette.STONE)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD
			d.custom_minimum_size = Vector2(140, 0)
			d.size = Vector2(140, 0)
			d.position = Vector2(x, 240)
			add_child_page(d)
	var note := UI.text("CARTAS: HOLO +1000 AL EMPAREJARLA · FANTASMA NO ROMPE EL COMBO · MARCADA ENSEÑA SU VALOR BOCA ABAJO", Palette.STONE)
	note.position = Vector2(12, 296)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(440, 0)
	note.size = Vector2(440, 0)
	add_child_page(note)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Scenes.go("res://scenes/main_menu.tscn")
