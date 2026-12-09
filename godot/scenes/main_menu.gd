extends Control
## Menú principal (placeholder estilizado del paso 1).

@onready var _decor: Control = $Decor
@onready var _title: Control = $Center/Title

var _t := 0.0
var _floaters: Array[CardView] = []


func _ready() -> void:
	Audio.play_music("menu")
	# el fondo del menú cambia de forma y color cada 5 s
	($Background as BattleBackground).cycle(5.0)
	var b := $Center/Panel/Buttons
	b.get_node("Arcade").pressed.connect(Session.start_arcade)
	b.get_node("Run").pressed.connect(Session.setup_run)
	b.get_node("Zen").pressed.connect(Session.start_zen)
	b.get_node("Options").pressed.connect(func(): Scenes.go("res://scenes/options/options.tscn"))
	var coll := Button.new()
	coll.text = tr("COLECCION")
	coll.pressed.connect(func(): Scenes.go("res://scenes/collection/collection.tscn"))
	b.add_child(coll)
	b.move_child(coll, b.get_node("Options").get_index())
	if Session.has_run():
		var cont := Button.new()
		cont.text = tr("CONTINUAR RUN")
		cont.pressed.connect(Session.continue_run)
		b.add_child(cont)
		b.move_child(cont, 0)
	# la galería dev no va en las builds exportadas (se excluye scenes/dev)
	b.get_node("Gallery").visible = OS.has_feature("editor")
	b.get_node("Gallery").pressed.connect(func(): Scenes.go("res://scenes/dev/art_gallery.tscn"))
	b.get_node("Quit").pressed.connect(get_tree().quit)
	# en Android se sale con el botón atrás
	b.get_node("Quit").visible = not Session.mobile
	for btn: Button in b.get_children():
		btn.mouse_entered.connect(Audio.play_sfx.bind("click", -8.0))
	_spawn_floaters()
	Parallax.register($Center, 3.0)
	Parallax.register($Version, 1.0)
	if Session.records["arcade"] > 0 or Session.records["run"] > 0:
		$Version.text = tr("RECORD ARCADE %d  ·  RUN %d") % [Session.records["arcade"], Session.records["run"]]
	if Session.demo:
		$Version.text = "DEMO  ·  " + $Version.text
	# la galería de arte es una herramienta de desarrollo: no va en las builds
	b.get_node("Gallery").visible = OS.is_debug_build() and not Session.demo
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
		c.tilt_enabled = false
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_meta("base", spots[i])
		c.set_meta("phase", randf() * TAU)
		c.set_meta("depth", [9.0, 12.0, 7.0, 10.0, 13.0, 8.0][i])
		_decor.add_child(c)
		_floaters.append(c)


func _process(delta: float) -> void:
	_t += delta
	for c in _floaters:
		var base: Vector2 = c.get_meta("base")
		var ph: float = c.get_meta("phase")
		c.position = (base + Vector2(0, sin(_t * 1.3 + ph) * 4)).round() + Parallax.offset(c.get_meta("depth"))


