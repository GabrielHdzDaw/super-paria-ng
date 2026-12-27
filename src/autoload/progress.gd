extends Node
## Progreso entre partidas: estadísticas acumuladas y desbloqueos.
## Progreso por edición. Catalog.ACHIEVEMENTS define los logros y Catalog.UNLOCKS los desbloqueos.

signal unlocked(id: String, kind: String)
signal achieved(id: String)

const PATH := "user://progress.cfg"
## La demo guarda aparte para no mezclar desbloqueos con el juego completo.
const DEMO_PATH := "user://progress_demo.cfg"

var stats := {
	"max_combo": 0, "board_score": 0, "combos_closed": 0, "flawless_boards": 0, "runs_won": 0, "runs_lost": 0,
	"bosses_beaten": 0, "jokers_sold": 0, "specials_bought": 0, "gold_matched": 0, "chips_total": 0, "events_seen": 0,
	"ascension": 0, "endless_best_ante": 0, "tutorial_done": 0, "tutorial_asked": 0, "tutorial_pending": 0,
	"ascension_won": 0, "perfect_runs": 0, "dailies_played": 0,
	"souls": 0, "souls_total": 0, "max_tower": 0,
}
## Niveles de las mejoras permanentes (Catalog.META_UPGRADES).
var meta: Dictionary = {}
var unlocked_ids: Array = []
## Logros conseguidos (ids de Catalog.ACHIEVEMENTS).
var achievements: Array = []
## Últimas runs, la más reciente primero (ver record_run).
var history: Array = []
## Run diaria: fecha "AAAA-MM-DD" -> puntuación (-1 = empezada sin terminar).
var daily: Dictionary = {}

const HISTORY_MAX := 20


func _ready() -> void:
	for b in Catalog.BOSSES:
		stats["boss_" + b] = 0
	_load()


func meta_level(id: String) -> int:
	return int(meta.get(id, 0))


## Almas para el siguiente nivel; -1 si ya está al máximo.
func meta_cost(id: String) -> int:
	var costs: Array = Catalog.META_UPGRADES[id]["cost"]
	var l := meta_level(id)
	return -1 if l >= costs.size() else int(costs[l])


func buy_meta(id: String) -> bool:
	var c := meta_cost(id)
	if c < 0 or stats["souls"] < c:
		return false
	stats["souls"] -= c
	meta[id] = meta_level(id) + 1
	_save()
	return true


func give_souls(n: int) -> void:
	if Session.autoplay or Session.practice or n <= 0:
		return
	stats["souls"] += n
	stats["souls_total"] += n
	_check()
	_save()


func is_unlocked(id: String) -> bool:
	return not Catalog.is_locked_by_default(id) or unlocked_ids.has(id)


func add(stat: String, n := 1) -> void:
	# la partida automática y las peleas de la galería dev no cuentan para el progreso
	if Session.autoplay or Session.practice:
		return
	stats[stat] = stats.get(stat, 0) + n
	_check()


func record_max(stat: String, value: int) -> void:
	if Session.autoplay or Session.practice:
		return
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
	record_max("ascension_won", level)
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
	for id in Catalog.ACHIEVEMENTS:
		if achievements.has(id) or not _achievement_done(id):
			continue
		achievements.append(id)
		achieved.emit(id)
	_save()


func _achievement_done(id: String) -> bool:
	var a: Dictionary = Catalog.ACHIEVEMENTS[id]
	if a["stat"] != "special":
		return stats.get(a["stat"], 0) >= a["goal"]
	match id:
		"ALL_BOSSES":
			for b in Catalog.BOSSES:
				if stats.get("boss_" + b, 0) < 1:
					return false
			return true
		"COLLECTOR":
			return unlocked_ids.size() >= Catalog.UNLOCKS.size()
	return false


## Progreso hacia un logro (0..1).
func achievement_progress(id: String) -> float:
	if achievements.has(id):
		return 1.0
	var a: Dictionary = Catalog.ACHIEVEMENTS[id]
	match id:
		"ALL_BOSSES":
			var n := 0
			for b in Catalog.BOSSES:
				n += 1 if stats.get("boss_" + b, 0) > 0 else 0
			return float(n) / Catalog.BOSSES.size()
		"COLLECTOR":
			return float(unlocked_ids.size()) / Catalog.UNLOCKS.size()
	return clampf(float(stats.get(a["stat"], 0)) / a["goal"], 0.0, 1.0)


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
	achievements = cfg.get_value("unlocks", "achievements", [])
	daily = cfg.get_value("runs", "daily", {})
	meta = cfg.get_value("meta", "levels", {})


func _save() -> void:
	var cfg := ConfigFile.new()
	for k in stats:
		cfg.set_value("stats", k, stats[k])
	cfg.set_value("unlocks", "ids", unlocked_ids)
	cfg.set_value("runs", "history", history)
	cfg.set_value("unlocks", "achievements", achievements)
	cfg.set_value("runs", "daily", daily)
	cfg.set_value("meta", "levels", meta)
	if cfg.save(_path()) != OK:
		Session.save_error()


## Solo para pruebas y para el botón de la colección.
func reset() -> void:
	for k in stats:
		stats[k] = 0
	unlocked_ids.clear()
	achievements.clear()
	history.clear()
	daily.clear()
	meta.clear()
	_save()
