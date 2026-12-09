extends Node
## Interpolation test, in two parts.
##
## 1. SnapshotBuffer against a simulated network (latency, jitter, loss, packets
##    out of order), compared with drawing the newest snapshot as it arrives.
## 2. The real wiring: a host and a client process. The host holds right on
##    its own square; the client records that square every frame at 60 fps
##    and reports back. (The client's own square is predicted, not
##    interpolated: see prediction_test.)
##
## Run: godot --headless --path . multiplayer/godot/interpolation_test.tscn

const SnapshotBuffer := preload("res://multiplayer/src/snapshot_buffer.gd")
const PORT := 7792
const SCENE := "res://multiplayer/godot/interpolation_test.tscn"
const SPEED := 300.0  # PlaceholderPlayer.SPEED
const TICK := 1.0 / 60.0

var net: Node
var _client_pid := 0
var _report: Array = []


func _ready() -> void:
	net = get_node("/root/NetworkManager")
	add_child(load("res://ui/screens/lobby.tscn").instantiate())
	if "--role=client" in OS.get_cmdline_user_args():
		_run_client()
		return
	var failure := _buffer_checks()
	if failure.is_empty():
		failure = await _network_check()
	if _client_pid:
		OS.kill(_client_pid)
	net.leave_game()
	if failure.is_empty():
		print("INTERP_OK")
		get_tree().quit(0)
	else:
		push_error(failure)
		print("INTERP_FAIL: ", failure)
		get_tree().quit(1)


# --- part 1: the buffer on a simulated network ----------------------------------

func _buffer_checks() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# The host moves right at SPEED and sends a snapshot every physics tick.
	# Each packet takes 20 ms plus up to 30 ms of jitter; 5% never arrive.
	var packets: Array = []  # [arrival_local_time, host_time, x]
	var clock_offset := 1000.0  # the two machines' clocks disagree
	for tick in range(int(3.0 / TICK)):
		var host_time := tick * TICK
		if rng.randf() < 0.05:
			continue
		var latency := 0.020 + rng.randf() * 0.030
		packets.append([host_time + clock_offset + latency, host_time, SPEED * host_time])
	packets.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])

	var buffer := SnapshotBuffer.new()
	var newest_host_time := -1.0
	var naive_x := 0.0
	var smooth: Array[float] = []
	var naive: Array[float] = []
	var next := 0
	# Draw at 60 fps, out of phase with the host's ticks.
	var frame_time := clock_offset + 0.37 * TICK
	while frame_time < clock_offset + 3.0:
		while next < packets.size() and packets[next][0] <= frame_time:
			var packet: Array = packets[next]
			buffer.push(packet[1], Vector2(packet[2], 0.0), packet[0])
			if packet[1] > newest_host_time:  # what the synchronizer does today
				newest_host_time = packet[1]
				naive_x = packet[2]
			next += 1
		smooth.append(buffer.sample(frame_time).x)
		naive.append(naive_x)
		frame_time += TICK

	# Skip the first half second while the buffer fills.
	var warmup := int(0.5 / TICK)
	var s := _steps(smooth, warmup)
	var n := _steps(naive, warmup)
	print("simulated network, step per frame should be %.1f px:" % (SPEED * TICK))
	print("  newest-snapshot: %d frozen frames, %d double steps, largest step %.1f px" % [n.frozen, n.doubled, n.largest])
	print("  interpolated:    %d frozen frames, %d double steps, largest step %.1f px" % [s.frozen, s.doubled, s.largest])
	if s.backward > 0:
		return "the interpolated square moved backwards %d times" % s.backward
	if s.frozen > 0 or s.doubled > 0:
		return "interpolation still stutters: %s" % s
	if n.frozen == 0:
		return "the simulated network is too kind to show any stutter"

	# A teleport snaps instead of sliding across the map.
	var jump := SnapshotBuffer.new()
	jump.delay = 0.0
	jump.push(0.0, Vector2(0, 0), 0.0)
	jump.push(TICK, Vector2(800, 0), TICK)
	if jump.sample(TICK * 0.5).x != 800.0:
		return "a teleport slid instead of snapping"
	# With no newer snapshot, hold the last position instead of guessing.
	if jump.sample(10.0).x != 800.0:
		return "the buffer did not hold its last position"
	return ""


## Steps between frames. Frozen: no movement. Doubled: 1.5x the normal step or more.
func _steps(xs: Array[float], from: int) -> Dictionary:
	var normal := SPEED * TICK
	var result := {"frozen": 0, "doubled": 0, "backward": 0, "largest": 0.0}
	for i in range(from + 1, xs.size()):
		var step := xs[i] - xs[i - 1]
		if step < -0.001:
			result.backward += 1
		elif step < 0.001:
			result.frozen += 1
		elif step >= normal * 1.5:
			result.doubled += 1
		result.largest = maxf(result.largest, step)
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
	await _seconds(0.5)
	Input.action_press("ui_right")
	await _seconds(0.8)
	Input.action_release("ui_right")
	if not await _wait(func() -> bool: return not _report.is_empty()):
		return "the client never reported"
	var host_x: float = get_tree().root.get_node("GameScreen/TestLevel/Players/1").position.x
	var frames: int = _report[0]
	var frozen: int = _report[1]
	var backward: int = _report[2]
	var final_x: float = _report[3]
	print("client watching the host square at 60 fps: %d moving frames, %d frozen, %d backwards; final x %.2f (host %.2f)" % [frames, frozen, backward, final_x, host_x])
	if frames < 20:
		return "the client square barely moved (%d frames)" % frames
	if backward > 0 or frozen > frames / 20:
		return "the client view stutters: %d frozen and %d backwards in %d frames" % [frozen, backward, frames]
	if absf(final_x - host_x) > 0.5:
		return "the client settled at %.2f but the host has %.2f" % [final_x, host_x]
	return ""


func _run_client() -> void:
	Engine.max_fps = 60  # draw like a 60 Hz screen
	net.connection_succeeded.connect(func() -> void: net.set_ready(true))
	net.match_started.connect(func(_seed: int) -> void: _record_host_square())
	net.server_closed.connect(func() -> void: get_tree().quit(0))
	if net.join_game("Client", "127.0.0.1", PORT) != OK:
		get_tree().quit(1)


func _record_host_square() -> void:
	var path := "GameScreen/TestLevel/Players/1"
	while get_tree().root.get_node_or_null(path) == null:
		await get_tree().process_frame
	var square: Node2D = get_tree().root.get_node(path)
	# The host starts moving 0.5 s after the match starts, for 0.8 s.
	var xs: Array[float] = []
	var until := Time.get_ticks_msec() + 1800
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		xs.append(square.position.x)
	await _seconds(0.3)
	# Count only between the first and last movement the client saw.
	var first := 1
	while first < xs.size() and xs[first] == xs[first - 1]:
		first += 1
	var last := xs.size() - 1
	while last > first and xs[last] == xs[last - 1]:
		last -= 1
	var frozen := 0
	var backward := 0
	for i in range(first + 1, last + 1):
		if xs[i] < xs[i - 1]:
			backward += 1
		elif xs[i] == xs[i - 1]:
			frozen += 1
	_send_report.rpc_id(1, [last - first, frozen, backward, square.position.x])


@rpc("any_peer", "call_remote", "reliable")
func _send_report(report: Array) -> void:
	_report = report


func _wait(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await get_tree().process_frame
	return condition.call()


func _seconds(duration: float) -> void:
	await get_tree().create_timer(duration).timeout
