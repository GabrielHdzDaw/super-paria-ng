extends "res://tests/screenshot_tour.gd"
## Capturas del editor de personaje, la figurita en el mapa y el VS.


func _tour() -> void:
	Progress.stats["tutorial_done"] = 1
	Tutorial.stop()
	var ed = await _show("res://scenes/avatar/avatar_editor.tscn")
	await _shot("a_01_editor", 0.8)
	ed._next_preset()
	ed._next_preset()
	ed._next_preset()
	await _shot("a_02_preset", 0.3)
	ed._randomize()
	await _shot("a_03_random", 0.4)
	Avatar.save(Avatar.PRESETS[5])
	Session.mode = Session.Mode.RUN
	Session.run = RoguelikeRun.new(8, null, "classic", 0, {}, "classic")
	var run := Session.run
	run.phase = RoguelikeRun.Phase.MAP
	run.map_row = 0
	run.map_col = 0
	run.map_path.assign([[0, 0]])
	run.map[0][0]["kind"] = "board"
	await _show("res://scenes/run/map.tscn")
	await _shot("a_04_map", 0.9)
	run.node_kind = "board"
	run.phase = RoguelikeRun.Phase.HALL
	await _show("res://scenes/game/game_screen.tscn")
	await _shot("a_05_vs", 1.6)
	await _show("res://scenes/run/run_setup.tscn")
	await _shot("a_06_setup", 0.8)
