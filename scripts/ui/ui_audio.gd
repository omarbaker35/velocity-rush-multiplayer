
## UIAudio - plays UI sound effects and menu/race music.
## Usage:
##   UIAudio.play_sfx("click")
##   UIAudio.play_music("menu")
##   UIAudio.set_bus_volume("Music", 0.5)

class_name UIAudio
extends Node

const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"

const SFX := {
	"hover": preload("res://assets/audio/sfx/ui_hover.wav"),
	"click": preload("res://assets/audio/sfx/ui_click.wav"),
	"back": preload("res://assets/audio/sfx/ui_back.wav"),
	"confirm": preload("res://assets/audio/sfx/ui_confirm.wav"),
	"error": preload("res://assets/audio/sfx/ui_error.wav"),
	"ring": preload("res://assets/audio/sfx/ring_collect.wav"),
	"countdown": preload("res://assets/audio/sfx/countdown_beep.wav"),
	"go": preload("res://assets/audio/sfx/countdown_go.wav"),
	"chat_send": preload("res://assets/audio/sfx/chat_send.wav"),
	"chat_receive": preload("res://assets/audio/sfx/chat_receive.wav"),
	"player_join": preload("res://assets/audio/sfx/player_join.wav"),
	"ready": preload("res://assets/audio/sfx/player_ready.wav"),
	"whoosh": preload("res://assets/audio/sfx/transition_whoosh.wav"),
}

const MUSIC := {
	"menu": preload("res://assets/audio/music/menu_theme.wav"),
	"race": preload("res://assets/audio/music/race_theme.wav"),
}

const SFX_PLAYER_COUNT := 6

static var _instance: UIAudio

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []

var _next_sfx := 0
var _current_music := ""
var _pending_music := ""


# ==========================================
# Static API
# ==========================================

static func play_sfx(
	sfx_name: String,
	pitch_variation: float = 0.0
) -> void:

	var audio := _get_instance()

	if audio.is_inside_tree():
		audio._play_sfx(sfx_name, pitch_variation)


static func play_music(music_name: String) -> void:

	var audio := _get_instance()

	if audio.is_inside_tree():
		audio._play_music(music_name)
	else:
		audio._pending_music = music_name


static func stop_music() -> void:

	var audio := _get_instance()

	audio._pending_music = ""

	if audio.is_inside_tree():
		audio._play_music("")


static func set_bus_volume(
	bus_name: String,
	volume_linear: float
) -> void:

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
# Audio buses
# ==========================================

static func ensure_buses() -> void:

	for bus_name in [MUSIC_BUS, SFX_BUS]:

		if AudioServer.get_bus_index(bus_name) == -1:

			AudioServer.add_bus()

			var index := AudioServer.bus_count - 1

			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")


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

	if _pending_music != "":

		_play_music(_pending_music)

		_pending_music = ""


# ==========================================
# Sound effects
# ==========================================

func _play_sfx(
	sfx_name: String,
	pitch_variation: float
) -> void:

	if not SFX.has(sfx_name):

		push_warning("UIAudio: unknown sfx '%s'" % sfx_name)

		return

	var player := _sfx_players[_next_sfx]

	_next_sfx = (_next_sfx + 1) % _sfx_players.size()

	player.stream = SFX[sfx_name]

	player.pitch_scale = 1.0 + randf_range(
		-pitch_variation,
		pitch_variation
	)

	player.play()


# ==========================================
# Music
# ==========================================

func _play_music(music_name: String) -> void:

	if music_name == _current_music and _music_player.playing:
		return

	_current_music = music_name

	var tween := create_tween()

	if _music_player.playing:

		tween.tween_property(
			_music_player,
			"volume_db",
			-40.0,
			0.4
		)

	tween.tween_callback(
		_start_music.bind(music_name)
	)


func _start_music(music_name: String) -> void:

	_music_player.stop()

	if music_name == "" or not MUSIC.has(music_name):
		return

	_music_player.stream = MUSIC[music_name]

	_music_player.volume_db = -40.0

	_music_player.play()

	create_tween().tween_property(
		_music_player,
		"volume_db",
		0.0,
		0.6
	)


func _on_music_finished() -> void:

	if _current_music != "":
		_music_player.play()


# ==========================================
# Cleanup on exit
# ==========================================

func _exit_tree() -> void:

	# Stop and completely free the music player.

	if is_instance_valid(_music_player):

		_music_player.stop()
		_music_player.stream = null
		_music_player.free()

	_music_player = null

	# Stop and completely free all sound players.

	for player in _sfx_players:

		if is_instance_valid(player):

			player.stop()
			player.stream = null
			player.free()

	_sfx_players.clear()

	# Clear internal state.

	_current_music = ""
	_pending_music = ""

	# Release singleton reference.

	if _instance == self:
		_instance = null

	# Keep AudioServer buses until engine shutdown.
	# Do not remove dynamically-created buses here.
