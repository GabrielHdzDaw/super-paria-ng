extends Node
## Estado compartido entre escenas: modo actual, run en curso, resultados y ajustes.

enum Mode { ARCADE, RUN, ZEN }

const SETTINGS_PATH := "user://settings.cfg"
const ARCADE_TIME := 90.0

var mode := Mode.ARCADE
var run: RoguelikeRun
## Resultado de la última partida para la pantalla de resumen.
var result := {}
## Estadísticas acumuladas del modo Zen.
var zen := {}

var settings := {"music": 0.8, "sfx": 1.0, "voice": 1.0, "fullscreen": false, "shake": true, "crt": false, "last_deck": "classic"}
## Récords locales (el ranking online llegará después).
var records := {"arcade": 0, "run": 0, "run_boards": 0}


func _ready() -> void:
	load_settings()


func start_arcade() -> void:
	mode = Mode.ARCADE
	result = {}
	Scenes.go("res://scenes/game/game_screen.tscn")


func start_zen() -> void:
	mode = Mode.ZEN
	zen = {"boards": 0, "pairs": 0, "attempts": 0, "best_combo": 0, "seed": randi()}
	Scenes.go("res://scenes/game/game_screen.tscn")


## Pantalla de preparación: mazo (y, más adelante, dificultad).
func setup_run() -> void:
	Scenes.go("res://scenes/run/run_setup.tscn")


func start_run(seed_value := -1, deck := "classic") -> void:
	mode = Mode.RUN
	run = RoguelikeRun.new(seed_value, Progress.unlocked_ids.duplicate(), deck)
	settings["last_deck"] = deck
	save_settings()
	Scenes.go("res://scenes/run/hall.tscn")


## Vuelve a la run guardada (hall o elección pendiente).
func continue_run() -> void:
	mode = Mode.RUN
	if run.phase == RoguelikeRun.Phase.PICK_JOKER or run.phase == RoguelikeRun.Phase.PICK_BUFF:
		Scenes.go("res://scenes/run/picker.tscn")
	elif run.phase == RoguelikeRun.Phase.EVENT:
		Scenes.go("res://scenes/run/event.tscn")
	else:
		Scenes.go("res://scenes/run/hall.tscn")


func has_run() -> bool:
	return run != null and run.phase in [RoguelikeRun.Phase.HALL, RoguelikeRun.Phase.PICK_JOKER, RoguelikeRun.Phase.PICK_BUFF, RoguelikeRun.Phase.EVENT]


func play_run_board() -> void:
	Scenes.go("res://scenes/game/game_screen.tscn")


func show_summary(data: Dictionary) -> void:
	result = data
	var kind: String = data.get("kind", "")
	if kind in ["arcade", "run"] and data.get("score", 0) > records[kind]:
		data["record"] = true
		records[kind] = data["score"]
		if kind == "run":
			records["run_boards"] = maxi(records["run_boards"], data.get("boards", 0))
		save_settings()
	Scenes.go("res://scenes/summary/summary.tscn")


func to_menu() -> void:
	Scenes.go("res://scenes/main_menu.tscn")


# --- Ajustes -------------------------------------------------------------------

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in settings:
			settings[k] = cfg.get_value("settings", k, settings[k])
		for k in records:
			records[k] = cfg.get_value("records", k, records[k])
	apply_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings:
		cfg.set_value("settings", k, settings[k])
	for k in records:
		cfg.set_value("records", k, records[k])
	cfg.save(SETTINGS_PATH)
	apply_settings()


func apply_settings() -> void:
	_bus("Music", settings["music"])
	_bus("SFX", settings["sfx"])
	_bus("Voice", settings["voice"])
	var fx := get_node_or_null("/root/PostFx")
	if fx:
		fx.refresh()
	if not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if settings["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)


func _bus(name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(idx, linear <= 0.001)
