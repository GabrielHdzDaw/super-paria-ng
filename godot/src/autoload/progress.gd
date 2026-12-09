extends Node
## Progreso entre partidas: estadísticas acumuladas y desbloqueos.
## Se guarda en user://progress.cfg. Los logros están en Catalog.UNLOCKS.

signal unlocked(id: String, kind: String)

const PATH := "user://progress.cfg"
## La demo guarda aparte para no mezclar desbloqueos con el juego completo.
const DEMO_PATH := "user://progress_demo.cfg"

var stats := {
	"max_combo": 0, "combos_closed": 0, "flawless_boards": 0, "runs_won": 0, "runs_lost": 0,
	"bosses_beaten": 0, "jokers_sold": 0, "specials_bought": 0, "gold_matched": 0, "chips_total": 0, "events_seen": 0,
	"ascension": 0, "endless_best_ante": 0, "tutorial_done": 0,
}
var unlocked_ids: Array = []
## Últimas runs, la más reciente primero (ver record_run).
var history: Array = []
## Run diaria: fecha "AAAA-MM-DD" -> puntuación (-1 = empezada sin terminar).
var daily: Dictionary = {}

const HISTORY_MAX := 20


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


## Guarda una run terminada en el historial.
func record_run(entry: Dictionary) -> void:
	history.push_front(entry)
	while history.size() > HISTORY_MAX:
		history.pop_back()
	_save()


## Ganar en el nivel `level` desbloquea el siguiente.
func won_ascension(level: int) -> void:
	record_max("ascension", mini(level + 1, RoguelikeRun.MAX_ASCENSION))


func daily_played(date: String) -> bool:
	return daily.has(date)


func set_daily(date: String, score: int) -> void:
	daily[date] = maxi(score, daily.get(date, -1))
	_save()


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


func _path() -> String:
	return DEMO_PATH if Session.demo else PATH


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_path()) != OK:
		return
	for k in stats:
		stats[k] = cfg.get_value("stats", k, stats[k])
	unlocked_ids = cfg.get_value("unlocks", "ids", [])
	history = cfg.get_value("runs", "history", [])
	daily = cfg.get_value("runs", "daily", {})


func _save() -> void:
	var cfg := ConfigFile.new()
	for k in stats:
		cfg.set_value("stats", k, stats[k])
	cfg.set_value("unlocks", "ids", unlocked_ids)
	cfg.set_value("runs", "history", history)
	cfg.set_value("runs", "daily", daily)
	cfg.save(_path())


## Solo para pruebas y para el botón de la colección.
func reset() -> void:
	for k in stats:
		stats[k] = 0
	unlocked_ids.clear()
	history.clear()
	daily.clear()
	_save()
