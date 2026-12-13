extends Node
## Capa de plataforma: Steam si GodotSteam está instalado y Steam arrancado; si
## no, todo funciona en local. El juego nunca llama a Steam directamente.
##
## Para activar Steam: instalar "GodotSteam GDExtension" desde la Asset Library
## (addons/godotsteam) y poner el app id en STEAM_APP_ID (o un steam_appid.txt
## junto al ejecutable mientras se desarrolla). Steam Cloud se configura como
## Auto-Cloud en Steamworks sobre la carpeta de usuario (ver docs/STEAM.md).

signal leaderboard_loaded(board: String, entries: Array)

## 480 = Spacewar, la app de pruebas de Valve. Cambiar por el app id real.
const STEAM_APP_ID := 480
const LOCAL_BOARD_SIZE := 10

var steam: Object = null
var steam_ok := false
var _boards := {}        # nombre -> handle de Steam
var _pending := {}       # nombre -> [score, details] esperando al handle
var _local := {}         # rankings locales: nombre -> [{score, name, date}]

const LOCAL_PATH := "user://leaderboards.cfg"


## Vibración corta del móvil (si el jugador no la ha quitado).
static func buzz(ms: int) -> void:
	if Session.mobile and Session.settings.get("vibration", true):
		Input.vibrate_handheld(ms)


## Botón "atrás" de Android: en el menú principal sale del juego; en el resto
## hace lo mismo que Esc o el clic derecho (pausa, volver, cancelar).
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	var scene := get_tree().current_scene
	if scene and scene.scene_file_path == "res://scenes/main_menu.tscn":
		get_tree().quit()
		return
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "ui_cancel"
		ev.pressed = pressed
		Input.parse_input_event(ev)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_local()
	if Engine.has_singleton("Steam"):
		steam = Engine.get_singleton("Steam")
		steam_ok = _init_steam()
	Progress.achieved.connect(_on_achieved)
	if steam_ok:
		# por si se consiguieron logros sin Steam abierto
		for id in Progress.achievements:
			_steam_achievement(id)


func _init_steam() -> bool:
	if steam.has_method("steamInitEx"):
		var r = steam.call("steamInitEx", STEAM_APP_ID, true)
		if r is Dictionary:
			return int(r.get("status", 1)) == 0
		return bool(r)
	if steam.has_method("steamInit"):
		return bool(steam.call("steamInit"))
	return false


func _process(_delta: float) -> void:
	if steam_ok:
		steam.call("run_callbacks")


func backend() -> String:
	return "steam" if steam_ok else "local"


func player_name() -> String:
	if steam_ok and steam.has_method("getPersonaName"):
		return str(steam.call("getPersonaName"))
	return "TU"


# --- Logros --------------------------------------------------------------------

func _on_achieved(id: String) -> void:
	if steam_ok:
		_steam_achievement(id)
	Toast.say(tr("LOGRO: ") + tr(Catalog.ACHIEVEMENTS[id]["name"]).to_upper())


func _steam_achievement(id: String) -> void:
	steam.call("setAchievement", id)
	steam.call("storeStats")


# --- Rankings ------------------------------------------------------------------

## Nombre del ranking de una run, o "" si no puntúa (p. ej. la demo).
static func board_for(r: RoguelikeRun) -> String:
	if r.max_antes < RoguelikeRun.ANTES:
		return ""
	if r.daily != "":
		return "daily_" + r.daily
	if r.endless:
		return "endless"
	return "ascension_%d" % r.ascension


## Sube la puntuación de una run terminada si la repetición la confirma.
func submit_run(r: RoguelikeRun, _won: bool) -> bool:
	var board := board_for(r)
	if board == "":
		return false
	if not Replay.verify(r.header(), r.actions, r.score):
		push_warning("Puntuación no verificada: no se sube a %s" % board)
		return false
	var deck_idx := Catalog.DECKS.keys().find(r.deck_id)
	submit(board, r.score, PackedInt32Array([r.seed_value & 0x7FFFFFFF, deck_idx, r.ascension, r.boards_won]))
	return true


func submit(board: String, score: int, details := PackedInt32Array()) -> void:
	_local_submit(board, score)
	if not steam_ok:
		return
	if _boards.has(board):
		steam.call("uploadLeaderboardScore", score, true, details, _boards[board])
		return
	_pending[board] = [score, details]
	_find(board)


## Pide las mejores puntuaciones; responde con leaderboard_loaded.
func load_board(board: String) -> void:
	if not steam_ok:
		leaderboard_loaded.emit(board, _local.get(board, []))
		return
	if _boards.has(board):
		steam.call("downloadLeaderboardEntries", 1, LOCAL_BOARD_SIZE, 0, _boards[board])
	else:
		_pending[board] = null
		_find(board)


func _find(board: String) -> void:
	if not steam.is_connected("leaderboard_find_result", _on_find):
		steam.connect("leaderboard_find_result", _on_find)
		steam.connect("leaderboard_scores_downloaded", _on_downloaded)
	# 2 = orden descendente, 1 = mostrar como número
	if steam.has_method("findOrCreateLeaderboard"):
		steam.call("findOrCreateLeaderboard", board, 2, 1)
	else:
		steam.call("findLeaderboard", board)
	set_meta("finding", board)


func _on_find(handle: int, found: int) -> void:
	var board: String = get_meta("finding", "")
	if found == 0 or board == "":
		return
	_boards[board] = handle
	if _pending.has(board):
		var p = _pending[board]
		_pending.erase(board)
		if p == null:
			steam.call("downloadLeaderboardEntries", 1, LOCAL_BOARD_SIZE, 0, handle)
		else:
			steam.call("uploadLeaderboardScore", p[0], true, p[1], handle)


func _on_downloaded(_message: String, handle: int, result: Array) -> void:
	var board := ""
	for b in _boards:
		if _boards[b] == handle:
			board = b
	var entries := []
	for e in result:
		var name := str(e.get("steam_id", "?"))
		if steam.has_method("getFriendPersonaName"):
			name = str(steam.call("getFriendPersonaName", e.get("steam_id", 0)))
		entries.append({"score": int(e.get("score", 0)), "name": name, "rank": int(e.get("global_rank", 0))})
	leaderboard_loaded.emit(board, entries)


func _local_submit(board: String, score: int) -> void:
	var list: Array = _local.get(board, [])
	list.append({"score": score, "name": player_name(), "date": Session.today()})
	list.sort_custom(func(a, b): return a["score"] > b["score"])
	_local[board] = list.slice(0, LOCAL_BOARD_SIZE)
	var cfg := ConfigFile.new()
	for k in _local:
		cfg.set_value("boards", k, _local[k])
	cfg.save(LOCAL_PATH)


func _load_local() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(LOCAL_PATH) != OK or not cfg.has_section("boards"):
		return
	for k in cfg.get_section_keys("boards"):
		_local[k] = cfg.get_value("boards", k, [])
