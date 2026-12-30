extends Control
## Galería de desarrollo en dos páginas: la baraja (52 cartas, dorso,
## especiales y marcos de comodín) y las ediciones con shader (cartas y
## comodines), más los fondos y las peleas de prueba. Clic en una carta para voltearla. Esc para volver al menú.

const SUITS := ["H", "D", "S", "C"]
const VALUES := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]


## Página abierta (se conserva al volver a la galería).
static var page := 0

var _page_root: Control


func _ready() -> void:
	Session.leave_practice()  # si se vuelve de una pelea sin jugarla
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
	tabs.position = Vector2(168, 336)
	tabs.add_theme_constant_override("separation", 4)
	add_child(tabs)
	for i in 5:
		var b := UI.button(["BARAJA", "EDICIONES", "FONDOS", "PARTIDA", "PELEAS"][i], _go.bind(i))
		b.custom_minimum_size = Vector2(80, 0)
		tabs.add_child(b)
	_build()


func _go(i: int) -> void:
	if i == 3:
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
	match page:
		0: _build_deck()
		1: _build_editions()
		4: _build_fights()
		_: _build_backgrounds()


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
	# un comodín de cada rareza: mismo tipo de carta, cambia el borde
	var rarities := ["common", "uncommon", "rare", "legendary"]
	for i in rarities.size():
		for jid in Catalog.JOKERS:
			if Catalog.JOKERS[jid]["rarity"] == rarities[i]:
				var j := JokerView.make("joker", jid)
				j.floating = false
				j.position = Vector2(2 + (6 + i) * 49, y)
				add_child_page(j)
				break
	var hint := Label.new()
	hint.text = tr("CLIC: VOLTEAR · DERECHO: MENU")
	UI.tight(hint)
	hint.position = Vector2(10 * 49 + 2, y + 6)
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
	var note := UI.text("CARTAS: HOLO +10000 AL EMPAREJARLA · FANTASMA NO ROMPE EL COMBO · MARCADA ENSEÑA SU VALOR BOCA ABAJO", Palette.STONE)
	UI.tight(note)
	note.position = Vector2(12, 296)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(440, 0)
	note.size = Vector2(440, 0)
	add_child_page(note)


# --- Peleas ---------------------------------------------------------------------
# Una mesa suelta contra cualquier rival o jefe. Los rivales juegan en su
# barrio; los jefes, en el que se elija (cambia el tablero y la dificultad).

static var fight_ante := 1
static var fight_stage := 0
## Modalidad de las cartas en las peleas. Empieza en la del menú y no la cambia.
static var fight_style := ""


func _build_fights() -> void:
	var t := UI.title("PELEAS", 20, Palette.GOLD)
	t.position = Vector2(14, 2)
	add_child_page(t)
	if fight_style == "":
		fight_style = Session.chosen_style()
	var styles := HBoxContainer.new()
	styles.name = "Styles"
	styles.position = Vector2(620 - 180, 4)
	styles.add_theme_constant_override("separation", 4)
	add_child_page(styles)
	for s: String in CardStyle.ALL:
		var b := UI.button(CardStyle.NAMES[s], func():
			fight_style = s
			_build())
		b.custom_minimum_size = Vector2(88, 0)
		b.disabled = s == fight_style
		styles.add_child(b)
	_fight_label("RIVALES", Vector2(14, 28))
	var ids := Rival.ROSTER.keys()
	for i in ids.size():
		var rd: Dictionary = Rival.ROSTER[ids[i]]
		var at := 1
		for a in range(1, RoguelikeRun.ANTES + 1):
			if Districts.of(a)["id"] == rd["district"]:
				at = a
		_fight_button(load("res://assets/art/districts/rival_%s.png" % ids[i]), rd["name"], Vector2(14 + (i % 10) * 61, 40 + (i / 10) * 56),
			Session.start_fight.bind("rival", ids[i], at, 0, fight_style))
	_fight_label("JEFES", Vector2(14, 156))
	var bosses := Catalog.BOSSES.keys()
	for i in bosses.size():
		var id: String = bosses[i]
		var pos := Vector2(14 + (i % 10) * 61, 168 + (i / 10) * 56)
		var final := id == Catalog.FINAL_BOSS
		_fight_button(load(Catalog.boss_icon(id)), tr(Catalog.BOSSES[id]["name"]), pos, func():
			Session.start_fight("boss", id, RoguelikeRun.ANTES if final else fight_ante, fight_stage if final else 0, fight_style))
	var last := Catalog.FINAL_STAGES.size()
	var row := HBoxContainer.new()
	row.position = Vector2(14, 288)
	row.add_theme_constant_override("separation", 6)
	add_child_page(row)
	row.add_child(UI.button(tr("JEFES EN EL BARRIO %d") % fight_ante, func():
		fight_ante = fight_ante % RoguelikeRun.ANTES + 1
		_build()))
	row.add_child(UI.button(tr("EL GRAN CRUPIER DESDE LA MESA %d DE %d") % [fight_stage + 1, last], func():
		fight_stage = (fight_stage + 1) % last
		_build()))
	row.add_child(UI.button("LA ESFERA", func():
		Session.start_fight("boss", Catalog.FINAL_BOSS, RoguelikeRun.ANTES, last - 1, fight_style)))


func _fight_label(text: String, pos: Vector2) -> void:
	var l := UI.text(text, Palette.PARCHMENT)
	l.position = pos
	add_child_page(l)


func _fight_button(icon: Texture2D, who: String, pos: Vector2, start: Callable) -> void:
	var b := Button.new()
	b.icon = icon
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.position = pos
	b.size = Vector2(57, 40)
	b.tooltip_text = who
	b.pressed.connect(start)
	add_child_page(b)
	# los nombres largos se recortan: entero sale al señalar el botón
	var frame := Control.new()
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.position = pos + Vector2(0, 40)
	frame.size = Vector2(58, 14)
	add_child_page(frame)
	var l := UI.text(who, Palette.CREAM)
	frame.add_child(l)
	l.position.x = maxf(0.0, roundf((57 - l.get_minimum_size().x) / 2))


# --- Fondos ---------------------------------------------------------------------
# Cada fondo del juego es una combinación de patrón (P), paleta y distorsión
# (D). Aquí se ven todos los patrones con la paleta y distorsión elegidas
# abajo; clic en uno para verlo a pantalla completa con su id.

const PATTERN_NAMES := ["ROMBOS", "ANILLOS", "RAYAS", "TABLERO", "ONDAS", "ESPIRAL", "PLASMA",
	"TUNEL", "RAYOS", "CUADRADOS", "ZIGZAG", "LUNARES", "PANAL", "REMOLINO", "CUADRICULA"]
const DIST_NAMES := ["HORIZONTAL", "ENTRELAZADA", "VERTICAL", "BAMBOLEO", "REMOLINO", "ENTREL. VERT."]

static var bg_pal := "neon"
static var bg_dist := 0
var _preview: Control


func _build_backgrounds() -> void:
	var t := UI.title("FONDOS", 20, Palette.GOLD)
	t.position = Vector2(14, 2)
	add_child_page(t)
	var id := UI.text(tr("PALETA %s · D%d %s · CLIC EN UN PATRON PARA VERLO EN GRANDE") % [bg_pal.to_upper(), bg_dist, tr(DIST_NAMES[bg_dist])], Palette.STONE)
	id.position = Vector2(110, 10)
	add_child_page(id)
	var tile := Vector2(112, 46)
	for i in PATTERN_NAMES.size():
		var pos := Vector2(14 + (i % 5) * (tile.x + 6), 30 + (i / 5) * (tile.y + 16))
		var bg := BattleBackground.new()
		bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
		bg.position = pos
		bg.size = tile
		bg.set_resolution(tile)
		bg.show_combo(bg_pal, i, bg_dist, -1, 0.0, 0.8, 3.0)
		bg.mouse_filter = Control.MOUSE_FILTER_STOP
		bg.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				Audio.ui("select")
				_open_preview(i))
		add_child_page(bg)
		var l := UI.text("P%02d %s" % [i, tr(PATTERN_NAMES[i])], Palette.CREAM)
		l.position = pos + Vector2(0, tile.y + 1)
		add_child_page(l)
	# paletas: hay muchas, así que se pasan con < > (clic derecho: atrás);
	# debajo, las vecinas para ver por dónde vas
	var keys: Array = BattleBackground.PALETTES.keys()
	var at := keys.find(bg_pal)
	var row := HBoxContainer.new()
	row.position = Vector2(14, 222)
	row.add_theme_constant_override("separation", 4)
	add_child_page(row)
	var step := func(d: int):
		bg_pal = keys[posmod(at + d, keys.size())]
		_build()
	var prev := UI.button("<", step.bind(-1))
	prev.set_meta("sfx", "tab")
	row.add_child(prev)
	var cur := Button.new()
	cur.text = "%s  (%d/%d)" % [bg_pal.to_upper(), at + 1, keys.size()]
	cur.icon = _swatch(bg_pal)
	cur.expand_icon = false
	cur.custom_minimum_size = Vector2(200, 0)
	cur.set_meta("sfx", "tab")
	cur.pressed.connect(step.bind(1))
	row.add_child(cur)
	var next := UI.button(">", step.bind(1))
	next.set_meta("sfx", "tab")
	row.add_child(next)
	var strip := HFlowContainer.new()
	strip.position = Vector2(14, 248)
	strip.size = Vector2(612, 0)
	strip.add_theme_constant_override("h_separation", 2)
	strip.add_theme_constant_override("v_separation", 2)
	add_child_page(strip)
	for k in keys.size():
		var sw := TextureButton.new()
		sw.texture_normal = _swatch(keys[k])
		sw.tooltip_text = keys[k].to_upper()
		sw.ignore_texture_size = true
		sw.stretch_mode = TextureButton.STRETCH_SCALE
		sw.custom_minimum_size = Vector2(24, 9) if k != at else Vector2(24, 12)
		sw.set_meta("sfx", "tab")
		sw.pressed.connect(func():
			bg_pal = keys[k]
			_build())
		strip.add_child(sw)
	var dists := HBoxContainer.new()
	dists.position = Vector2(14, 296)
	dists.add_theme_constant_override("separation", 4)
	add_child_page(dists)
	for d in DIST_NAMES.size():
		var b := Button.new()
		b.text = "D%d %s" % [d, tr(DIST_NAMES[d])]
		b.disabled = d == bg_dist
		b.set_meta("sfx", "tab")
		b.pressed.connect(func():
			bg_dist = d
			_build())
		dists.add_child(b)


## Muestra de los 4 colores de una paleta (icono del botón).
func _swatch(pal: String) -> Texture2D:
	var img := Image.create(16, 6, false, Image.FORMAT_RGBA8)
	var cols: Array = BattleBackground.PALETTES[pal]
	for i in 4:
		img.fill_rect(Rect2i(i * 4, 0, 4, 6), BattleBackground.col(cols[i]))
	return ImageTexture.create_from_image(img)


func _open_preview(i: int) -> void:
	_preview = Control.new()
	_preview.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_preview)
	var bg := BattleBackground.new()
	bg.show_combo(bg_pal, i, bg_dist)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			_close_preview())
	_preview.add_child(bg)
	var p := PanelContainer.new()
	p.position = Vector2(12, 10)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.add_child(p)
	var l := UI.title("P%02d · %s · D%d" % [i, bg_pal.to_upper(), bg_dist], 20, Palette.GOLD)
	p.add_child(l)
	var sub := UI.text(tr("%s · %s · CLIC PARA CERRAR") % [tr(PATTERN_NAMES[i]), tr(DIST_NAMES[bg_dist])], Palette.CREAM)
	sub.position = Vector2(14, 56)
	_preview.add_child(sub)


func _close_preview() -> void:
	Audio.ui("back")
	_preview.queue_free()
	_preview = null


func _input(event: InputEvent) -> void:
	if _preview and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_preview()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Scenes.go("res://scenes/main_menu.tscn")
