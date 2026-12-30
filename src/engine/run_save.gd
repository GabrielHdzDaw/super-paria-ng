extends RefCounted
## Solo estados entre mesas. Nunca se deserializan objetos ejecutables.

const FIELDS := [
	"seed_value", "deck_id", "ascension", "daily", "endless", "max_antes",
	"boss_extras", "actions", "phase", "ante", "board_in_ante", "boards_won",
	"carried_time", "score", "jokers", "buffs", "bosses",
	"second_chance_used", "shop_jokers", "joker_editions", "time_buys",
	"rerolls", "burns", "bought_time", "offer", "event_id", "event_pending",
	"map", "map_row", "map_col", "map_path", "node_kind", "elite_extra",
	"offer_editions", "buff_double", "events_seen", "stats", "unlocked", "meta", "style",
]


const EXTRAS := ["target_base", "fever", "fever_saved", "wager", "ranks", "reserved", "stock", "highlights"]

static func _pack(run: RoguelikeRun) -> PackedByteArray:
	var data := {"version": 1, "rng": run.rng._state, "count": run.deck.size()}
	for field in FIELDS + EXTRAS:
		data[field] = run.get(field)
	# Las mejoras de la tienda apuntan a la misma carta del mazo.
	var cards := run.deck.duplicate()
	var shop := []
	for item in run.shop_cards:
		var entry: Dictionary = item.duplicate()
		if not cards.has(item.card):
			cards.append(item.card)
		entry.card = cards.find(item.card)
		shop.append(entry)
	data.shop = shop
	data.cards = cards.map(func(c): return [c.suit, c.value, c.special, c.edition])
	return var_to_bytes(data)


static func _read(path: String) -> RoguelikeRun:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() < 9:
		return null
	var size := f.get_32()
	var checksum := f.get_32()
	if size != f.get_length() - 8:
		return null
	var payload := f.get_buffer(size)
	if hash(payload) != checksum:
		return null
	var data = bytes_to_var(payload)
	if not data is Dictionary or data.get("version") != 1 or not data.has_all(FIELDS):
		return null
	var run := RoguelikeRun.new(data.seed_value)
	for field in FIELDS + EXTRAS:
		if not data.has(field):
			continue
		if run.get(field) is Array:
			run.get(field).assign(data[field])
		else:
			run.set(field, data[field])
	if not data.has("target_base"):
		run.target_base = run.score
		run.score += int(data.get("chips", 0)) * GameUnits.BONUS
	run.rng = SeededRng.new(data.rng)
	var cards: Array[CardData] = []
	for c in data.cards:
		cards.append(CardData.new(c[0], c[1], c[2], c[3]))
	run.deck.assign(cards.slice(0, data.count))
	run.shop_cards.clear()
	for item in data.shop:
		item.card = cards[item.card]
		run.shop_cards.append(item)
	return run


static func restore(path: String) -> RoguelikeRun:
	var run := _read(path)
	return run if run else _read(path + ".bak")


static func save(path: String, run: RoguelikeRun) -> bool:
	var payload := _pack(run)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f:
		return false
	f.store_32(payload.size())
	f.store_32(hash(payload))
	f.store_buffer(payload)
	f.close()
	if not _read(tmp):
		return false
	if _read(path) and DirAccess.rename_absolute(path, path + ".bak") != OK:
		return false
	return DirAccess.rename_absolute(tmp, path) == OK


static func clear(path: String) -> bool:
	var ok := true
	for file in [path + ".bak", path, path + ".tmp"]:
		if FileAccess.file_exists(file) and DirAccess.remove_absolute(file) != OK:
			ok = false
	return ok
