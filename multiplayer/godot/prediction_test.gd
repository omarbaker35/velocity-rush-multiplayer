extends Node
## Client-side prediction test, in two parts.
##
## 1. A real NetSync in owner mode against a simulated host 100 ms away each
##    way, using NetworkManager's real input queue, with 10% of input packets
##    lost. Checks: the square moves on the tick the key goes down; no
##    corrections when the host agrees; one correction to the host's answer
##    when it does something the client could not predict (a knockback).
## 2. The real wiring: a host and a client process. The client runs, jumps and
##    stops; then the host shoves the client's square and the client must
##    follow.
##
## Run: godot --headless --path . multiplayer/godot/prediction_test.tscn

const NetSync := preload("res://multiplayer/src/net_sync.gd")
const PORT := 7793
const SCENE := "res://multiplayer/godot/prediction_test.tscn"
const TICK := 1.0 / 60.0
const LATENCY_TICKS := 6  # 100 ms each way
const OWNER_ID := 2

var net: Node
var _client_pid := 0
var _report: Array = []
var _shove_report: Array = []


## Stands in for a player: moves along x only, so both sides agree exactly.
class FakePlayer extends Node2D:
	var peer_id := 0
	var scripted := [0.0, false]

	func read_input() -> Array:
		return scripted

	func step(direction: float, _jump: bool, delta: float) -> void:
		position.x += direction * 300.0 * delta

	func capture_state() -> Array:
		return [position]

	func restore_state(state: Array) -> void:
		position = state[0]


func _ready() -> void:
	net = get_node("/root/NetworkManager")
	add_child(load("res://ui/screens/lobby.tscn").instantiate())
	if "--role=client" in OS.get_cmdline_user_args():
		_run_client()
		return
	var failure := _simulated_checks()
	if failure.is_empty():
		failure = await _network_check()
	if _client_pid:
		OS.kill(_client_pid)
	net.leave_game()
	if failure.is_empty():
		print("PREDICT_OK")
		get_tree().quit(0)
	else:
		push_error(failure)
		print("PREDICT_FAIL: ", failure)
		get_tree().quit(1)


# --- part 1: simulated latency ---------------------------------------------------

func _simulated_checks() -> String:
	var calm := _simulate(-1)
	print("simulated 100 ms each way, 10%% input loss: moved %d tick(s) after the key, %d corrections" % [calm.response, calm.corrections])
	print("  without prediction the square would move about %d ms after the key" % int((2 * LATENCY_TICKS + 3) * TICK * 1000))
	if calm.response != 0:
		return "the predicted square did not move on the tick the key went down"
	if calm.corrections != 0:
		return "the host agreed but the client corrected %d times" % calm.corrections
	if not is_equal_approx(calm.client_x, calm.host_x):
		return "client ended at %.2f, host at %.2f" % [calm.client_x, calm.host_x]

	var shoved := _simulate(70)
	print("  host knockback of 50 px: %d correction(s), largest %.1f px; client %.2f, host %.2f" % [shoved.corrections, shoved.largest, shoved.client_x, shoved.host_x])
	if shoved.corrections != 1:
		return "a single knockback should cause exactly one correction, saw %d" % shoved.corrections
	if not is_equal_approx(shoved.client_x, shoved.host_x):
		return "after the knockback the client ended at %.2f, host at %.2f" % [shoved.client_x, shoved.host_x]
	return ""


## Runs 240 ticks. The owner holds right on ticks 10-59 and left on 80-99.
## knockback_tick >= 0: the host pushes the square 50 px on that tick.
func _simulate(knockback_tick: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var owner := FakePlayer.new()
	owner.peer_id = OWNER_ID
	var sync := NetSync.new()
	owner.add_child(sync)
	add_child(owner)
	sync.set_physics_process(false)
	sync.set_process(false)
	sync._is_host = false
	sync._is_owner = true
	var host := FakePlayer.new()

	# NetworkManager's queue, as if a match were running with this player in it.
	net.in_match = true
	net.players = {OWNER_ID: {"name": "Owner", "ready": true}}
	var to_host: Dictionary = {}  # tick -> batch
	var to_client: Dictionary = {}  # tick -> net_state
	var recent: Array = []
	var response := -1
	var host_acked := 0
	for t in range(240):
		if to_client.has(t):
			sync.net_state = to_client[t]
		# Owner tick.
		var direction := 1.0 if t >= 10 and t < 60 else (-1.0 if t >= 80 and t < 100 else 0.0)
		owner.scripted = [direction, false]
		var before := owner.position.x
		sync._physics_process(TICK)
		if t == 10:
			response = 0 if owner.position.x != before else 1
		recent.append([t + 1, direction, false])  # NetSync numbers ticks from 1
		if recent.size() > net.INPUT_REDUNDANCY:
			recent.pop_front()
		if rng.randf() >= 0.10:
			to_host[t + LATENCY_TICKS] = recent.duplicate(true)
		# Host tick.
		if to_host.has(t):
			net._queue_inputs(OWNER_ID, to_host[t])
		for input: Dictionary in net.take_inputs(OWNER_ID):
			host.step(input.direction, input.jump, TICK)
			host_acked = input.seq
		if t == knockback_tick:
			host.position.x += 50.0
		to_client[t + LATENCY_TICKS] = [host.position, t * TICK, host.capture_state(), host_acked]
	var result := {
		"response": response,
		"corrections": sync.corrections,
		"largest": sync.largest_correction,
		"client_x": owner.position.x,
		"host_x": host.position.x,
	}
	net.in_match = false
	net.players = {}
	net._clear_inputs()
	owner.queue_free()
	host.free()
	return result


# --- part 2: the real thing, host and client ------------------------------------

func _network_check() -> String:
	if net.host_game("Host", PORT) != OK:
		return "could not host on port %d" % PORT
	net.set_ready(true)
	_client_pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), SCENE, "--", "--role=client"])
	if not await _wait(func() -> bool: return net.can_start()):
		return "the client never joined and readied"
	net.start_match()
	if not await _wait(func() -> bool: return not _report.is_empty()):
		return "the client never reported"
	var client_id: int = net.players.keys().filter(func(id: int) -> bool: return id != 1)[0]
	var square: Node2D = get_tree().root.get_node("GameScreen/TestLevel/Players/%d" % client_id)
	var response: int = _report[0]
	var corrections: int = _report[1]
	var largest: float = _report[2]
	var client_pos: Vector2 = _report[3]
	var peak_rise: float = _report[4]
	print("real client at 60 fps: moved %d frame(s) after the key, jumped %.0f px, %d corrections (largest %.1f px)" % [response, peak_rise, corrections, largest])
	print("  client ended at %s, host has %s" % [client_pos, square.position])
	if response > 1:
		return "the client's own square took %d frames to answer the key" % response
	if peak_rise < 50.0:
		return "the predicted jump barely left the floor (%.0f px)" % peak_rise
	# The host replays the client's own inputs in order, so with no packet loss
	# it must agree with every prediction, jump and landing included.
	if corrections != 0:
		return "the host disagreed with the prediction %d times (largest %.1f px)" % [corrections, largest]
	if client_pos.distance_to(square.position) > 0.5:
		return "client and host disagree after stopping"

	# The host moves the square on its own; the client must take the host's word.
	square.position.x -= 120.0
	await _seconds(0.5)
	_request_shove_report.rpc_id(client_id)
	if not await _wait(func() -> bool: return not _shove_report.is_empty()):
		return "the client never reported after the shove"
	var after: Vector2 = _shove_report[1]
	print("  host shoved the square 120 px: client at %s, host %s, corrections %d -> %d" % [after, square.position, corrections, _shove_report[0]])
	if _shove_report[0] != corrections + 1:
		return "one shove should cause one correction, saw %d" % (_shove_report[0] - corrections)
	if after.distance_to(square.position) > 0.5:
		return "after the shove the client is at %s but the host has %s" % [after, square.position]
	return ""


func _run_client() -> void:
	Engine.max_fps = 60  # draw like a 60 Hz screen
	net.connection_succeeded.connect(func() -> void: net.set_ready(true))
	net.match_started.connect(func(_seed: int) -> void: _drive_own_square())
	net.server_closed.connect(func() -> void: get_tree().quit(0))
	if net.join_game("Client", "127.0.0.1", PORT) != OK:
		get_tree().quit(1)


func _own_square() -> Node2D:
	return get_tree().root.get_node_or_null(
			"GameScreen/TestLevel/Players/%d" % multiplayer.get_unique_id())


func _drive_own_square() -> void:
	while _own_square() == null:
		await get_tree().process_frame
	var square := _own_square()
	var sync: Node = square.get_node("NetSync")
	await _seconds(0.6)  # land on the floor first
	var floor_y := square.position.y
	var start_x := square.position.x
	Input.action_press("ui_right")
	# Count drawn frames until the square moves: what the player sees.
	var response := 0
	while square.position.x == start_x and response < 30:
		await get_tree().process_frame
		response += 1
	await _seconds(0.2)
	Input.action_press("ui_accept")
	var peak_rise := 0.0
	var until := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		peak_rise = maxf(peak_rise, floor_y - square.position.y)
		if Time.get_ticks_msec() > until - 300:
			Input.action_release("ui_accept")
	Input.action_release("ui_right")
	await _seconds(0.8)  # land and let the host's last word arrive
	_send_report.rpc_id(1, [response, sync.corrections, sync.largest_correction,
			square.position, peak_rise])


@rpc("any_peer", "call_remote", "reliable")
func _send_report(report: Array) -> void:
	_report = report


@rpc("authority", "call_remote", "reliable")
func _request_shove_report() -> void:
	var sync: Node = _own_square().get_node("NetSync")
	_send_shove_report.rpc_id(1, [sync.corrections, _own_square().position])


@rpc("any_peer", "call_remote", "reliable")
func _send_shove_report(report: Array) -> void:
	_shove_report = report


func _wait(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await get_tree().process_frame
	return condition.call()


func _seconds(duration: float) -> void:
	await get_tree().create_timer(duration).timeout
