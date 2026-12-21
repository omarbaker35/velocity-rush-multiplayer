extends Node
## Audio service: music with crossfades on the Music bus, pooled one-shot SFX on the SFX bus.
## Streams are loaded from res://audio/{music,sfx}/<name>.(ogg|wav) and cached. No-ops when headless.

const SFX_POOL := 12
const MUSIC_FADE := 0.8

var _sfx_players: Array[AudioStreamPlayer] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_current: StringName = &""
var _cache: Dictionary = {}
var _last_played: Dictionary = {}
var _enabled := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_enabled = DisplayServer.get_name() != "headless"
	Settings.ensure_buses()
	for i in SFX_POOL:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_players.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_a.bus = &"Music"
	add_child(_music_a)
	_music_b = AudioStreamPlayer.new()
	_music_b.bus = &"Music"
	add_child(_music_b)

func _load(kind: String, name: StringName) -> AudioStream:
	var key := "%s/%s" % [kind, name]
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStream = null
	for ext in ["ogg", "wav"]:
		var path := "res://audio/%s/%s.%s" % [kind, name, ext]
		if ResourceLoader.exists(path):
			stream = load(path)
			break
	if stream and kind == "music":
		_make_looping(stream)
	_cache[key] = stream
	return stream

static func _make_looping(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		# loop_end is in sample frames; 0 would make the loop empty.
		wav.loop_end = int(round(wav.get_length() * wav.mix_rate))
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true

## Plays a one-shot. Rapid repeats of the same sound are rate-limited to avoid clipping.
func sfx(name: StringName, pitch_variance: float = 0.06, volume_db: float = 0.0) -> void:
	if not _enabled:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(name, -1000)) < 35:
		return
	_last_played[name] = now
	var stream := _load("sfx", name)
	if stream == null:
		return
	var player: AudioStreamPlayer = null
	for p in _sfx_players:
		if not p.playing:
			player = p
			break
	if player == null:
		player = _sfx_players[0]
		_sfx_players.push_back(_sfx_players.pop_front())
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_variance, pitch_variance)
	player.play()

func play_music(name: StringName) -> void:
	if not _enabled or name == _music_current:
		return
	var stream := _load("music", name)
	_music_current = name
	var old := _music_a if _music_a.playing else _music_b
	var new := _music_b if old == _music_a else _music_a
	if stream:
		new.stream = stream
		new.volume_db = -40.0
		new.play()
		create_tween().tween_property(new, "volume_db", 0.0, MUSIC_FADE)
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -40.0, MUSIC_FADE)
		tw.tween_callback(old.stop)

func stop_music() -> void:
	_music_current = &""
	for p in [_music_a, _music_b]:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -40.0, MUSIC_FADE)
			tw.tween_callback(p.stop)
