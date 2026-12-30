extends Node
## Récords: los tuyos en este dispositivo (top 10 por modo) y el ranking
## online (mundial y de tu país) en el servidor de Cloudflare
## (server/leaderboard). Si no hay servidor configurado o no hay conexión,
## lo local sigue funcionando y lo pendiente se envía más tarde.

signal fetched(scope: String, mode: String, data: Dictionary)

## Dirección del Worker publicado, p. ej. "https://super-paria-ranking.TU-USUARIO.workers.dev".
## Vacía = ranking online apagado.
const API_URL := ""
## Clave compartida con el Worker (wrangler secret put SECRET).
const SECRET := "394d79d8e1288dbeb0bde89b53fb90fa"
const PATH := "user://scores.cfg"
const MODES := ["arcade", "run"]
const KEEP := 10

var local := {"arcade": [], "run": []}
var pending: Array = []
var player_id := ""
## API_URL, o la variable de entorno SUPERPARIA_API (para probar en local).
var api := ""
## País que ve el servidor (lo dice al responder), "" si aún no se sabe.
var country := ""


func _ready() -> void:
	api = OS.get_environment("SUPERPARIA_API") if OS.get_environment("SUPERPARIA_API") != "" else API_URL
	_load()
	# récords de antes de la v0.8: el mejor de cada modo entra en la lista
	for m in MODES:
		if local[m].is_empty() and Session.records.get(m, 0) > 0:
			local[m].append({"score": Session.records[m], "date": ""})
	if player_id == "":
		player_id = "%08x%08x%08x" % [randi(), randi(), Time.get_ticks_usec() & 0x7fffffff]
		_save()
	_flush.call_deferred()


func online() -> bool:
	return api != ""


func player_name() -> String:
	var n: String = Session.settings.get("player_name", "")
	return n if n.strip_edges() != "" else tr("JUGADOR")


## Al acabar una partida con puntuación.
func submit(mode: String, score: int) -> void:
	if not MODES.has(mode) or score <= 0:
		return
	var list: Array = local[mode]
	list.append({"score": score, "date": Time.get_date_string_from_system()})
	list.sort_custom(func(a, b): return a["score"] > b["score"])
	local[mode] = list.slice(0, KEEP)
	pending.append({"mode": mode, "score": score})
	_save()
	_flush()


func _sig(mode: String, score: int) -> String:
	var h := HMACContext.new()
	h.start(HashingContext.HASH_SHA256, SECRET.to_utf8_buffer())
	h.update(("%s|%d|%s" % [mode, score, player_id]).to_utf8_buffer())
	return h.finish().hex_encode()


## Envía lo pendiente, de uno en uno.
func _flush() -> void:
	if not online() or pending.is_empty() or has_node("send"):
		return
	var item: Dictionary = pending[0]
	var body := {"mode": item["mode"], "score": item["score"], "name": player_name(),
		"player_id": player_id, "version": ProjectSettings.get_setting("application/config/version", ""),
		"sig": _sig(item["mode"], item["score"])}
	var req := HTTPRequest.new()
	req.name = "send"
	req.timeout = 8.0
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, data: PackedByteArray):
		req.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and code < 500:
			# aceptado o rechazado por datos: en ambos casos no se reintenta
			pending.pop_front()
			var r = JSON.parse_string(data.get_string_from_utf8())
			if r is Dictionary and r.has("country"):
				country = r["country"]
			_save()
			_flush.call_deferred())
	req.request(api + "/scores", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))


## Pide un ranking: scope "world" o "country". Responde con la señal fetched
## (data vacío si falla).
func fetch(scope: String, mode: String) -> void:
	if not online():
		fetched.emit(scope, mode, {})
		return
	var req := HTTPRequest.new()
	req.timeout = 8.0
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, data: PackedByteArray):
		req.queue_free()
		var r = JSON.parse_string(data.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
		if r is Dictionary:
			country = r.get("country", country)
			_fetch_me(scope, mode, r)
		else:
			fetched.emit(scope, mode, {}))
	req.request("%s/scores?mode=%s&scope=%s&limit=50" % [api, mode, scope])


## Añade tu puesto al ranking pedido.
func _fetch_me(scope: String, mode: String, board: Dictionary) -> void:
	var req := HTTPRequest.new()
	req.timeout = 8.0
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, data: PackedByteArray):
		req.queue_free()
		var r = JSON.parse_string(data.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
		if r is Dictionary:
			board["me"] = r
		fetched.emit(scope, mode, board))
	req.request("%s/me?mode=%s&player_id=%s" % [api, mode, player_id])


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	player_id = cfg.get_value("player", "id", "")
	country = cfg.get_value("player", "country", "")
	for m in MODES:
		local[m] = cfg.get_value("local", m, [])
	pending = cfg.get_value("pending", "list", [])


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "id", player_id)
	cfg.set_value("player", "country", country)
	for m in MODES:
		cfg.set_value("local", m, local[m])
	cfg.set_value("pending", "list", pending)
	cfg.save(PATH)
