extends Node
## Gestor de audio: música con fundido y efectos con un pool de reproductores.
## Buses: Music, SFX y Voice (ver default_bus_layout.tres).

## Qué música suena en cada pantalla (una sola a la vez):
##   menu   -> menú principal, opciones, colección y preparación de la run
##   hall   -> tienda de la run, elección de comodín, eventos y mesa superada
##   game   -> partida de Arcade
##   run    -> mesas normales del modo Run
##   boss   -> mesas de jefe
##   zen    -> partida de Zen
##   record -> pantalla de resumen con nuevo récord
##   (silencio) -> TIME UP! y resumen sin récord
## Para cambiar qué pista suena dónde, basta con tocar esta tabla.
const MUSIC := {
	"menu": "res://assets/audio/music/pixel_dreams.mp3",
	"hall": "res://assets/audio/music/dusty_breaks_bloom.mp3",
	"game": "res://assets/audio/music/pixelated_dreams.mp3",
	"run": "res://assets/audio/music/pixelated_dreams_2.mp3",
	"boss": "res://assets/audio/music/smooth_jungle_flow.mp3",
	"zen": "res://assets/audio/music/8bit_liquid_dreams.mp3",
	"record": "res://assets/audio/music/smooth_jungle_flow.mp3",
}

const SFX := {
	"flip": "res://assets/audio/sfx/flip.ogg",
	"match": "res://assets/audio/sfx/clink.wav",
	"scratch": "res://assets/audio/sfx/scratch.mp3",
	"applause": "res://assets/audio/sfx/applause.mp3",
	"gameover": "res://assets/audio/sfx/gameover.mp3",
	"click": "res://assets/audio/sfx/click.mp3",
	"deal": "res://assets/audio/sfx/deal.mp3",
	"woosh": "res://assets/audio/sfx/woosh.mp3",
	"score": "res://assets/audio/sfx/score.mp3",
	"woah": "res://assets/audio/sfx/woah.mp3",
	"wow": "res://assets/audio/sfx/wow.mp3",
	"blip": "res://assets/audio/sfx/menu_blip.ogg",
	# interfaz (sintetizados con tools/gen_ui_sfx.py)
	"ui_hover": "res://assets/audio/sfx/ui_hover.wav",
	"clock_tick": "res://assets/audio/sfx/clock_tick.wav",
	"clock_tock": "res://assets/audio/sfx/clock_tock.wav",
	"ui_select": "res://assets/audio/sfx/ui_select.wav",
	"ui_back": "res://assets/audio/sfx/ui_back.wav",
	"ui_toggle_on": "res://assets/audio/sfx/ui_toggle_on.wav",
	"ui_toggle_off": "res://assets/audio/sfx/ui_toggle_off.wav",
	"ui_tab": "res://assets/audio/sfx/ui_tab.wav",
	"ui_deny": "res://assets/audio/sfx/ui_deny.wav",
	"boom": "res://assets/audio/sfx/boom.wav",
}

## Volumen de cada sonido de interfaz (el hover, muy bajito).
const UI_DB := {"hover": -12.0, "select": -4.0, "back": -4.0, "toggle_on": -5.0,
	"toggle_off": -5.0, "tab": -5.0, "deny": -6.0}
## Botones que suenan a "volver".
const BACK_TEXTS := ["VOLVER", "MENU", "MENU PRINCIPAL", "ATRAS", "CANCELAR", "SALIR"]

## Voces de combo por nivel de racha (2..8).
const COMBO_VOICE := {
	2: "res://assets/audio/voice/great.wav",
	3: "res://assets/audio/voice/cool.wav",
	4: "res://assets/audio/voice/crazy.wav",
	5: "res://assets/audio/voice/maniac.wav",
	6: "res://assets/audio/voice/insane.wav",
	7: "res://assets/audio/voice/seer.wav",
	8: "res://assets/audio/voice/godlike.wav",
}

const POOL_SIZE := 12
const FADE_TIME := 0.6

var _pool: Array[AudioStreamPlayer] = []
var _music_a := AudioStreamPlayer.new()
var _music_b := AudioStreamPlayer.new()
var _current_music := ""
var _active: AudioStreamPlayer
var _fade: Tween

const SILENT_DB := -40.0


func _ready() -> void:
	get_tree().node_added.connect(_hook_ui)
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	for m in [_music_a, _music_b]:
		m.bus = &"Music"
		add_child(m)


## Corta todos los efectos y voces (al cambiar de pantalla).
func stop_sfx() -> void:
	for p in _pool:
		p.stop()


## Sonido de interfaz con una pizca de variación de tono para que no canse.
func ui(kind: String) -> void:
	play_sfx("ui_" + kind, UI_DB.get(kind, -5.0), randf_range(0.96, 1.04))


## Todos los botones del juego suenan solos: hover, pulsar, interruptores y
## botón desactivado. Un botón puede pedir otro sonido con set_meta("sfx", "tab").
func _hook_ui(n: Node) -> void:
	if not n is BaseButton or n.has_meta("_ui_sfx"):
		return
	var b := n as BaseButton
	b.set_meta("_ui_sfx", true)
	b.mouse_entered.connect(func():
		if not b.disabled and not Session.mobile:
			ui("hover"))
	if b.toggle_mode:
		b.toggled.connect(func(on: bool): ui("toggle_on" if on else "toggle_off"))
	else:
		b.pressed.connect(func(): ui(_kind(b)))
	b.gui_input.connect(func(e: InputEvent):
		if b.disabled and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			ui("deny"))


func _kind(b: BaseButton) -> String:
	if b.has_meta("sfx"):
		return b.get_meta("sfx")
	if b is Button and (b as Button).text.strip_edges() in BACK_TEXTS:
		return "back"
	return "select"


func play_sfx(key: String, volume_db := 0.0, pitch := 1.0) -> void:
	_play_one(SFX.get(key, ""), &"SFX", volume_db, pitch)


func play_combo_voice(level: int) -> void:
	_play_one(COMBO_VOICE.get(clampi(level, 2, 8), ""), &"Voice", 0.0, 1.0)


## Cambia a la música `key` con un fundido cruzado. Si ya suena, no hace nada.
## Nunca hay más de una pista activa: cualquier otra se corta con fundido.
func set_fever(active: bool) -> void:
	for player in [_music_a, _music_b]:
		player.pitch_scale = 1.18 if active else 1.0


func play_music(key: String) -> void:
	if key == _current_music:
		return
	_current_music = key
	_kill_fade()
	var outgoing := _active
	var incoming := _music_b if _active == _music_a else _music_a
	incoming.stop()
	var stream: AudioStream = load(MUSIC[key])
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	incoming.stream = stream
	incoming.volume_db = SILENT_DB
	incoming.play()
	_active = incoming
	_fade = create_tween().set_parallel()
	_fade.tween_property(incoming, "volume_db", 0.0, FADE_TIME)
	if outgoing and outgoing.playing:
		_fade.tween_property(outgoing, "volume_db", SILENT_DB, FADE_TIME)
		_fade.chain().tween_callback(outgoing.stop)


## Corta la música con un fundido corto.
func stop_music(fade := 0.3) -> void:
	_current_music = ""
	_kill_fade()
	var m := _active
	_active = null
	if m and m.playing:
		_fade = create_tween()
		_fade.tween_property(m, "volume_db", SILENT_DB, fade)
		_fade.tween_callback(m.stop)


## Un fundido a medias deja dos pistas sonando: se completa al momento.
func _kill_fade() -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	for m in [_music_a, _music_b]:
		if m != _active:
			m.stop()
	if _active:
		_active.volume_db = 0.0 if _active.playing else SILENT_DB


func _play_one(path: String, bus: StringName, volume_db: float, pitch: float) -> void:
	if path.is_empty():
		push_warning("Audio: clave desconocida")
		return
	var player := _free_player()
	player.bus = bus
	player.stream = load(path)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func _free_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	return _pool[0]
