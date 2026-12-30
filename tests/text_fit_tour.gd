extends "res://tests/screenshot_tour.gd"
## Recorre todas las pantallas y avisa de los textos y botones que se salen.
## Con SP_MOBILE=1 (o SP_HANDHELD=1) se prueba la letra grande.
## SP_MOBILE=1 xvfb-run godot --path . --rendering-driver opengl3 --fixed-fps 60 res://tests/text_fit_tour.tscn

var _bad := {}


func _shot(name: String, wait := 0.5) -> void:
	# solo se dibujan las capturas: necesita --fixed-fps
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(wait).timeout
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	RenderingServer.render_loop_enabled = false
	_scan(name)


func _scan(shot: String) -> void:
	var screen := get_viewport().get_visible_rect().grow(1)
	for c: Control in get_tree().root.find_children("*", "Control", true, false):
		if not (c is Label or c is Button) or not c.is_visible_in_tree() or c.get("text") == "" or c.modulate.a < 0.1:
			continue
		var in_scroll := false
		var p := c.get_parent()
		while p:
			in_scroll = in_scroll or p is ScrollContainer
			p = p.get_parent()
		var r := c.get_global_rect()
		# un texto sin ajuste de línea necesita más ancho del que tiene
		var need := c.get_minimum_size().x
		var out := not in_scroll and not screen.encloses(r)
		var clipped: bool = c is Label and c.clip_text == false and need > c.size.x + 1.5
		if out or clipped:
			_bad["%s | %s | %s" % [shot, c.text.left(40).replace("\n", " "), "fuera" if out else "cortado"]] = r


func _tour() -> void:
	if OS.get_environment("SHOTS_ONLY") != "combat":
		await super()
	for scene in ["avatar/avatar_editor", "meta/upgrades", "versus/lobby", "records/records", "combat/deck_select"]:
		await _show("res://scenes/%s.tscn" % scene)
		await _shot("20_" + scene.get_file(), 0.8)
	Session.combat = CombatRun.new(3, "wall")
	Session.combat.finish_fight(true, 40)
	await _show("res://scenes/combat/camp.tscn")
	await _shot("21_premio", 0.8)
	Session.combat.step = 2
	Session.combat.phase = CombatRun.Phase.SHOP
	Session.combat.gems = 200
	await _show("res://scenes/combat/camp.tscn")
	await _shot("22_tienda", 0.8)
	# las mismas pantallas con cartas ilustradas
	Session.set_chosen_style(CardStyle.SQUARE)
	await _show("res://scenes/combat/deck_select.tscn")
	await _shot("24_mazos_ilustrada", 0.8)
	for deck in ["blood", "blade"]:
		Session.combat = CombatRun.new(3, deck, CardStyle.SQUARE)
		Session.combat.step = 6
		await _show("res://scenes/combat/fight.tscn")
		await _shot("25_combate_ilustrada_" + deck, 2.6)
	Session.combat.finish_fight(true, 40)
	await _show("res://scenes/combat/camp.tscn")
	await _shot("26_premio_ilustrada", 0.8)
	Session.combat.step = 2
	Session.combat.phase = CombatRun.Phase.SHOP
	Session.combat.gems = 200
	await _show("res://scenes/combat/camp.tscn")
	await _shot("27_tienda_ilustrada", 0.8)
	for t in 5:
		load("res://scenes/options/options.gd").tab = t
		await _show("res://scenes/options/options.tscn")
		await _shot("23_opciones_%d" % t, 0.6)
	for k in _bad:
		print("AVISO ", k, " ", _bad[k])
	print("text_fit: %d avisos" % _bad.size())
