extends Node2D
## Online match: Mu'min's networked TestLevel with Rua'a's HUD, Pause and
## CoachChat on top. The lobby link adds this under /root/OnlineRace on every
## peer when NetworkManager.match_started fires.
##
## HUD values come from the replicated player nodes. There are no rings or
## finish line yet, so progress is how far right a player is in the arena.

const ARENA_WIDTH := 960.0
## PlaceholderPlayer.SPEED
const MAX_SPEED := 300.0
const LOBBY_NOTICE_KEY := "lobby_notice"
const LobbyPlayers := preload("res://ui/integration/lobby_players.gd")

var match_seed := 0

@onready var _level: Node2D = $Level
@onready var _players_root: Node2D = $Level/Players
@onready var _hud: RaceHUD = %HUD
@onready var _pause: PauseMenu = %Pause
@onready var _chat: CoachChat = %CoachChat

var _time := 0.0
var _last_local_x := NAN
var _shown_speed := 0.0
var _quitting := false


func _ready() -> void:
	GameState.set_phase(GameState.Phase.PLAYING)
	UIRouter.session["mode"] = UIRouter.Mode.MULTIPLAYER
	UIAudio.play_music("race")
	# The Role 1 pause menu replaces the test level's Leave button.
	var old_hud := _level.get_node_or_null("HUD") as CanvasLayer
	if old_hud:
		old_hud.visible = false

	_hud.set_mode(UIRouter.Mode.MULTIPLAYER)
	_hud.coach_button_pressed.connect(_chat.toggle)
	_hud.pause_button_pressed.connect(_pause.open.bind(true))
	_pause.coach_pressed.connect(_chat.open)
	_pause.quit_to_menu_pressed.connect(_on_quit_to_menu)
	_pause.menu_opened.connect(func(_multi: bool) -> void: GameState.set_phase(GameState.Phase.PAUSED))
	_pause.menu_closed.connect(func() -> void: GameState.set_phase(GameState.Phase.PLAYING))

	NetworkManager.players_changed.connect(_refresh_players)
	NetworkManager.server_closed.connect(_on_server_closed)
	NetworkManager.match_ended.connect(_on_match_ended)
	_refresh_players()
	_hud.play_countdown()


func _process(delta: float) -> void:
	_time += delta
	_hud.set_time(_time)
	if not is_instance_valid(_players_root) or _players_root.is_queued_for_deletion():
		return  # the match ended; the level is gone while the screen fades out
	var local_id := multiplayer.get_unique_id()
	var standings: Array = []
	for node in _players_root.get_children():
		var body := node as Node2D
		if body:
			standings.append({"id": int(body.get("peer_id")), "x": body.position.x})
	standings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x > b.x)
	for i in standings.size():
		var entry: Dictionary = standings[i]
		var progress := clampf(entry.x / ARENA_WIDTH, 0.0, 1.0)
		if entry.id == local_id:
			_hud.set_local_progress(progress)
			_hud.set_race_position(i + 1, standings.size())
			# Clients do not receive velocity, so derive speed from movement.
			if not is_nan(_last_local_x) and delta > 0.0:
				# Positions arrive on network ticks, not every frame: smooth it.
				_shown_speed = lerpf(_shown_speed, absf(entry.x - _last_local_x) / delta, 0.2)
				_hud.set_speed(_shown_speed, MAX_SPEED)
			_last_local_x = entry.x
		else:
			var opponent := _opponent_base(entry.id)
			if opponent.is_empty():
				continue
			opponent["position"] = i + 1
			opponent["progress"] = progress
			_hud.update_opponent(opponent)


func _refresh_players() -> void:
	var opponents: Array = []
	for player in LobbyPlayers.for_ui():
		if player.is_local:
			_hud.set_local_player(player)
		else:
			opponents.append(_opponent_base(player.id))
	_hud.set_opponents(opponents)


func _opponent_base(id: int) -> Dictionary:
	if not NetworkManager.players.has(id):
		return {}
	var ids: Array = NetworkManager.players.keys()
	ids.sort()
	return {
		"id": id,
		"name": str(NetworkManager.players[id].name),
		"avatar": ids.find(id) % 4,
		"rings": 0,
		"position": 0,
		"progress": 0.0,
		"finished": false,
		"connection": "connected",
	}


func _on_quit_to_menu() -> void:
	# PauseMenu navigates to the main menu itself (auto_navigate).
	_quitting = true
	NetworkManager.leave_game()


func _on_server_closed() -> void:
	UIRouter.session[LOBBY_NOTICE_KEY] = "The host closed the room"


func _on_match_ended() -> void:
	GameState.set_phase(GameState.Phase.LOBBY)
	# Unload the level now, not after the fade. On the host this sends the
	# spawner's despawns before NetworkManager.end_match() sends its end RPC,
	# so clients never get a despawn for a square they already freed.
	if is_instance_valid(_level):
		_level.get_parent().remove_child(_level)
		_level.queue_free()
	if _quitting:
		return
	# Wait one frame so server_closed (emitted right after) can leave a notice.
	await get_tree().process_frame
	UIRouter.go_to(UIRouter.LOBBY)
