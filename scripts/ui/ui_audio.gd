
## UIAudio - plays UI sound effects and menu/race music.

class_name UIAudio
extends Node

const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const SFX_PLAYER_COUNT := 6

# Audio resource paths (no static preloaded audio resources).
const SFX_PATHS := {
	"hover": "res://assets/audio/sfx/ui_hover.wav",
	"click": "res://assets/audio/sfx/ui_click.wav",
	"back": "res://assets/audio/sfx/ui_back.wav",
	"confirm": "res://assets/audio/sfx/ui_confirm.wav",
	"error": "res://assets/audio/sfx/ui_error.wav",
	"ring": "res://assets/audio/sfx/ring_collect.wav",
	"countdown": "res://assets/audio/sfx/countdown_beep.wav",
	"go": "res://assets/audio/sfx/countdown_go.wav",
	"chat_send": "res://assets/audio/sfx/chat_send.wav",
	"chat_receive": "res://assets/audio/sfx/chat_receive.wav",
	"player_join": "res://assets/audio/sfx/player_join.wav",
	"ready": "res://assets/audio/sfx/player_ready.wav",
	"whoosh": "res://assets/audio/sfx/transition_whoosh.wav"
}

const MUSIC_PATHS := {
	"menu": "res://assets/audio/music/menu_theme.wav",
	"race": "res://assets/audio/music/race_theme.wav"
}

static var _instance: UIAudio

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []

var _next_sfx := 0
var _current_music := ""
var _pending_music := ""
var _pending_sfx: Array[Dictionary] = []

var _music_tween: Tween
var _cleaned := false


# ==========================================
# Headless detection
# ==========================================

static func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


# ==========================================
# Static API
# ==========================================

static func play_sfx(
	sfx_name: String,
	pitch_variation: float = 0.0
) -> void:

	if _is_headless():
		return

	var audio := _get_instance()

	if audio.is_inside_tree():
		audio._play_sfx(sfx_name, pitch_variation)
	else:
		audio._pending_sfx.append({
			"name": sfx_name,
			"pitch": pitch_variation
		})


static func play_music(music_name: String) -> void:

	if _is_headless():
		return

	var audio := _get_instance()

	if audio.is_inside_tree():
		audio._play_music(music_name)
	else:
		audio._pending_music = music_name


static func stop_music() -> void:

	if _is_headless():
		return

	var audio := _get_instance()

	audio._pending_music = ""

	if audio.is_inside_tree():
		audio._play_music("")


static func set_bus_volume(
	bus_name: String,
	volume_linear: float
) -> void:

	if _is_headless():
		return

	ensure_buses()

	var index := AudioServer.get_bus_index(bus_name)

	if index == -1:
		return

	volume_linear = clampf(volume_linear, 0.0, 1.0)

	AudioServer.set_bus_volume_db(
		index,
		linear_to_db(maxf(volume_linear, 0.0001))
	)

	AudioServer.set_bus_mute(index, volume_linear <= 0.001)


# ==========================================
# Safe shutdown
# ==========================================

static func shutdown() -> void:

	var audio := _instance

	_instance = null

	if is_instance_valid(audio):

		audio._cleanup_audio()

		if audio.is_inside_tree():
			audio.free()
		else:
			audio.free()


# ==========================================
# Audio buses
# ==========================================

static func ensure_buses() -> void:

	if _is_headless():
		return

	for bus_name in [MUSIC_BUS, SFX_BUS]:

		if AudioServer.get_bus_index(bus_name) == -1:

			AudioServer.add_bus()

			var index := AudioServer.bus_count - 1

			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")

	# Keep buses until engine shutdown.
	# Other game systems may use them.


# ==========================================
# Singleton
# ==========================================

static func _get_instance() -> UIAudio:

	if not is_instance_valid(_instance):

		ensure_buses()

		_instance = UIAudio.new()
		_instance.name = "UIAudio"

		var tree := Engine.get_main_loop() as SceneTree

		tree.root.add_child.call_deferred(_instance)

	return _instance


# ==========================================
# Initialization
# ==========================================

func _init() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = MUSIC_BUS

	_music_player.finished.connect(_on_music_finished)

	add_child(_music_player)

	for i in SFX_PLAYER_COUNT:

		var player := AudioStreamPlayer.new()
		player.bus = SFX_BUS

		add_child(player)

		_sfx_players.append(player)


func _ready() -> void:

	if _is_headless():
		return

	if _pending_music != "":

		_play_music(_pending_music)
		_pending_music = ""

	for request in _pending_sfx:

		_play_sfx(
			str(request.get("name", "")),
			float(request.get("pitch", 0.0))
		)

	_pending_sfx.clear()


# ==========================================
# Sound effects
# ==========================================

func _play_sfx(
	sfx_name: String,
	pitch_variation: float
) -> void:

	if _is_headless() or _cleaned:
		return

	if not SFX_PATHS.has(sfx_name):

		push_warning("UIAudio: unknown sfx '%s'" % sfx_name)
		return

	if _sfx_players.is_empty():
		return

	var stream := load(SFX_PATHS[sfx_name]) as AudioStream

	if stream == null:

		push_error("UIAudio: failed to load " + sfx_name)
		return

	var player := _sfx_players[_next_sfx]

	_next_sfx = (_next_sfx + 1) % _sfx_players.size()

	player.stream = stream

	player.pitch_scale = 1.0 + randf_range(
		-pitch_variation,
		pitch_variation
	)

	player.play()


# ==========================================
# Music
# ==========================================

func _play_music(music_name: String) -> void:

	if _is_headless() or _cleaned:
		return

	if not is_instance_valid(_music_player):
		return

	if music_name == _current_music and _music_player.playing:
		return

	if _music_tween != null and is_instance_valid(_music_tween):
		_music_tween.kill()

	_current_music = music_name

	_music_tween = create_tween()

	if _music_player.playing:

		_music_tween.tween_property(
			_music_player,
			"volume_db",
			-40.0,
			0.4
		)

	_music_tween.tween_callback(
		_start_music.bind(music_name)
	)


func _start_music(music_name: String) -> void:

	if _is_headless() or _cleaned:
		return

	if not is_instance_valid(_music_player):
		return

	_music_player.stop()
	_music_player.stream = null

	if music_name == "" or not MUSIC_PATHS.has(music_name):
		return

	var stream := load(MUSIC_PATHS[music_name]) as AudioStream

	if stream == null:

		push_error("UIAudio: failed to load music " + music_name)
		return

	_music_player.stream = stream
	_music_player.volume_db = -40.0

	_music_player.play()

	_music_tween = create_tween()

	_music_tween.tween_property(
		_music_player,
		"volume_db",
		0.0,
		0.6
	)


func _on_music_finished() -> void:

	if (
		not _is_headless()
		and not _cleaned
		and _current_music != ""
		and is_instance_valid(_music_player)
	):
		_music_player.play()


# ==========================================
# Release audio resources
# ==========================================

func _cleanup_audio() -> void:

	if _cleaned:
		return

	_cleaned = true

	# Stop active music transitions.

	if _music_tween != null and is_instance_valid(_music_tween):
		_music_tween.kill()

	_music_tween = null

	# Stop music and release its stream.

	if is_instance_valid(_music_player):

		_music_player.stop()

		if _music_player.finished.is_connected(_on_music_finished):
			_music_player.finished.disconnect(_on_music_finished)

		_music_player.stream = null

	# Stop all sound effects and release their streams.

	for player in _sfx_players:

		if is_instance_valid(player):

			player.stop()
			player.stream = null

	_sfx_players.clear()

	# Clear internal state.

	_current_music = ""
	_pending_music = ""
	_pending_sfx.clear()
	_next_sfx = 0


# ==========================================
# Cleanup on exit
# ==========================================

func _exit_tree() -> void:

	_cleanup_audio()

	if _instance == self:
		_instance = null

