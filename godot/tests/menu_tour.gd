extends Node
## Capturas del menú principal con cada opción, y comprobación de que ratón,
## teclado y (con SP_MOBILE=1) toques hacen lo que deben.
##   xvfb-run godot --path . --rendering-driver opengl3 res://tests/menu_tour.tscn -- carpeta
##   SHOTS_RUN=1 añade una run guardada (sale CONTINUAR); SHOTS_LOCALE=en, en inglés.

var _out := "user://menu"
var _fails := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	Session.save_path = "user://tour_run.bin"
	Session.run = RoguelikeRun.new(42) if OS.has_environment("SHOTS_RUN") else null
	if Session.run:
		Session.run.phase = RoguelikeRun.Phase.MAP
	if OS.has_environment("SHOTS_LOCALE"):
		Session.settings["locale"] = OS.get_environment("SHOTS_LOCALE")
		Session.apply_settings()
	# deja de ser la escena actual para seguir vivo al cambiar de escena
	var tree := get_tree()
	await tree.process_frame
	tree.current_scene = null
	tree.change_scene_to_file("res://scenes/main_menu.tscn")
	await tree.scene_changed
	await _wait(0.4)
	await _tour()
	print("menu_tour: ", "OK" if _fails == 0 else "%d FALLOS" % _fails)
	get_tree().quit(mini(_fails, 1))


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FALLO: ", what)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _mouse(at: Vector2, click := false) -> void:
	var p := get_viewport().get_final_transform() * at
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	Input.parse_input_event(m)
	await _wait(0.05)
	if click:
		for down in [true, false]:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = down
			b.position = p
			b.global_position = p
			Input.parse_input_event(b)
			await _wait(0.05)


func _key(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(0.05)


func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _tour() -> void:
	var menu := get_tree().current_scene
	var touch := Session.mobile
	for b: ModeButton in menu._buttons:
		_check(b.text_width() <= b.size.x, "el texto de %s cabe" % b.kind)
		for o: ModeButton in menu._buttons:
			_check(o == b or not o.get_global_rect().intersects(b.get_global_rect()), "%s y %s no se pisan" % [b.kind, o.kind])
	for kind: String in menu._buttons.map(func(b): return b.kind):
		await _mouse(_center(menu._button(kind)), touch and menu._selected != kind)
		_check(menu._selected == kind and menu._stage == "mode", "señalar %s" % kind)
		await _wait(0.6)
		await _shot("1_" + kind)
	# teclado: abajo desde RUN lleva a ARCADE
	menu._select("run")
	await _key("ui_down")
	_check(menu._selected == "arcade", "teclado abajo")
	# entrar en Arcade: modalidad y tamaño
	await _mouse(_center(menu._button("arcade")), true)
	_check(menu._stage == "style", "clic en ARCADE")
	await _wait(0.6)
	for kind in CardStyle.ALL:
		menu._select(kind)
		await _wait(0.6)
		await _shot("2_" + kind)
	menu._select("classic")
	await _key("ui_accept")
	_check(menu._stage == "size", "elegir modalidad")
	await _wait(0.6)
	for kind in ["size_4x4", "size_6x5"]:
		menu._select(kind)
		await _wait(0.6)
		await _shot("3_" + kind)
	# atrás dos veces
	await _key("ui_cancel")
	_check(menu._stage == "style", "volver a modalidad")
	await _wait(0.6)
	await _mouse(_center(menu._button("back")), true)
	_check(menu._stage == "mode" and menu._selected == "arcade", "volver a modos")
	await _wait(0.6)
	# minijuego: coger una carta de detrás y soltarla sobre su pareja
	var a: CardView = menu._floaters[0]
	var b: CardView = menu._floaters[1]
	var half := CardView.view_size() / 2
	var from := Vector2.INF
	for x in range(2, int(half.x * 2), 4):
		for y in range(2, int(half.y * 2), 4):
			var p: Vector2 = a.global_position + Vector2(x, y)
			if menu._card_at(p - menu.global_position) == a and not menu._over_ui(p):
				from = p
	_check(from != Vector2.INF, "hay un trozo de carta que coger")
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	m.position = get_viewport().get_final_transform() * from
	Input.parse_input_event(m)
	await _wait(0.05)
	_check(menu._drag == a, "coger la carta")
	await _mouse(from + b.global_position - a.global_position)
	await _wait(0.1)
	await _shot("4_arrastrar")
	var up := m.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(0.1)
	_check(not menu._floaters.has(a) and not menu._floaters.has(b), "emparejar")
	await _wait(1.2)
	_check(menu._floaters.size() == 6, "salen dos cartas nuevas")
