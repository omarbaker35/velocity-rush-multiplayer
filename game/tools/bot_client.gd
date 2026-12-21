extends Node
## Headless bot client for end-to-end multiplayer tests. Goes through the REAL stack:
## backend guest auth → matchmaking (create or join by code) → signed ticket → ENet join to the
## authoritative game server → lobby ready/start → race driven by BotDriver → server results.
##   godot --headless --path game -- --bot-client --backend=http://127.0.0.1:8080 \
##       --bot-role=host|join --code-file=/tmp/code.txt [--bot-character=bolt] [--bot-level=shores_1] [--players=2]
##       [--drop-after=SEC]   simulate a network drop SEC seconds into the race (tests reconnection)
##   LAN mode (no backend): add --lan [--port=17777]. The host bot presses HOST GAME (spawns the LAN
##   room server as a child process) and writes the room code to --code-file; the join bot joins
##   127.0.0.1 with that code. --leave-after-results makes the host leave so the joiner must observe
##   the session ending.
## Prints one JSON line prefixed "BOT_RESULT " and exits 0 on success, 1 on failure/timeout.

const TIMEOUT_SEC := 240.0

var role := "host"
var code_file := ""
var players := 2
var _done := false
var _dropped := false

func _ready() -> void:
	role = str(GameConfig.get_arg("bot-role", "host"))
	code_file = str(GameConfig.get_arg("code-file", ""))
	players = int(GameConfig.get_arg("players", "2"))
	GameState.character_id = StringName(str(GameConfig.get_arg("bot-character", "bolt")))
	var level := str(GameConfig.get_arg("bot-level", "shores_1"))
	get_tree().create_timer(TIMEOUT_SEC).timeout.connect(func() -> void: _finish(false, {"error": "timeout"}))
	if GameConfig.has_flag("lan"):
		_start_lan(level)
		return
	Api.refresh_token = ""  # always a fresh guest; never reuse a developer session
	var auth: Dictionary = await Api.guest()
	if not auth.ok:
		return _finish(false, {"error": "guest auth failed: %s" % auth.error})
	_log("signed in as %s" % Api.display_name())
	var mm: Dictionary
	if role == "host":
		mm = await Api.post_json("/v1/matchmaking/rooms", {"levelId": level, "maxPlayers": players, "isPrivate": true})
		if mm.ok:
			var f := FileAccess.open(code_file, FileAccess.WRITE)
			f.store_string(str(mm.data.code))
			f.close()
	else:
		var code := ""
		for i in 120:
			if FileAccess.file_exists(code_file):
				code = FileAccess.get_file_as_string(code_file).strip_edges()
				if code != "":
					break
			await get_tree().create_timer(0.25).timeout
		mm = await Api.post_json("/v1/matchmaking/join", {"code": code})
	if not mm.ok:
		return _finish(false, {"error": "matchmaking failed: %s" % mm.error})
	_log("room %s on %s:%d" % [mm.data.code, mm.data.host, int(mm.data.port)])
	Net.join(str(mm.data.host), int(mm.data.port), str(mm.data.ticket), GameState.character_id)
	_wire_client(Api.display_name())

func _start_lan(level: String) -> void:
	var port := int(GameConfig.get_arg("port", str(Protocol.DEFAULT_PORT)))
	var nm := "Bot-" + role
	if Net.client == null:
		Net.client = MatchClient.new()
		Net.add_child(Net.client)
	if role == "host":
		var code: String = await Net.host_lan(port, StringName(level), GameState.character_id, nm)
		if code.is_empty():
			return _finish(false, {"error": "could not host LAN room"})
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(code)
		f.close()
		_log("hosting LAN room %s on udp/%d (server pid %d)" % [code, port, Net.local_server_pid])
	else:
		var code := ""
		for i in 120:
			if FileAccess.file_exists(code_file):
				code = FileAccess.get_file_as_string(code_file).strip_edges()
				if code != "":
					break
			await get_tree().create_timer(0.25).timeout
		var wrong := str(GameConfig.get_arg("try-wrong-code", ""))
		if wrong != "":
			_log("trying wrong code first (must be rejected)")
			Net.join_lan("127.0.0.1", port, wrong, GameState.character_id, nm)
			var reason: String = await Net.client.rejected
			_log("rejected as expected: %s" % reason)
			_wrong_code_rejected = true
			await get_tree().create_timer(0.5).timeout
		_log("joining LAN room %s" % code)
		Net.join_lan("127.0.0.1", port, code, GameState.character_id, nm, 5)
	_wire_client(nm)

var _wrong_code_rejected := false
var _results: Dictionary = {}

func _wire_client(seed_name: String) -> void:
	var c := Net.client
	c.input_driver = Drivers.BotDriver.new(1.0, hash(seed_name))
	c.rejected.connect(func(r: String) -> void: _finish(false, {"error": "rejected: " + r}))
	c.connection_lost.connect(func(r: String) -> void:
		if not _results.is_empty() and GameConfig.has_flag("lan"):
			# LAN joiner after results: the host leaving must end the session with a clear reason.
			_results["sessionEnded"] = r
			_finish(true, _results)
		else:
			_finish(false, {"error": "connection lost: " + r}))
	c.race_started.connect(_on_race_started)
	c.results_received.connect(_on_results)
	c.lobby_changed.connect(_on_lobby)

func _on_lobby(lobby: Dictionary) -> void:
	var me := Net.client.my_entry()
	if me.is_empty() or str(lobby.get("state", "")) != "lobby":
		return
	if not me.get("ready", false):
		Net.client.set_ready(true)
	var list: Array = lobby.get("players", [])
	var ids := {}
	for p in list:
		if ids.has(p.get("user")):
			return _finish(false, {"error": "duplicate player in lobby: %s" % p.get("user")})
		ids[p.get("user")] = true
	if Net.client.is_host() and list.size() >= players and list.all(func(p: Dictionary) -> bool: return p.get("ready", false)):
		_log("everyone ready, starting")
		Net.client.request_start()

func _on_race_started() -> void:
	_log("race started")
	var drop := float(GameConfig.get_arg("drop-after", "0"))
	# A reconnect re-emits race_started (the client resyncs); drop only once.
	if drop > 0.0 and not _dropped:
		_dropped = true
		await get_tree().create_timer(drop).timeout
		if not _done and Net.client.racing:
			_log("simulating network drop (corrections so far: %d)" % Net.client.corrections())
			_track_corrections()
			# Close the ENet link and deliver the same event a real outage produces.
			Net.multiplayer.multiplayer_peer.close()
			Net._on_server_disconnected()

## Logs the correction counter once a second after a drop, to show prediction reconverging.
func _track_corrections() -> void:
	for i in 12:
		await get_tree().create_timer(1.0).timeout
		if _done:
			return
		_log("t+%ds corrections=%d state=%s" % [i + 1, Net.client.corrections(), Net.state])

func _on_results(results: Dictionary) -> void:
	var mine := {}
	for p in results.get("players", []):
		if int(p.get("peer", 0)) == Net.client.my_id:
			mine = p
	if GameConfig.has_flag("lan"):
		_results = {"role": role, "lan": true, "players": (results.get("players", []) as Array).size(),
			"placement": mine.get("placement", 0), "finished": mine.get("finished", false), "timeMs": mine.get("timeMs", 0),
			"rings": mine.get("rings", 0), "corrections": Net.client.corrections(), "wrongCodeRejected": _wrong_code_rejected,
			"remotesSeen": Net.client.remote.size() if Net.client.level else -1}
		if role == "host":
			_log("results in; leaving the room (ends the session for everyone)")
			return _finish(true, _results)
		# The joiner waits for the host to end the session (checked by connection_lost above).
		get_tree().create_timer(15.0).timeout.connect(func() -> void: _finish(false, {"error": "session never ended after host left"}))
		return
	_finish(true, {"role": role, "name": Api.display_name(), "userId": str(Api.user.get("id", "")),
		"verified": results.get("verified", false), "placement": mine.get("placement", 0),
		"finished": mine.get("finished", false), "timeMs": mine.get("timeMs", 0), "rings": mine.get("rings", 0),
		"score": mine.get("score", 0), "rewards": results.get("rewards", {}).get(str(Api.user.get("id", "")), {}),
		"corrections": Net.client.corrections(), "dropped": _dropped})

func _finish(ok: bool, data: Dictionary) -> void:
	if _done:
		return
	_done = true
	data["ok"] = ok
	print("BOT_RESULT " + JSON.stringify(data))
	await Net.leave()
	get_tree().quit(0 if ok else 1)

func _log(msg: String) -> void:
	print("[bot %s] %s" % [role, msg])
