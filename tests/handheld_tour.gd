extends SceneTree
## Capturas de cada mesa a 640x480 y comprobación de que nada se sale ni se pisa.
## CASE=run SP_HANDHELD=1 xvfb-run -s "-screen 0 640x480x24" godot --path . \
##   --rendering-driver opengl3 --resolution 640x480 -f --fixed-fps 60 -s res://tests/handheld_tour.gd

const GAME := "res://scenes/game/game_screen.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var s = root.get_node("Session")
	var kind := OS.get_environment("CASE")
	root.get_node("Progress").stats["tutorial_done"] = 1
	s.settings.locale = OS.get_environment("LOC") if OS.has_environment("LOC") else "es"
	TranslationServer.set_locale(s.settings.locale)
	# solo se dibujan los fotogramas de las capturas: necesita --fixed-fps
	RenderingServer.render_loop_enabled = false
	s.active_style = "square" if kind.begins_with("square") else "classic"
	var path := GAME
	match kind:
		"arcade", "arcade_6x5", "square":
			s.settings.arcade_size = "6x5" if kind == "arcade_6x5" else "4x4"
			s.mode = s.Mode.ARCADE
		"zen": s.start_zen()
		"versus": s.start_versus(5)
		"combat", "combat_boss", "combat_break", "square_combat":
			s.combat = CombatRun.new(3, "wall", s.active_style)
			if kind == "combat_boss":
				s.combat.step = 8
			if kind == "combat_break":
				s.combat.step = 7
			path = "res://scenes/combat/fight.tscn"
		_:
			s.mode = s.Mode.RUN
			s.run = RoguelikeRun.new(42, null, "classic", 0, {}, "square" if kind == "square_run" else "classic")
			s.run.ante = 5 if kind in ["run_big", "square_run"] else 1
			s.run.jokers.assign(["burning_heart", "royal_court", "hourglass", "pickpocket", "photographic_memory"])
			if kind in ["run_boss", "run_rival", "run_final"]:
				var r = s.run
				r.ante = {"run_boss": 5, "run_rival": 1, "run_final": 5}[kind]
				r._gen_map()
				r.map_row = 0
				r.map_col = 0
				var node := "board" if kind == "run_rival" else "boss"
				r.map[0][0]["kind"] = node
				r._enter(node)
				if kind == "run_boss":
					r.bosses[4] = "mirror"
				r.stock.assign(["eye", "ice"])
				if kind == "run_rival":
					r.bet(0)
				if kind == "run_final":
					r.bosses[4] = Catalog.FINAL_BOSS
					r.test_stage = Catalog.FINAL_STAGES.size() - 1
	if kind not in ["zen", "versus"]:
		change_scene_to_file(path)
	while current_scene == null or current_scene.scene_file_path != path or root.get_node("Scenes").is_busy():
		await process_frame
	var g = current_scene
	var core = g.battle if path != GAME else g.engine
	if kind == "combat_break":
		g.battle.turn = 1  # el texto más largo
	var t := 0.0
	while core.status != (Battle.Status.PLAYING if path != GAME else GameEngine.Status.PLAYING) and t < 30.0:
		await process_frame
		t += 1.0 / 60.0
	await create_timer(0.3).timeout
	for n in 3:
		if kind != "versus":
			var hid: Array = core.hidden_indices() if path == GAME else core.hidden()
			for j in hid.slice(1):
				if core.cards[j].key() == core.cards[hid[0]].key():
					core.flip(hid[0])
					core.flip(j)
					break
		await create_timer(0.5).timeout
	await create_timer(1.6).timeout
	if kind == "run_final":
		g._sphere.focus(g._sphere.nearest())
		await create_timer(1.5).timeout
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/hh_%s.png" % kind)
	print("captura ", kind, " escala ", g.board.scale.x)
	quit()
