class_name Replay
extends RefCounted
## Repite una run a partir de su cabecera y su registro de decisiones. Como el
## motor es determinista, la puntuación repetida tiene que coincidir con la
## declarada: así se valida una puntuación antes de subirla a un ranking (y lo
## mismo podrá hacer un servidor en el modo online).


## Repite la run y la devuelve en su estado final (o null si el registro no encaja).
static func play(header: Dictionary, actions: Array) -> RoguelikeRun:
	var unlocked: Variant = header.get("unlocked")
	var run := RoguelikeRun.new(int(header["seed"]), unlocked, str(header["deck"]), int(header["ascension"]), header.get("meta", {}), str(header.get("style", "classic")))
	run.max_antes = int(header.get("max_antes", RoguelikeRun.ANTES))
	run.daily = header.get("daily", "")
	for a in actions:
		if not _apply(run, a):
			return null
	return run


static func _apply(run: RoguelikeRun, a: Array) -> bool:
	match a[0]:
		"board":
			if run.phase != RoguelikeRun.Phase.HALL:
				return false
			var e := run.start_board()
			for inp in a[1]:
				if inp is String:
					if inp in ["use0", "use1"]:
						if not e.use_tool(int(inp.right(1))):
							return false
						continue
					match inp:
						"s":
							e.start()
						"t":
							e.tick()
						"h":
							e.hide_miss()
						"w":
							e.resume_wave()
				elif not e.flip(int(inp)):
					return false
			if e.status == GameEngine.Status.PLAYING:
				return false
			run.finish_board()
			return true
		"hold_card":
			return run.reserve_card(int(a[1]))
		"reserve":
			return run.reserve(int(a[1]))
		"bet":
			return run.bet(int(a[1]))
		"tool":
			return run.buy_tool(a[1])
		"buy_joker":
			return run.buy_joker(int(a[1]))
		"buy_card":
			return run.buy_card(int(a[1]))
		"time":
			return run.buy_time()
		"reroll":
			return run.reroll()
		"burn":
			var i := int(a[1])
			return i >= 0 and i < run.deck.size() and run.burn(run.deck[i])
		"sell":
			return run.sell_joker(a[1])
		"pick_joker":
			return run.pick_joker(a[1])
		"skip":
			if run.phase != RoguelikeRun.Phase.PICK_JOKER:
				return false
			run.skip_joker()
			return true
		"pick_buff":
			return run.pick_buff(a[1])
		"event":
			return run.resolve_event(int(a[1]))
		"endless":
			return run.go_endless()
		"node":
			return run.choose_node(int(a[1]))
		"leave":
			return run.leave_shop()
	return false


## ¿La puntuación declarada sale de repetir la run?
static func verify(header: Dictionary, actions: Array, score: int) -> bool:
	var r := play(header, actions)
	return r != null and r.score == score


## Registro compacto para guardarlo o enviarlo (JSON comprimido en base64).
static func pack(header: Dictionary, actions: Array) -> String:
	var raw := JSON.stringify({"h": header, "a": actions}).to_utf8_buffer()
	var z := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	return "%d:%s" % [raw.size(), Marshalls.raw_to_base64(z)]


static func unpack(blob: String) -> Dictionary:
	var parts := blob.split(":", true, 1)
	if parts.size() != 2:
		return {}
	var raw := Marshalls.base64_to_raw(parts[1]).decompress(int(parts[0]), FileAccess.COMPRESSION_DEFLATE)
	var d = JSON.parse_string(raw.get_string_from_utf8())
	return d if d is Dictionary else {}
