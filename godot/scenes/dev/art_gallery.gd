extends Control
## Galería de desarrollo: las 52 cartas, dorso, especiales y comodines.
## Clic en una carta para voltearla. Esc para volver al menú.

const SUITS := ["H", "D", "S", "C"]
const VALUES := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Palette.NIGHT
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	Audio.play_music("menu")
	for row in SUITS.size():
		for col in VALUES.size():
			var c := CardView.new()
			c.suit = SUITS[row]
			c.value = VALUES[col]
			c.position = Vector2(2 + col * 49, 2 + row * 66)
			c.pressed.connect(func(): Audio.play_sfx("flip"); c.flip(not c.face_up))
			add_child(c)
	var y := 2 + 4 * 66
	var extras := [["", false], ["gold", true], ["glass", true], ["clock", true], ["bomb", true]]
	for i in extras.size():
		var c := CardView.new()
		c.suit = SUITS[i % 4]
		c.value = ["7", "Q", "9", "4", "A"][i]
		c.face_up = extras[i][1]
		c.special = extras[i][0]
		c.position = Vector2(2 + i * 49, y)
		add_child(c)
	for i in 3:
		var r: String = ["common", "uncommon", "rare"][i]
		var t := TextureRect.new()
		t.texture = load("res://assets/art/placeholder/jokers/joker_%s.png" % r)
		t.position = Vector2(2 + (6 + i) * 49, y)
		add_child(t)
	var hint := Label.new()
	hint.text = tr("CLIC: VOLTEAR · DERECHO: MENU")
	hint.position = Vector2(10 * 49, y + 24)
	add_child(hint)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Scenes.go("res://scenes/main_menu.tscn")
