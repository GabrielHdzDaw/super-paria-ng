extends "res://tests/screenshot_tour.gd"
## Capturas de la modalidad ILUSTRADA (cartas cuadradas y boosts).
## xvfb-run godot --path godot --rendering-driver opengl3 res://tests/square_tour.tscn


func _flip_pairs(e: GameEngine, n: int) -> void:
	for k in n:
		var hid := e.hidden_indices()
		for t0 in hid:
			var p := _pair_of(e, t0)
			if p >= 0:
				e.flip(t0)
				e.flip(p)
				break
		await get_tree().current_scene.rewards_done


func _tour() -> void:
	Progress.stats["tutorial_done"] = 1
	Session.set_chosen_style(CardStyle.SQUARE)
	await _show("res://scenes/main_menu.tscn")
	await _shot("sq_01_menu", 1.2)

	Session.use_chosen_style()
	Session.mode = Session.Mode.ARCADE
	var g = await _show("res://scenes/game/game_screen.tscn")
	await get_tree().create_timer(3.4).timeout
	await _flip_pairs(g.engine, 3)
	await _shot("sq_02_arcade", 0.2)

	# Run en la torre 5 (6 x 5) con boosts, cartas de efecto y ediciones
	Session.run = RoguelikeRun.new(42, null, "classic", 0, {}, "square")
	Session.mode = Session.Mode.RUN
	Session.active_style = "square"
	var run := Session.run
	run.ante = 5
	run.score = 23
	run.jokers.assign(["burning_heart", "royal_court", "hourglass", "pickpocket", "photographic_memory"])
	run.joker_editions = {"royal_court": "holo"}
	run.deck.assign(CardData.full_deck().slice(0, 30))
	var sp := ["bolt", "megaphone", "seed", "ladder", "court", "prism", "bonfire", "turbo"]
	for k in sp.size():
		run.deck[k * 2].special = sp[k]
	run.deck[1].edition = "holo"
	run.deck[3].edition = "ghost"
	run.deck[0].edition = "marked"
	run.deck[5].edition = "holo"
	g = await _show("res://scenes/game/game_screen.tscn")
	await get_tree().create_timer(6.0).timeout
	var e: GameEngine = g.engine
	# levanta todas las cartas con efecto para verlas
	for k in sp.size():
		var c: CardData = run.deck[k * 2]
		var at := e.cards.find(c)
		if at >= 0 and not e.matched[at]:
			e.flip(at)
			e.flip(_pair_of(e, at))
			await get_tree().current_scene.rewards_done
	await _flip_pairs(e, 3)
	await _shot("sq_03_run_6x5", 0.4)

	# tienda y boosts
	run.ante = 1
	run.deck.assign(CardData.suits_deck(["H", "S"]))
	run.deck[0].edition = "holo"
	run.deck[3].special = "shield"
	run.deck[3].edition = "ghost"
	run._roll_shop()
	run.phase = RoguelikeRun.Phase.SHOP
	var h = await _show("res://scenes/run/hall.tscn")
	await _shot("sq_04_shop", 0.8)
	h._set_tab("deck")
	await _shot("sq_05_deck", 0.3)
	h._set_tab("jokers")
	await _shot("sq_06_boosts", 0.3)
	var jv := (h as Node).find_children("*", "JokerView", true, false)
	if not jv.is_empty():
		InfoPopup.show_for(jv[0], InfoPopup.joker_info(run.jokers[0], "", run))
		await _shot("sq_06b_boost_info", 0.5)
		InfoPopup.hide_for(jv[0], true)

	run.phase = RoguelikeRun.Phase.PICK_JOKER
	run._offer_jokers()
	await _show("res://scenes/run/picker.tscn")
	await _shot("sq_07_picker", 1.0)

	# Jefe The Thief: cartas sin palo
	run.phase = RoguelikeRun.Phase.MAP
	run.node_kind = "boss"
	run.bosses[0] = "thief"
	g = await _show("res://scenes/game/game_screen.tscn")
	await get_tree().create_timer(7.0).timeout
	await _flip_pairs(g.engine, 2)
	await _shot("sq_08_thief", 0.3)

	Session.active_style = "square"
	await _show("res://scenes/collection/collection.tscn")
	await _shot("sq_09_collection", 0.8)
	var col = get_children().back()
	col.tab = "cards"
	col._rebuild()
	await _shot("sq_09b_collection_cards", 0.8)

	Session.set_chosen_style(CardStyle.CLASSIC)
	await _show("res://scenes/main_menu.tscn")
	await _shot("sq_10_menu_classic", 1.2)
