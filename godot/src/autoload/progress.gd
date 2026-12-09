extends Node
## Progreso entre partidas: estadísticas acumuladas y desbloqueos.
## Se guarda en user://progress.cfg. Los logros están en Catalog.UNLOCKS.

signal unlocked(id: String, kind: String)

const PATH := "user://progress.cfg"

var stats := {
	"max_combo": 0, "combos_closed": 0, "flawless_boards": 0, "runs_won": 0, "runs_lost": 0,
	"bosses_beaten": 0, "jokers_sold": 0, "specials_bought": 0, "gold_matched": 0, "chips_total": 0, "events_seen": 0,
}
var unlocked_ids: Array = []


func _ready() -> void:
	for b in Catalog.BOSSES:
		stats["boss_" + b] = 0
	_load()


func is_unlocked(id: String) -> bool:
	return not Catalog.is_locked_by_default(id) or unlocked_ids.has(id)


func add(stat: String, n := 1) -> void:
	stats[stat] = stats.get(stat, 0) + n
	_check()


func record_max(stat: String, value: int) -> void:
	if value > stats.get(stat, 0):
		stats[stat] = value
		_check()


## Progreso hacia un logro (0..1) para la pantalla de colección.
func progress_of(id: String) -> float:
	var u: Dictionary = Catalog.UNLOCKS[id]
	return clampf(float(stats.get(u["stat"], 0)) / u["goal"], 0.0, 1.0)


func _check() -> void:
	var changed := false
	for id in Catalog.UNLOCKS:
		if unlocked_ids.has(id):
			continue
		var u: Dictionary = Catalog.UNLOCKS[id]
		if stats.get(u["stat"], 0) >= u["goal"]:
			unlocked_ids.append(id)
			changed = true
			unlocked.emit(id, u["kind"])
	_save()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for k in stats:
		stats[k] = cfg.get_value("stats", k, stats[k])
	unlocked_ids = cfg.get_value("unlocks", "ids", [])


func _save() -> void:
	var cfg := ConfigFile.new()
	for k in stats:
		cfg.set_value("stats", k, stats[k])
	cfg.set_value("unlocks", "ids", unlocked_ids)
	cfg.save(PATH)


## Solo para pruebas y para el botón de la colección.
func reset() -> void:
	for k in stats:
		stats[k] = 0
	unlocked_ids.clear()
	_save()
