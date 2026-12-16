extends "res://tests/screenshot_tour.gd"
## Capturas del boceto de barrios (mapa del Puerto, tienda y evento).


func _tour() -> void:
	Progress.stats["tutorial_done"] = 1
	Tutorial.stop()
	Session.mode = Session.Mode.RUN
	Session.run = RoguelikeRun.new(7, null, "classic", 0, {}, "classic")
	var run := Session.run
	run.phase = RoguelikeRun.Phase.MAP
	var m = await _show("res://scenes/run/map.tscn")
	await _shot("d_01_map_intro", 0.3)
	await _shot("d_02_map_start", 2.2)
	# un par de pasos por el camino
	run.map_row = 1
	run.map_col = 0
	run.map_path.assign([[0, 0], [1, 0]])
	m = await _show("res://scenes/run/map.tscn")
	await _shot("d_03_map_mid", 1.0)
	m._set_scroll(m._scroll_range().x)
	m._show_zone(run.map.size() - 1, 0)
	await _shot("d_04_map_boss", 0.5)
	run._roll_shop()
	run.phase = RoguelikeRun.Phase.SHOP
	await _show("res://scenes/run/hall.tscn")
	await _shot("d_05_shop", 1.0)
	run.event_id = Catalog.EVENTS.keys()[0]
	run.phase = RoguelikeRun.Phase.EVENT
	await _show("res://scenes/run/event.tscn")
	await _shot("d_06_event", 1.0)
