extends Node
## Gestor de audio: música con fundido y efectos con un pool de reproductores.
## Buses: Music, SFX y Voice (ver default_bus_layout.tres).

const MUSIC := {
	"menu": "res://assets/audio/music/menu_music.ogg",
	"menu_alt": "res://assets/audio/music/menu_music2.ogg",
	"game": "res://assets/audio/music/gameMusic.ogg",
	"game_alt": "res://assets/audio/music/gameplay_music.ogg",
	"options": "res://assets/audio/music/menu2.ogg",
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
	"highscore": "res://assets/audio/sfx/highscore.mp3",
	"options": "res://assets/audio/sfx/options.mp3",
	"woah": "res://assets/audio/sfx/woah.mp3",
	"wow": "res://assets/audio/sfx/wow.mp3",
}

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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	for m in [_music_a, _music_b]:
		m.bus = &"Music"
		add_child(m)


func play_sfx(key: String, volume_db := 0.0, pitch := 1.0) -> void:
	_play_one(SFX.get(key, ""), &"SFX", volume_db, pitch)


func play_combo_voice(level: int) -> void:
	_play_one(COMBO_VOICE.get(clampi(level, 2, 8), ""), &"Voice", 0.0, 1.0)


func play_music(key: String) -> void:
	if key == _current_music:
		return
	_current_music = key
	var incoming := _music_b if _music_a.playing else _music_a
	var outgoing := _music_a if incoming == _music_b else _music_b
	var stream: AudioStream = load(MUSIC[key])
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	incoming.stream = stream
	incoming.volume_db = -40.0
	incoming.play()
	var tw := create_tween().set_parallel()
	tw.tween_property(incoming, "volume_db", 0.0, FADE_TIME)
	if outgoing.playing:
		tw.tween_property(outgoing, "volume_db", -40.0, FADE_TIME)
		tw.chain().tween_callback(outgoing.stop)


func stop_music() -> void:
	_current_music = ""
	for m in [_music_a, _music_b]:
		if m.playing:
			var tw := create_tween()
			tw.tween_property(m, "volume_db", -40.0, FADE_TIME)
			tw.tween_callback(m.stop)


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
