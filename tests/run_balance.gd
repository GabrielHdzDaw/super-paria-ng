extends SceneTree

# Stress test of combo and clock thresholds, not a model of human memory.
const P = RoguelikeRun.Phase

func _initialize() -> void:
	var missing := 0
	for seed_id in range(1, 1001):
		var run := RoguelikeRun.new(seed_id, [])
		var found := false
		for row in run.map:
			for node in row:
				if node.kind == "shop":
					found = true
		missing += int(not found)
	print("First maps without shops / 1000: ", missing)
	if "--maps" in OS.get_cmdline_user_args():
		quit()
		return
	for aim in [55, 70, 85, 95]:
		for spend in [false, true]:
			var results := [0, 0, 0, 0, 0]
			for seed_id in range(1, 201):
				var r := simulate(seed_id, aim, spend)
				results[0] += int(r.boards_won == 0)
				results[1] += int(r.lost_reason == "score")
				results[2] += int(r.lost_reason == "time")
				results[3] += int(r.phase == P.WON)
				results[4] += r.chips
			print(aim, " spend=", spend, " first_loss/score/time/won/chips_total ", results)
	quit()

func simulate(seed_id: int, aim: int, spend: bool) -> RoguelikeRun:
	var r := RoguelikeRun.new(seed_id, [])
	var dice := RandomNumberGenerator.new()
	dice.seed = 10000 + seed_id
	while r.phase not in [P.LOST, P.WON]:
		match r.phase:
			P.HALL:
				play(r.start_board(), dice, aim, r.miss_show_time())
				r.finish_board()
			P.MAP:
				var paths := r.choices()
				r.choose_node(paths[dice.randi_range(0, paths.size() - 1)])
			P.SHOP:
				if spend:
					for i in r.shop_jokers.size():
						r.buy_joker(i)
					while r.buy_time():
						pass
				r.leave_shop()
			P.PICK_JOKER:
				if r.offer.is_empty() or not r.pick_joker(r.offer[0]):
					r.skip_joker()
			P.PICK_BUFF:
				r.pick_buff(r.offer[0])
			P.EVENT:
				r.resolve_event(1 if r.event_option_ok(1) else 0)
	return r

func play(e: GameEngine, dice: RandomNumberGenerator, aim: int, delay: float) -> void:
	e.start()
	var elapsed := 0.0
	while e.status == GameEngine.Status.PLAYING:
		if e.locked:
			if e.second == -1:
				e.resume_wave()
			else:
				e.hide_miss()
			continue
		elapsed += 1.4
		while elapsed >= 1.0:
			e.tick()
			elapsed -= 1.0
		if e.locked or e.status != GameEngine.Status.PLAYING:
			continue
		var hidden := e.hidden_indices()
		var a := e.first
		if a < 0:
			a = hidden.pop_at(dice.randi_range(0, hidden.size() - 1))
		var hit := dice.randi_range(1, 100) <= aim
		var b: int = hidden[0]
		for i in hidden:
			if e.is_pair(e.cards[a], e.cards[i]) == hit:
				b = i
				break
		var before := e.misses
		e.flip(a)
		e.flip(b)
		if before < e.misses:
			elapsed += delay
