extends Node
## Headless disconnect test with real processes.
## Host role (default): hosts, launches client processes, kills them mid-match,
## and checks that the survivors return to the lobby still connected.
## Client role (`-- --role=client --name=A`): joins, readies, and reports back
## to the host through `_report` when a match ends while it is still connected.
##
## Run: godot --headless --path . multiplayer/godot/disconnect_test.tscn

const PORT := 7791
const SCENE := "res://multiplayer/godot/disconnect_test.tscn"
const STEP_TIMEOUT := 15.0

var net: Node
var lobby: Node
var _pids: Dictionary = {}  # client name -> pid
var _reports: Dictionary = {}  # peer id -> String


func _ready() -> void:
	net = get_node("/root/NetworkManager")
	# The real lobby screen loads and unloads the level, as in the game.
	lobby = load("res://ui/screens/lobby.tscn").instantiate()
	add_child(lobby)
	var args := _user_args()
	if args.get("role", "host") == "client":
		_run_client(args.get("name", "Client"))
	else:
		_run_host()


# --- client -------------------------------------------------------------------

func _run_client(client_name: String) -> void:
	net.connection_succeeded.connect(func() -> void: net.set_ready(true))
	# Hold right during a match, so the host can see client input arrive.
	net.match_started.connect(func(_seed: int) -> void: Input.action_press("ui_right"))
	net.match_ended.connect(func() -> void: Input.action_release("ui_right"))
	net.match_ended.connect(_on_client_match_ended)
	net.server_closed.connect(func() -> void: get_tree().quit(0))
	if net.join_game(client_name, "127.0.0.1", PORT) != OK:
		get_tree().quit(1)


func _on_client_match_ended() -> void:
	await get_tree().process_frame
	var connected: bool = net.multiplayer.multiplayer_peer is ENetMultiplayerPeer \
			and net.multiplayer.multiplayer_peer.get_connection_status() \
					== MultiplayerPeer.CONNECTION_CONNECTED
	var level_gone := get_tree().root.get_node_or_null("GameScreen") == null
	var verdict := "lobby" if connected and level_gone and not net.in_match else \
			"bad connected=%s level_gone=%s in_match=%s" % [connected, level_gone, net.in_match]
	_report.rpc_id(1, verdict)
	net.set_ready(true)


@rpc("any_peer", "call_remote", "reliable")
func _report(verdict: String) -> void:
	_reports[multiplayer.get_remote_sender_id()] = verdict


# --- host ---------------------------------------------------------------------

func _run_host() -> void:
	var failure := await _host_steps()
	for pid: int in _pids.values():
		OS.kill(pid)
	net.leave_game()
	if failure.is_empty():
		print("DISCONNECT_OK")
		get_tree().quit(0)
	else:
		push_error(failure)
		print("DISCONNECT_FAIL: ", failure)
		get_tree().quit(1)


## Returns an empty string on success, otherwise the first failure.
func _host_steps() -> String:
	if net.host_game("Host", PORT) != OK:
		return "could not host on port %d" % PORT
	net.set_ready(true)
	_spawn_client("A")
	_spawn_client("B")
	_spawn_client("C")

	# 1. Four players, match starts, every square is spawned.
	if not await _wait(func() -> bool: return net.can_start() and net.players.size() == 4):
		return "four players never became ready (have %d)" % net.players.size()
	net.start_match()
	if not await _wait(func() -> bool: return _square_count() == 4):
		return "the host did not spawn four squares"
	var start_x := {}
	for square in _squares():
		start_x[square.peer_id] = square.position.x
	await _seconds(0.5)
	for square in _squares():
		var moved: float = square.position.x - start_x[square.peer_id]
		if square.peer_id == 1 and absf(moved) > 1.0:
			return "the host square moved with no input"
		if square.peer_id != 1 and moved < 20.0:
			return "client %d input did not move its square (%.1f px)" % [square.peer_id, moved]

	# 2. One client crashes: the match goes on for the other three.
	var started := Time.get_ticks_msec()
	_kill("A")
	if not await _wait(func() -> bool: return net.players.size() == 3):
		return "the host never noticed client A crash"
	print("crash detected in %d ms" % (Time.get_ticks_msec() - started))
	if not net.in_match:
		return "a match with three players left must keep running"
	if not await _wait(func() -> bool: return _square_count() == 3):
		return "the crashed player's square was not removed"

	# 3. Host ends the match: clients come back to the lobby and stay connected.
	_reports.clear()
	net.end_match()
	if net.in_match or _level() != null or not lobby.visible:
		return "the host did not return to its lobby"
	if not await _wait(func() -> bool: return _reports.size() == 2):
		return "clients did not report back from the lobby (%s)" % _reports
	for verdict: String in _reports.values():
		if verdict != "lobby":
			return "a client did not return cleanly: %s" % verdict
	if net.players.size() != 3:
		return "players were lost on end_match"

	# 4. Second match; one crash leaves two players, a second crash leaves the host
	#    alone, and the match ends on its own while the host keeps hosting.
	net.set_ready(true)
	if not await _wait(func() -> bool: return net.can_start()):
		return "the lobby could not start a second match"
	net.start_match()
	if not await _wait(func() -> bool: return _square_count() == 3):
		return "the second match did not spawn three squares"
	_kill("B")
	if not await _wait(func() -> bool: return net.players.size() == 2):
		return "the host never noticed client B crash"
	if not net.in_match:
		return "a match with two players left must keep running"
	_kill("C")
	if not await _wait(func() -> bool: return not net.in_match):
		return "the match did not end when the host was left alone"
	if not net.multiplayer.is_server() or not (net.multiplayer.multiplayer_peer is ENetMultiplayerPeer):
		return "the host stopped hosting"
	if net.players.keys() != [1] or net.players[1].ready:
		return "the host lobby should hold only the host, not ready: %s" % net.players
	if _level() != null or not lobby.visible:
		return "the host did not return to its lobby"

	# 5. The lobby accepts newcomers again.
	_spawn_client("D")
	if not await _wait(func() -> bool: return net.players.size() == 2):
		return "a new client could not join after the match ended"
	return ""


func _spawn_client(client_name: String) -> void:
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), SCENE,
			"--", "--role=client", "--name=" + client_name]
	_pids[client_name] = OS.create_process(OS.get_executable_path(), args)


## SIGKILL: no goodbye packet, the host has to notice the silence.
func _kill(client_name: String) -> void:
	OS.kill(_pids[client_name])
	_pids.erase(client_name)


func _level() -> Node:
	return get_tree().root.get_node_or_null("GameScreen")


func _squares() -> Array[Node]:
	var result: Array[Node] = []
	var level := _level()
	if level == null:
		return result
	for square in level.get_node("TestLevel/Players").get_children():
		if not square.is_queued_for_deletion():
			result.append(square)
	return result


func _square_count() -> int:
	return _squares().size()


func _wait(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + int(STEP_TIMEOUT * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await get_tree().process_frame
	return condition.call()


func _seconds(duration: float) -> void:
	await get_tree().create_timer(duration).timeout


func _user_args() -> Dictionary:
	var result := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			var pair := arg.substr(2).split("=", true, 1)
			result[pair[0]] = pair[1]
	return result
