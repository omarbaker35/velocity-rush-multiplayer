
extends Node
## The online match flow through the real Role 1 screens, host and client.
## Lobby -> OnlineRace -> Lobby.

const SETTINGS := preload("res://ui/services/settings_store.gd")
const PORT := 7794
const SCENE := "res://multiplayer/godot/online_flow_test.tscn"
const LOBBY := "res://scenes/ui/Lobby.tscn"
const STEP_TIMEOUT := 15.0


## Counts engine and script errors in this process.
class ErrorCounter extends Logger:
	var count := 0
	var first := ""

	func _log_error(function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		count += 1
		if first.is_empty():
			first = "%s (%s:%d %s)" % [
				rationale if rationale else code,
				file,
				line,
				function
			]

	func _log_message(_message: String, _error: bool) -> void:
		pass


var net: Node
var _errors := ErrorCounter.new()
var _client_pid := 0
var _report: Array = []
var _speed_report: Array = []
var _measured := false


# ==========================================
# Initialization
# ==========================================

func _ready() -> void:

	OS.add_logger(_errors)

	net = get_node("/root/NetworkManager")

	# Keep this test node alive during scene changes.
	var stand_in := Node.new()
	get_tree().root.add_child.call_deferred(stand_in)

	await get_tree().process_frame

	get_tree().current_scene = stand_in

	# Client process.
	if "--role=client" in OS.get_cmdline_user_args():
		_run_client()
		return

	# Host process.
	var saved: Dictionary = SETTINGS.load_settings()
	var mocked := saved.duplicate()

	mocked.use_mock = true
	SETTINGS.save_settings(mocked)

	var failure := await _host_steps()

	# Stop the client process if it is still running.
	if _client_pid:
		OS.kill(_client_pid)
		_client_pid = 0

	# Leave multiplayer session.
	net.leave_game()

	# Restore original settings.
	SETTINGS.save_settings(saved)

	# Clean audio resources before exiting.
	await _shutdown_audio()

	if failure.is_empty() and _errors.count > 0:
		failure = "the host logged %d error(s), first: %s" % [
			_errors.count,
			_errors.first
		]

	# Final result.
	if failure.is_empty():
		print("ONLINE_FLOW_OK")
		get_tree().quit(0)
	else:
		print("ONLINE_FLOW_FAIL: ", failure)
		get_tree().quit(1)


# ==========================================
# Audio cleanup
# ==========================================

func _shutdown_audio() -> void:

	# Stop and release every audio player first,
	# including UIAudio's players.
	var audio_players: Array[Node] = []
	_collect_audio_players(get_tree().root, audio_players)

	for player in audio_players:
		if not is_instance_valid(player):
			continue

		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
		elif player is AudioStreamPlayer2D:
			player.stop()
			player.stream = null
		elif player is AudioStreamPlayer3D:
			player.stop()
			player.stream = null

		if not player.is_queued_for_deletion():
			player.queue_free()

	# Let queued players and their playback objects be destroyed.
	await get_tree().process_frame
	await get_tree().process_frame

	# Clear UIAudio static resources and remove custom buses.
	UIAudio.shutdown()

	await get_tree().process_frame


func _collect_audio_players(
	node: Node,
	result: Array[Node]
) -> void:

	for child in node.get_children():

		var is_audio_player := (
			child is AudioStreamPlayer
			or child is AudioStreamPlayer2D
			or child is AudioStreamPlayer3D
		)

		if is_audio_player:
			result.append(child)
		else:
			_collect_audio_players(child, result)


func _on_client_server_closed() -> void:

	await _shutdown_audio()

	get_tree().quit(0)


# ==========================================
# Host flow
# ==========================================

func _host_steps() -> String:

	var lobby := await _open_lobby()

	lobby.host_requested.emit("Host", PORT, 2)

	_client_pid = OS.create_process(
		OS.get_executable_path(),
		[
			"--headless",
			"--path",
			ProjectSettings.globalize_path("res://"),
			SCENE,
			"--",
			"--role=client"
		]
	)

	if not await _wait(func() -> bool:
		return net.players.size() == 2
	):
		return "the client never joined"

	# First race: client tests its HUD speed.
	if not await _race(lobby):
		return "the first race did not start with two squares"

	if not await _wait(func() -> bool:
		return not _speed_report.is_empty()
	):
		return "the client never reported its HUD speed"

	print(
		"client HUD while running: %s on %d of %d frames, BOOST on %d"
		% _speed_report
	)

	if _speed_report[0] != "060" or _speed_report[1] != _speed_report[2]:
		return "the client HUD did not hold its top speed (600 px/s shows as 060)"

	if _speed_report[3] > 0:
		return "the HUD showed BOOST at plain top speed"

	var hud: Node = get_tree().root.get_node("OnlineRace").get_node("%HUD")

	if hud._speed_label.text != "000" or hud._boost_label.visible:
		return "the idle host's HUD shows %s, BOOST %s" % [
			hud._speed_label.text,
			hud._boost_label.visible
		]

	# Host ends the match.
	net.end_match()

	var level := get_tree().root.get_node_or_null("OnlineRace/Level")

	if level != null and not level.is_queued_for_deletion():
		return "the race level was still loaded right after match_ended"

	if not await _wait(func() -> bool:
		return _room_lobby() != null
	):
		return "the host did not return to the lobby's room view"

	if _room_lobby().get_players().size() != 2:
		return "the host lobby lists %d players, expected 2" % _room_lobby().get_players().size()

	if not await _wait(func() -> bool:
		return not _report.is_empty()
	):
		return "the client never reported back from the lobby"

	print(
		"after end_match: client room view %s, connected %s, %d players, %d errors"
		% _report
	)

	if not _report[0] or not _report[1] or _report[2] != 2:
		return "the client did not return to its room view, connected, with both players"

	if _report[3] > 0:
		return "the client logged %d error(s)" % _report[3]

	# Second race: client disconnects.
	if not await _race(_room_lobby()):
		return "the second race did not start"

	OS.kill(_client_pid)
	_client_pid = 0

	if not await _wait(func() -> bool:
		return not net.in_match
	):
		return "the match did not end when the client crashed"

	if not await _wait(func() -> bool:
		return _room_lobby() != null
	):
		return "after the crash the host did not return to its room view"

	if not net.multiplayer.is_server() or net.players.keys() != [1]:
		return "after the crash the host should still be hosting, alone"

	if _room_lobby().get_players().size() != 1:
		return "after the crash the host lobby lists %d players" % _room_lobby().get_players().size()

	return ""


# ==========================================
# Start race
# ==========================================

## Ready up from the lobby, start, and wait for both squares.
func _race(lobby: LobbyScreen) -> bool:

	lobby.ready_changed.emit(true)

	if not await _wait(func() -> bool:
		return net.can_start()
	):
		return false

	lobby.start_race_requested.emit()

	if not await _wait(func() -> bool:
		return _square_count() == 2
	):
		return false

	await _seconds(0.5)

	return true


# ==========================================
# Client flow
# ==========================================

func _run_client() -> void:

	var lobby := await _open_lobby()

	net.connection_succeeded.connect(
		func() -> void:
			_current_lobby().ready_changed.emit(true)
	)

	net.match_started.connect(
		func(_seed: int) -> void:
			_measure_hud_speed()
	)

	net.match_ended.connect(_on_client_match_ended)

	net.server_closed.connect(_on_client_server_closed)

	lobby.join_requested.emit("Client", "127.0.0.1", PORT)


func _on_client_match_ended() -> void:

	if not await _wait(func() -> bool:
		return _room_lobby() != null
	):
		_send_report.rpc_id(1, [false, false, 0, _errors.count])
		return

	var connected: bool = (
		net.multiplayer.multiplayer_peer is ENetMultiplayerPeer
		and net.multiplayer.multiplayer_peer.get_connection_status()
		== MultiplayerPeer.CONNECTION_CONNECTED
	)

	await _seconds(0.3)

	_send_report.rpc_id(
		1,
		[
			true,
			connected,
			_room_lobby().get_players().size(),
			_errors.count
		]
	)

	_room_lobby().ready_changed.emit(true)


@rpc("any_peer", "call_remote", "reliable")
func _send_report(report: Array) -> void:

	_report = report


# ==========================================
# Client HUD speed measurement
# ==========================================

## First match only: hold right and measure 20 consecutive frames at top speed.
func _measure_hud_speed() -> void:

	if _measured:
		return

	_measured = true

	var path := "OnlineRace/Level/Players/%d" % multiplayer.get_unique_id()

	# Wait for the local player to spawn.
	if not await _wait(func() -> bool:
		return get_tree().root.get_node_or_null(path) != null
	):
		_send_speed_report.rpc_id(1, ["NOT_READY", 0, 20, 0])
		return

	var hud: Node = get_tree().root.get_node("OnlineRace").get_node("%HUD")

	# Wait until the player lands.
	await _seconds(0.4)

	# Start moving right.
	Input.action_press("ui_right")

	# Wait for the real HUD to reach 600 px/s.
	var deadline := Time.get_ticks_msec() + 2000

	while Time.get_ticks_msec() < deadline:

		if hud._speed_label.text == "060":
			break

		await get_tree().process_frame

	# Measure 20 consecutive frames.
	var values := {}
	var at_top := 0
	var boost := 0

	for i in 20:

		await get_tree().process_frame

		var speed_text: String = hud._speed_label.text

		values[speed_text] = true

		if speed_text == "060":
			at_top += 1

		if hud._boost_label.visible:
			boost += 1

	# Release movement input.
	Input.action_release("ui_right")

	var shown: String = "060" if at_top == 20 else str(values.keys())

	_send_speed_report.rpc_id(
		1,
		[shown, at_top, 20, boost]
	)


@rpc("any_peer", "call_remote", "reliable")
func _send_speed_report(report: Array) -> void:

	_speed_report = report


# ==========================================
# Helpers
# ==========================================

func _open_lobby() -> LobbyScreen:

	get_tree().change_scene_to_file(LOBBY)

	await _wait(func() -> bool:
		return _current_lobby() != null \
			and _current_lobby().has_node("ServiceLink")
	)

	return _current_lobby()


func _current_lobby() -> LobbyScreen:

	return get_tree().current_scene as LobbyScreen


## The lobby, once it shows the room view.
func _room_lobby() -> LobbyScreen:

	var lobby := _current_lobby()

	if lobby \
		and lobby.has_node("ServiceLink") \
		and lobby._view == LobbyScreen.View.ROOM:
		return lobby

	return null


func _square_count() -> int:

	var players := get_tree().root.get_node_or_null(
		"OnlineRace/Level/Players"
	)

	return players.get_child_count() if players else 0


func _wait(condition: Callable) -> bool:

	var deadline := Time.get_ticks_msec() + int(STEP_TIMEOUT * 1000.0)

	while Time.get_ticks_msec() < deadline:

		if condition.call():
			return true

		await get_tree().process_frame

	return condition.call()


func _seconds(duration: float) -> void:

	await get_tree().create_timer(duration).timeout


