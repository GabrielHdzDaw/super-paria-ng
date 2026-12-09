extends Control
## Menú principal (placeholder estilizado del paso 1).

@onready var _decor: Control = $Decor
@onready var _title: Label = $Center/Title

var _t := 0.0
var _floaters: Array[CardView] = []


func _ready() -> void:
	Audio.play_music("menu")
	var b := $Center/Panel/Buttons
	b.get_node("Arcade").pressed.connect(_not_yet.bind("ARCADE"))
	b.get_node("Run").pressed.connect(_not_yet.bind("RUN"))
	b.get_node("Zen").pressed.connect(_not_yet.bind("ZEN"))
	b.get_node("Gallery").pressed.connect(func(): Scenes.go("res://scenes/dev/art_gallery.tscn"))
	b.get_node("Quit").pressed.connect(get_tree().quit)
	for btn: Button in b.get_children():
		btn.mouse_entered.connect(Audio.play_sfx.bind("click", -8.0))
	_spawn_floaters()
	b.get_node("Arcade").grab_focus()


func _spawn_floaters() -> void:
	var picks := [["H", "A"], ["S", "K"], ["D", "Q"], ["C", "J"], ["H", "7"], ["S", "A"]]
	var spots := [Vector2(40, 40), Vector2(80, 250), Vector2(20, 150), Vector2(560, 60), Vector2(530, 220), Vector2(580, 140)]
	for i in picks.size():
		var c := CardView.new()
		c.suit = picks[i][0]
		c.value = picks[i][1]
		c.position = spots[i]
		c.rotation = deg_to_rad(randf_range(-14, 14))
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_meta("base", spots[i])
		c.set_meta("phase", randf() * TAU)
		_decor.add_child(c)
		_floaters.append(c)


func _process(delta: float) -> void:
	_t += delta
	for c in _floaters:
		var base: Vector2 = c.get_meta("base")
		var ph: float = c.get_meta("phase")
		c.position = (base + Vector2(0, sin(_t * 1.3 + ph) * 4)).round()
	_title.position.y = round(sin(_t * 2.0) * 2.0)


func _not_yet(mode: String) -> void:
	Audio.play_sfx("scratch", -6.0)
	var tw := create_tween()
	_title.text = "%s: PRONTO" % mode
	tw.tween_interval(1.0)
	tw.tween_callback(func(): _title.text = "SUPER PARIA")
