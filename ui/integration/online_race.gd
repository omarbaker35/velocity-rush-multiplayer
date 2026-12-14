
extends Node2D
## Integrated multiplayer race with gameplay and backend results.

const MAX_SPEED := 600.0
const LOBBY_NOTICE_KEY := "lobby_notice"
const LobbyPlayers := preload("res://ui/integration/lobby_players.gd")

signal backend_initialized

var match_seed := 0

@onready var _level: Node2D = $Level
@onready var _map: DemoLevel = $Level/Map
@onready var _players_root: Node2D = $Level/Players
@onready var _hud: RaceHUD = %HUD
@onready var _pause: PauseMenu = %Pause
@onready var _chat: CoachChat = %CoachChat

var _time := 0.0
var _quitting := false
var _local_finished := false
var _last_lives := 3

# Backend integration.
var _backend_ready := false
var _backend_initializing := false
var _result_save_started := false
var _result_saved := false
var _result_save_finished := false
var _best_time := -1.0
var _player_name := "Player"

# Match completion.
var _returning_to_lobby := false
var _finished_saving_peers: Dictionary = {}


func _ready() -> void:

	GameState.set_phase(GameState.Phase.PLAYING)
	UIRouter.session["mode"] = UIRouter.Mode.MULTIPLAYER
	UIAudio.play_music("race")

	var old_hud := _level.get_node_or_null("HUD") as CanvasLayer

	if old_hud:
		old_hud.visible = false

	_hud.set_mode(UIRouter.Mode.MULTIPLAYER)

	_hud.set_rings(0, false)
	_hud.set_lives(3, false)

	_hud.coach_button_pressed.connect(_chat.toggle)
	_hud.pause_button_pressed.connect(_pause.open.bind(true))

	_pause.coach_pressed.connect(_chat.open)
	_pause.quit_to_menu_pressed.connect(_on_quit_to_menu)

	_pause.menu_opened.connect(
		func(_multi: bool) -> void:
			GameState.set_phase(GameState.Phase.PAUSED)
	)

	_pause.menu_closed.connect(
		func() -> void:
			GameState.set_phase(GameState.Phase.PLAYING)
	)

	NetworkManager.players_changed.connect(_refresh_players)
	NetworkManager.server_closed.connect(_on_server_closed)
	NetworkManager.match_ended.connect(_on_match_ended)

	_refresh_players()
	_hud.play_countdown()

	_initialize_backend()


# ==========================================
# Backend initialization
# ==========================================

func _initialize_backend() -> void:

	_backend_initializing = true

	var local_id := multiplayer.get_unique_id()

	if NetworkManager.players.has(local_id):

		_player_name = str(
			NetworkManager.players[local_id].name
		)

	print("Registering multiplayer player: ", _player_name)

	_backend_ready = await ApiClient.ensure_multiplayer_player(
		_player_name
	)

	if _backend_ready:

		_best_time = await ApiClient.load_best_time()

		print("Backend connected: ", _player_name)

	else:

		print("Backend unavailable. Playing offline.")

	_backend_initializing = false

	backend_initialized.emit()


# ==========================================
# Gameplay and HUD
# ==========================================

func _process(delta: float) -> void:

	if not is_instance_valid(_level):
		return

	if _level.is_queued_for_deletion():
		return

	if not is_instance_valid(_players_root):
		return

	if _players_root.is_queued_for_deletion():
		return

	if not is_instance_valid(_map):
		return

	if not _local_finished:
		_time += delta

	_hud.set_time(_time)

	var local_id := multiplayer.get_unique_id()
	var standings: Array = []

	var rect: Rect2 = _map.get_level_rect()
	var finish_x: float = rect.end.x - 128.0

	for node in _players_root.get_children():

		var body := node as CharacterBody2D

		if body:

			standings.append({
				"id": int(body.get("peer_id")),
				"x": body.position.x,
				"body": body,
				"finished": bool(body.get("race_finished")),
				"eliminated": bool(body.get("eliminated"))
			})

	standings.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:

			if a.finished != b.finished:
				return a.finished

			if a.eliminated != b.eliminated:
				return not a.eliminated

			return a.x > b.x
	)

	for i in standings.size():

		var entry: Dictionary = standings[i]

		var progress := clampf(
			(float(entry.x) - rect.position.x)
			/ maxf(finish_x - rect.position.x, 1.0),
			0.0,
			1.0
		)

		if entry.finished:
			progress = 1.0

		if entry.id == local_id:

			_hud.set_local_progress(progress)

			_hud.set_race_position(
				i + 1,
				standings.size()
			)

			var own := entry.body as CharacterBody2D

			if own:

				_hud.set_speed(
					absf(own.velocity.x),
					MAX_SPEED
				)

				var current_lives := int(
					own.get("lives")
				)

				var current_rings := int(
					own.get("rings")
				)

				_hud.set_rings(current_rings)
				_hud.set_lives(current_lives)

				if current_lives < _last_lives:

					if current_lives > 0:

						_hud.show_message(
							"LIFE LOST!",
							Color.RED,
							1.5
						)

				_last_lives = current_lives

				if entry.eliminated:

					_show_local_result(
						false,
						current_rings,
						current_lives
					)

				elif entry.finished:

					_show_local_result(
						true,
						current_rings,
						current_lives
					)

		else:

			var opponent := _opponent_base(entry.id)

			if opponent.is_empty():
				continue

			opponent["position"] = i + 1
			opponent["progress"] = progress

			opponent["rings"] = int(
				entry.body.get("rings")
			)

			opponent["finished"] = entry.finished

			_hud.update_opponent(opponent)

	# Only the host decides when the match ends.
	if multiplayer.is_server():

		_check_match_completion()


# ==========================================
# Local race result
# ==========================================

func _show_local_result(
	completed: bool,
	rings: int,
	lives: int
) -> void:

	if _local_finished:
		return

	_local_finished = true

	_hud.set_speed(0.0, MAX_SPEED)

	if completed:

		_hud.set_local_progress(1.0)

		_hud.show_message(
			"FINISH!",
			Color.GOLD,
			5.0
		)

		UIAudio.play_sfx("confirm")

		print("LOCAL PLAYER FINISHED")

	else:

		_hud.show_message(
			"GAME OVER!",
			Color.RED,
			5.0
		)

		print("LOCAL PLAYER ELIMINATED")

	_save_race_result(
		completed,
		rings,
		lives
	)


# ==========================================
# Save result to database
# ==========================================

func _save_race_result(
	completed: bool,
	rings: int,
	lives: int
) -> void:

	if _result_save_started:
		return

	_result_save_started = true

	var results: Dictionary = {
		"level": "Multiplayer",
		"completed": completed,
		"time": _time,
		"rings": rings,
		"lives": lives
	}

	if _backend_initializing:

		await backend_initialized

	if not _backend_ready:

		print("Offline mode: result not saved.")

		_mark_result_save_finished()

		return

	if ApiClient.player_name != _player_name:

		push_warning(
			"Player identity mismatch. Result not saved."
		)

		_mark_result_save_finished()

		return

	var saved_result: Dictionary = await ApiClient.save_race_result(
		results
	)

	if saved_result.is_empty():

		print("Multiplayer result could not be saved.")

	else:

		_result_saved = true

		_best_time = float(
			saved_result.get("best_time", _best_time)
		)

		print("Multiplayer result saved successfully.")
		print("Player: ", _player_name)
		print("Time: ", results["time"])
		print("Rings: ", rings)
		print("Lives: ", lives)
		print("Completed: ", completed)
		print("Best time: ", _best_time)

	_mark_result_save_finished()


# ==========================================
# Result saving synchronization
# ==========================================

func _mark_result_save_finished() -> void:

	if _result_save_finished:
		return

	_result_save_finished = true

	if not NetworkManager.in_match:
		return

	if multiplayer.is_server():

		_finished_saving_peers[1] = true

	else:

		_notify_result_saved.rpc_id(
			1,
			match_seed
		)


@rpc("any_peer", "call_remote", "reliable")
func _notify_result_saved(seed_value: int) -> void:

	if not multiplayer.is_server():
		return

	if not NetworkManager.in_match:
		return

	if seed_value != match_seed:
		return

	var sender_id := multiplayer.get_remote_sender_id()

	if not NetworkManager.players.has(sender_id):
		return

	_finished_saving_peers[sender_id] = true

	print(
		"Player finished result processing: ",
		sender_id
	)


# ==========================================
# Match completion
# ==========================================

func _check_match_completion() -> void:

	if not multiplayer.is_server():
		return

	if not NetworkManager.in_match:
		return

	if _returning_to_lobby:
		return

	if NetworkManager.players.is_empty():
		return

	# Verify that every connected player
	# has finished or been eliminated.
	for id in NetworkManager.players.keys():

		var player := _players_root.get_node_or_null(
			str(id)
		)

		if not is_instance_valid(player):
			return

		var finished := bool(
			player.get("race_finished")
		)

		var eliminated := bool(
			player.get("eliminated")
		)

		if not finished and not eliminated:
			return

		# Wait until each player's save attempt ends.
		if not _finished_saving_peers.has(id):
			return

	_returning_to_lobby = true

	print("ALL PLAYERS COMPLETED THE MATCH")

	_return_to_lobby()


func _return_to_lobby() -> void:

	_hud.show_message(
		"MATCH OVER - RETURNING TO LOBBY",
		Color.GOLD,
		4.0
	)

	await get_tree().create_timer(5.0).timeout

	if not multiplayer.is_server():
		return

	if not NetworkManager.in_match:
		return

	NetworkManager.end_match()


# ==========================================
# Players and opponents
# ==========================================

func _refresh_players() -> void:

	var opponents: Array = []

	for player in LobbyPlayers.for_ui():

		if player.is_local:

			_hud.set_local_player(player)

		else:

			opponents.append(
				_opponent_base(player.id)
			)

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


# ==========================================
# Navigation
# ==========================================

func _on_quit_to_menu() -> void:

	_quitting = true

	NetworkManager.leave_game()


func _on_server_closed() -> void:

	UIRouter.session[LOBBY_NOTICE_KEY] = \
		"The host closed the room"


func _on_match_ended() -> void:

	GameState.set_phase(GameState.Phase.LOBBY)

	if is_instance_valid(_level):

		_level.get_parent().remove_child(_level)

		_level.queue_free()

	if _quitting:
		return

	await get_tree().process_frame

	UIRouter.go_to(UIRouter.LOBBY)
