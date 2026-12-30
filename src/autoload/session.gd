extends Node
## Estado compartido entre escenas: modo actual, run en curso, resultados y ajustes.

enum Mode { ARCADE, RUN, ZEN, VERSUS }

const LANGUAGES := {"es": "ESPAÑOL", "en": "ENGLISH", "pt_BR": "PORTUGUÊS", "it": "ITALIANO"}


static func default_locale() -> String:
	var lang := OS.get_locale_language()
	if lang == "pt":
		return "pt_BR"
	return lang if LANGUAGES.has(lang) else "en"


const SETTINGS_PATH := "user://settings.cfg"
const ARCADE_TIME := 90.0
## Tamaños de mesa de Arcade (columnas x filas) y su tiempo inicial. Cada tamaño
## tiene su récord local; el ranking online es del 4x4.
const ARCADE_SIZES := {"4x4": 90.0, "5x4": 110.0, "6x4": 130.0, "6x5": 160.0}
## Página de la tienda (se cambia por la del juego cuando Steam asigne el app id).
const STEAM_URL := "https://store.steampowered.com/"
const DEMO_ANTES := 2

## Build de demo: exportada con la característica "demo" o con SUPERPARIA_DEMO=1.
var demo := OS.has_feature("demo") or OS.get_environment("SUPERPARIA_DEMO") == "1"

var mode := Mode.ARCADE
## Modalidad de cartas de lo que se está jugando o enseñando (ver CardStyle).
var active_style := "classic"
const RunSave := preload("res://src/engine/run_save.gd")
var save_path := "user://run_demo.bin" if demo else "user://run.bin"
var run: RoguelikeRun
## Resultado de la última partida para la pantalla de resumen.
var result := {}
## Recuento de la última mesa ganada en la run (lo lee board_clear).
var board_result := {}
## Estadísticas acumuladas del modo Zen.
var zen := {}

## Móvil o tablet (Android/iOS). SP_MOBILE=1 lo simula en PC para probar.
static var mobile := OS.has_feature("mobile") or OS.get_environment("SP_MOBILE") == "1"
## Consola portátil con Linux (muOS y PortMaster): pantalla 4:3, solo mando y
## poca GPU. SP_HANDHELD=1 lo simula en PC.
static var handheld := OS.has_feature("handheld") or OS.get_environment("SP_HANDHELD") == "1"

var settings := {"player_name": "", "last_ip": "", "music": 0.8, "sfx": 1.0, "voice": 1.0, "shake": 1.0, "crt": 0.0, "bloom": 0.4, "last_deck": "classic", "combat_deck": "blade", "arcade_size": "4x4", "card_style": "classic", "last_ascension": 0,
	"four_color": false, "parallax": 1.0, "flashes": 1.0,
	# pantalla: windowed / fullscreen / borderless, tamaño xN de 640x360, escalado entero
	"display": "windowed", "window_scale": 2, "scaling": "hd", "vsync": true, "max_fps": 0,
	"table_3d": true, "big_text": true, "vibration": true, "show_fps": false, "bg_motion": "full", "custom_cursor": true,
	"locale": default_locale(), "avatar": {}, "last_logo": ""}
## Escalado por defecto en móvil la primera vez ("hd" o "fill").
const MOBILE_SCALING := "fill"
## Ajustes de fábrica en consola portátil.
const HANDHELD := {"display": "borderless", "scaling": "fill", "bloom": 0.0, "max_fps": 60, "parallax": 0.4}
## Récords locales (el ranking online llegará después).
var records := {"arcade": 0, "run": 0, "run_boards": 0, "arcade_5x4": 0, "arcade_6x4": 0, "arcade_6x5": 0}


func _ready() -> void:
	_migrate_user_dir()
	load_settings()
	run = RunSave.restore(save_path)
	combat = CombatRun.restore(COMBAT_PATH)


# --- Modo Combate: parejas contra enemigos --------------------------------------

const COMBAT_PATH := "user://combate.bin"
var combat: CombatRun


func setup_combat() -> void:
	Scenes.go("res://scenes/combat/deck_select.tscn")


func start_combat(deck: String, seed_value := -1) -> void:
	combat = CombatRun.new(seed_value, deck)
	settings["combat_deck"] = deck
	save_settings()
	save_combat()
	play_combat()


func has_combat() -> bool:
	return combat != null and combat.alive()


func save_combat() -> void:
	if combat.alive():
		if not combat.save(COMBAT_PATH):
			save_error()
	elif FileAccess.file_exists(COMBAT_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(COMBAT_PATH))


## Sigue el combate donde estaba: una pelea a medias vuelve a empezar.
func play_combat() -> void:
	mode = Mode.ARCADE
	autoplay = false
	active_style = CardStyle.CLASSIC  # los palos dicen qué hace cada carta
	Scenes.go("res://scenes/combat/%s.tscn" % ("fight" if combat.phase == CombatRun.Phase.FIGHT else "camp"))


var _last_save_error := -5000


func save_error() -> void:
	if Time.get_ticks_msec() - _last_save_error >= 5000:
		_last_save_error = Time.get_ticks_msec()
		Toast.say.call_deferred(tr("NO SE PUDO GUARDAR"))


func checkpoint() -> void:
	if not run or practice:
		return
	if run.phase in [RoguelikeRun.Phase.WON, RoguelikeRun.Phase.LOST] or (run.daily != "" and run.phase == RoguelikeRun.Phase.HALL):
		clear_checkpoint()
	elif has_run() and not RunSave.save(save_path, run):
		save_error()


func clear_checkpoint() -> void:
	if not RunSave.clear(save_path):
		save_error()


## v0.6 guarda en una carpeta propia (%APPDATA%/SuperParia) para Steam Cloud.
## Si es la primera vez, trae los guardados de la carpeta antigua de Godot.
func _migrate_user_dir() -> void:
	var old := OS.get_data_dir().path_join("Godot/app_userdata/SuperParia")
	var now := ProjectSettings.globalize_path("user://")
	if old.simplify_path() == now.simplify_path().trim_suffix("/") or not DirAccess.dir_exists_absolute(old):
		return
	for f in ["settings.cfg", "progress.cfg", "progress_demo.cfg", "leaderboards.cfg"]:
		var src := old.path_join(f)
		if FileAccess.file_exists(src) and not FileAccess.file_exists("user://" + f):
			DirAccess.copy_absolute(src, ProjectSettings.globalize_path("user://" + f))


## Versus online: misma semilla para los dos (la elige quien crea la partida).
## me / rival: {"pairs", "score", "combo", "time", "done", "won"}.
var versus := {}


func start_versus(seed_value: int) -> void:
	mode = Mode.VERSUS
	use_chosen_style()
	versus = {"seed": seed_value, "me": {"pairs": 0, "score": 0, "combo": 0, "done": false},
		"rival": {"pairs": 0, "score": 0, "combo": 0, "done": false}}
	result = {}
	Scenes.go("res://scenes/game/game_screen.tscn")


func arcade_size() -> String:
	var s: String = settings.get("arcade_size", "4x4")
	return s if ARCADE_SIZES.has(s) else "4x4"


func arcade_dims() -> Vector2i:
	var p := arcade_size().split("x")
	return Vector2i(int(p[0]), int(p[1]))


func arcade_time() -> float:
	return ARCADE_SIZES[arcade_size()]


## Clave del récord local de un tamaño de Arcade ("arcade" es el 4x4).
static func arcade_key(size: String) -> String:
	return "arcade" if size == "4x4" else "arcade_" + size


func start_arcade() -> void:
	mode = Mode.ARCADE
	use_chosen_style()
	result = {}
	Scenes.go("res://scenes/game/game_screen.tscn")


## Galería dev: partida Zen que se juega sola (todas las parejas seguidas,
## combo máximo) y vuelve a empezar. Clic derecho vuelve a la galería.
var autoplay := false


func start_autoplay() -> void:
	autoplay = true
	mode = Mode.ZEN
	zen = {"boards": 0, "pairs": 0, "attempts": 0, "best_combo": 0, "seed": randi()}
	Scenes.go("res://scenes/game/game_screen.tscn")


## Pelea de prueba de la galería dev: una mesa suelta contra un rival o un jefe.
## Arranca como cualquier mesa de la run, pero no guarda ni cuenta para nada, y
## al acabar vuelve a la galería con la run que hubiera intacta.
const GALLERY := "res://scenes/dev/art_gallery.tscn"
var practice := false
var _held_run: RoguelikeRun


## kind: "rival" o "boss". stage: mesa del jefe final por la que se empieza.
## style: modalidad de las cartas; vacía, la elegida en el menú.
func start_fight(kind: String, id: String, ante: int, stage := 0, style := "") -> void:
	if not practice:
		_held_run = run
	practice = true
	autoplay = false
	Tutorial.stop()
	active_style = style if style in CardStyle.ALL else chosen_style()
	open_table(RoguelikeRun.for_fight(kind, id, ante, stage, active_style), GALLERY)


func end_fight() -> void:
	leave_practice()
	Scenes.go(GALLERY)


func leave_practice() -> void:
	if practice:
		practice = false
		use_chosen_style()
		table_back = ""
		run = _held_run
		_held_run = null


func start_zen() -> void:
	autoplay = false
	mode = Mode.ZEN
	use_chosen_style()
	zen = {"boards": 0, "pairs": 0, "attempts": 0, "best_combo": 0, "seed": randi()}
	Scenes.go("res://scenes/game/game_screen.tscn")


## Pantalla de preparación: mazo (y, más adelante, dificultad).
## Modalidad elegida en el menú (CLASICA o ILUSTRADA).
func chosen_style() -> String:
	var s: String = settings.get("card_style", CardStyle.CLASSIC)
	return s if s in CardStyle.ALL else CardStyle.CLASSIC


func use_chosen_style() -> void:
	active_style = chosen_style()


func set_chosen_style(s: String) -> void:
	settings["card_style"] = s
	active_style = s
	save_settings()


func setup_run() -> void:
	Scenes.go("res://scenes/run/run_setup.tscn")


func start_run(seed_value := -1, deck := "classic", ascension := 0, tutorial := false) -> void:
	mode = Mode.RUN
	table_back = ""
	if tutorial:
		Tutorial.begin()
	else:
		Tutorial.stop()
	use_chosen_style()
	clear_checkpoint()
	run = RoguelikeRun.new(seed_value, Progress.unlocked_ids.duplicate(), deck, mini(ascension, 1) if demo else ascension, Progress.meta, active_style)
	if demo:
		run.max_antes = DEMO_ANTES
	settings["last_deck"] = deck
	settings["last_ascension"] = ascension
	save_settings()
	checkpoint()
	# la run empieza jugando la primera mesa; después sale el mapa
	Scenes.go("res://scenes/game/game_screen.tscn")


## Run diaria: misma semilla, mazo y Ascensión para todo el mundo; un intento al día.
func start_daily() -> void:
	if demo:
		return
	var d := daily_setup(today())
	if Progress.daily_played(d["date"]):
		return
	mode = Mode.RUN
	table_back = ""
	Tutorial.stop()
	# todo desbloqueado: la diaria tiene que ser igual para todos
	use_chosen_style()
	run = RoguelikeRun.new(d["seed"], null, d["deck"], d["ascension"], {}, active_style)
	run.daily = d["date"]
	clear_checkpoint()
	Progress.set_daily(d["date"], -1)
	Scenes.go("res://scenes/game/game_screen.tscn")


static func today() -> String:
	return Time.get_date_string_from_system()


## Semilla, mazo y Ascensión de la diaria de una fecha.
static func daily_setup(date: String) -> Dictionary:
	var h := 2166136261
	for c in date.to_utf8_buffer():
		h = ((h ^ c) * 16777619) & 0xFFFFFFFF
	var rng := SeededRng.new(h)
	var decks: Array = Catalog.DECKS.keys()
	decks.sort()
	return {"date": date, "seed": h, "deck": rng.pick(decks), "ascension": 2 + rng.next_int(3)}


## Cierra una run (ganada, perdida o fin del infinito): progreso, historial,
## diaria y resumen.
func finish_run(won: bool) -> void:
	var r := run
	if Tutorial.active:
		Tutorial.finish()
	if won:
		Progress.add("runs_won")
		if r.daily == "":
			Progress.won_ascension(r.ascension)
	elif not r.endless:
		Progress.add("runs_lost")
	if r.endless:
		Progress.record_max("endless_best_ante", r.ante)
	if won and r.stats["misses"] == 0:
		Progress.add("perfect_runs")
	if r.daily != "":
		Progress.set_daily(r.daily, r.score)
		Progress.add("dailies_played")
	Platform.submit_run(r, won)
	var bosses := (r.ante - 1) + (1 if won else 0)
	Progress.record_max("max_tower", r.ante)
	var souls := 0
	if r.daily == "":
		souls = RoguelikeRun.souls_for(r.boards_won, bosses, won, r.ascension)
		Progress.give_souls(souls)
	var jk: Array = []
	jk.assign(r.jokers)
	Progress.record_run({
		"date": today(), "seed": r.seed_value, "deck": r.deck_id, "ascension": r.ascension,
		"daily": r.daily != "", "won": won, "endless": r.endless, "ante": r.ante,
		"boards": r.boards_won, "score": r.score, "jokers": jk, "best_combo": r.stats["best_combo"],
		"replay": Replay.pack(r.header(), r.actions),
	})
	show_summary({
		"kind": "run", "won": won,
		"score": r.score, "boards": r.boards_won,
		"pairs": r.stats["pairs"], "accuracy": r.accuracy(),
		"best_combo": r.stats["best_combo"], "seed": r.seed_value,
		"ascension": r.ascension, "daily": r.daily, "endless": r.endless, "ante": r.ante,
		"can_endless": won and not r.endless and not demo,
		"demo_end": won and demo,
		"souls": souls,
	})


## Vuelve a la run guardada (hall o elección pendiente).
func continue_run() -> void:
	mode = Mode.RUN
	table_back = ""
	active_style = run.style
	match run.phase:
		RoguelikeRun.Phase.PICK_JOKER, RoguelikeRun.Phase.PICK_BUFF:
			Scenes.go("res://scenes/run/picker.tscn")
		RoguelikeRun.Phase.EVENT:
			Scenes.go("res://scenes/run/event.tscn")
		RoguelikeRun.Phase.SHOP:
			Scenes.go("res://scenes/run/hall.tscn")
		RoguelikeRun.Phase.HALL:
			play_run_board()
		_:
			Scenes.go("res://scenes/run/map.tscn")


func has_run() -> bool:
	return run != null and run.phase in [RoguelikeRun.Phase.HALL, RoguelikeRun.Phase.PICK_JOKER, RoguelikeRun.Phase.PICK_BUFF, RoguelikeRun.Phase.EVENT, RoguelikeRun.Phase.MAP, RoguelikeRun.Phase.SHOP]


## Pantalla a la que vuelve la de VS cuando la mesa se abre fuera de una run
## (peleas de prueba). Con ella, la pantalla de VS no guarda la partida.
var table_back := ""


## Va a la mesa que toca. Antes de las que se eligen en el mapa sale la
## pantalla de VS; la primera de la run empieza directamente.
func play_run_board() -> void:
	if run.table_enemy()["kind"] == "dealer":
		Scenes.go("res://scenes/game/game_screen.tscn")
	else:
		Scenes.go("res://scenes/run/versus_table.tscn")


## Abre la pantalla de VS con cualquier run en fase HALL. `back` es la
## pantalla a la que se vuelve sin jugar ("" = el menú, con la run guardada).
func open_table(p_run: RoguelikeRun, back := "") -> void:
	mode = Mode.RUN
	run = p_run
	active_style = p_run.style
	table_back = back
	Scenes.go("res://scenes/run/versus_table.tscn")


func show_summary(data: Dictionary) -> void:
	if autoplay:
		# terminar la partida automática vuelve a la galería sin resumen
		autoplay = false
		Scenes.go("res://scenes/dev/art_gallery.tscn")
		return
	result = data
	var kind: String = data.get("kind", "")
	var size: String = data.get("size", "4x4")
	# sin multiplicador, las mesas grandes dan más puntos: el ranking online es
	# solo del 4x4 y cada tamaño guarda su récord local
	if kind == "run" or (kind == "arcade" and size == "4x4"):
		Leaderboard.submit(kind, int(data.get("score", 0)))
	var key := arcade_key(size) if kind == "arcade" else kind
	if kind in ["arcade", "run"] and data.get("score", 0) > records.get(key, 0):
		data["record"] = true
		records[key] = data["score"]
		if kind == "run":
			records["run_boards"] = maxi(records["run_boards"], data.get("boards", 0))
		save_settings()
	Scenes.go("res://scenes/summary/summary.tscn")


func restore_interrupted_board() -> void:
	leave_practice()
	if mode == Mode.RUN and run and run.phase == RoguelikeRun.Phase.BOARD:
		run = RunSave.restore(save_path)


func to_menu() -> void:
	autoplay = false
	if practice:
		end_fight()
		return
	if mode == Mode.VERSUS:
		Net.close()
	Scenes.go("res://scenes/main_menu.tscn")


# --- Ajustes -------------------------------------------------------------------

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in settings:
			settings[k] = cfg.get_value("settings", k, settings[k])
		# guardados de antes de v0.7: solo había pantalla completa sí/no
		if cfg.get_value("settings", "fullscreen", false) and not cfg.has_section_key("settings", "display"):
			settings["display"] = "borderless"
		for k in records:
			records[k] = cfg.get_value("records", k, records[k])
	if mobile and not cfg.has_section_key("settings", "max_fps"):
		settings["max_fps"] = 60  # ahorra batería
	if mobile and not cfg.has_section_key("settings", "scaling"):
		# en móvil el escalado HD dibuja todo a la resolución nativa (2400x1080
		# o más): unas 9 veces más píxeles que 800x360. El juego es pixel art,
		# así que por defecto se dibuja a la resolución del juego y se estira.
		settings["scaling"] = MOBILE_SCALING
	if handheld:
		for k in HANDHELD:
			if not cfg.has_section_key("settings", k):
				settings[k] = HANDHELD[k]
	if mobile and not cfg.has_section_key("settings", "parallax"):
		settings["parallax"] = 0.0  # el dedo salta de un sitio a otro
	active_style = chosen_style()
	apply_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings:
		cfg.set_value("settings", k, settings[k])
	for k in records:
		cfg.set_value("records", k, records[k])
	if cfg.save(SETTINGS_PATH) != OK:
		save_error()
	apply_settings()


## Intensidad de un efecto visual de 0 a 1 (los guardados antiguos eran sí/no).
func fx(key: String) -> float:
	var v: Variant = settings.get(key, 0.0)
	if v is bool:
		return 1.0 if v else 0.0
	return clampf(float(v), 0.0, 1.0)


func apply_settings() -> void:
	if not LANGUAGES.has(settings["locale"]):
		settings["locale"] = default_locale()
	TranslationServer.set_locale(settings["locale"])
	_bus("Music", settings["music"])
	_bus("SFX", settings["sfx"])
	_bus("Voice", settings["voice"])
	var cur := get_node_or_null("/root/Cursor")
	if cur:
		cur.refresh()
	var fx := get_node_or_null("/root/PostFx")
	if fx:
		fx.refresh()
	UI.apply_text_size(settings["big_text"])
	Engine.max_fps = int(settings["max_fps"])
	var root := get_tree().root if is_inside_tree() else null
	if root:
		# hd: se dibuja a la resolución de la ventana (texto y movimiento más
		# finos); fill: imagen de 640x360 estirada hasta llenar; pixel: solo
		# múltiplos enteros (píxeles perfectos, con bordes)
		var sc: String = settings["scaling"]
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if sc == "hd" else Window.CONTENT_SCALE_MODE_VIEWPORT
		root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if sc == "pixel" else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		# móvil y tablet: se aprovecha toda la pantalla (ver Scenes.fit_scene)
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if mobile or handheld else Window.CONTENT_SCALE_ASPECT_KEEP
	if not Engine.is_editor_hint() and DisplayServer.get_name() != "headless" and not mobile:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings["vsync"] else DisplayServer.VSYNC_DISABLED)
		var want: int = {
			"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
			"borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,
		}.get(settings["display"], DisplayServer.WINDOW_MODE_WINDOWED)
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
		if want == DisplayServer.WINDOW_MODE_WINDOWED:
			_size_window(int(settings["window_scale"]))


## Mayor múltiplo de 640x360 que cabe en la pantalla actual.
static func max_window_scale() -> int:
	if DisplayServer.get_name() == "headless":
		return 4
	var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
	return maxi(1, mini(screen.x / 640, (screen.y - 40) / 360))


func _size_window(scale: int) -> void:
	scale = clampi(scale, 1, max_window_scale())
	var want := Vector2i(640, 360) * scale
	if DisplayServer.window_get_size() == want:
		return
	DisplayServer.window_set_size(want)
	var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	DisplayServer.window_set_position(screen.position + (screen.size - want) / 2)


func _bus(name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(idx, linear <= 0.001)
