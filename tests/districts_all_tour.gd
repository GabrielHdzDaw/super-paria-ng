extends "res://tests/screenshot_tour.gd"
## Capturas de los cinco barrios: mapa, tienda, evento y una mesa con rival.


func _tour() -> void:
	Progress.stats["tutorial_done"] = 1
	Tutorial.stop()
	Session.mode = Session.Mode.RUN
	for ante in range(1, 6):
		Session.run = RoguelikeRun.new(7 + ante, null, "classic", 0, {}, "classic")
		var run := Session.run
		run.ante = ante
		run._gen_map()
		run.phase = RoguelikeRun.Phase.MAP
		run.map_row = 0
		run.map_col = 0
		run.map_path.assign([[0, 0]])
		run.map[0][0]["kind"] = "board"
		var m = await _show("res://scenes/run/map.tscn")
		await _shot("z_%d_map" % ante, 0.8)
		m._set_scroll(m._scroll_range().x)
		await _shot("z_%d_map_boss" % ante, 0.3)
		run._roll_shop()
		run.phase = RoguelikeRun.Phase.SHOP
		await _show("res://scenes/run/hall.tscn")
		await _shot("z_%d_shop" % ante, 0.8)
		run.event_id = Catalog.EVENTS.keys()[ante]
		run.phase = RoguelikeRun.Phase.EVENT
		await _show("res://scenes/run/event.tscn")
		await _shot("z_%d_event" % ante, 0.8)
		run.node_kind = "board"
		run.phase = RoguelikeRun.Phase.HALL
		print("rival ", ante, " ", run.current_rival())
		await _show("res://scenes/run/game_screen.tscn") if false else await _show("res://scenes/game/game_screen.tscn")
		await _shot("z_%d_vs" % ante, 1.6)
