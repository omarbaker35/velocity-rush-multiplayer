extends Node
## Dev tool: visits every screen and saves a PNG of each, for visual review / store screenshots.
##   godot --path game -- --screenshot-tour [--out=/abs/dir]
## Must run with a window (not --headless) so the renderer produces pixels.
## --live: additionally signs in as a fresh guest against the configured backend and captures the
## signed-in profile, the matchmaking view and a real room on a real game server.

const TOUR := [
	[&"boot", {}],
	[&"main_menu", {}],
	[&"character_select", {}],
	[&"level_select", {"mode": "browse"}],
	[&"settings", {}],
	[&"profile", {}],
	[&"lobby", {}],
	[&"ai_chat", {}],
	[&"game", {"mode": "solo", "level": &"shores_1"}],
	[&"game", {"mode": "solo", "level": &"abyss_1"}],
	[&"results", {}],
]

func _ready() -> void:
	var out := str(GameConfig.get_arg("out", OS.get_user_data_dir().path_join("screenshots")))
	DirAccess.make_dir_recursive_absolute(out)
	GameState.last_results = {"mode": "solo", "levelId": "shores_1", "grade": "A", "newBest": true, "unlocked": [],
		"local": {"name": "You", "characterId": "bolt", "placement": 1, "timeMs": 28450, "rings": 57, "score": 12450, "finished": true, "isLocal": true},
		"players": [
			{"name": "You", "characterId": "bolt", "placement": 1, "timeMs": 28450, "rings": 57, "score": 12450, "finished": true, "isLocal": true},
			{"name": "CPU Umbra", "characterId": "umbra", "placement": 2, "timeMs": 31020, "rings": 33, "score": 9100, "finished": true, "isLocal": false}]}
	var i := 0
	for step in TOUR:
		Router._busy = false
		Router.goto(step[0], step[1], false)
		var wait := 3.5 if step[0] == &"game" else 1.6
		await get_tree().create_timer(wait, true, false, true).timeout
		var img := get_viewport().get_texture().get_image()
		var path := out.path_join("%02d_%s.png" % [i, step[0]])
		img.save_png(path)
		print("saved ", path)
		i += 1
	if GameConfig.has_flag("live"):
		await _live_tour(out, i)
	get_tree().quit()

func _shot(out: String, i: int, name: String, wait: float = 1.6) -> void:
	await get_tree().create_timer(wait, true, false, true).timeout
	var path := out.path_join("%02d_%s.png" % [i, name])
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)

func _live_tour(out: String, i: int) -> void:
	Api.refresh_token = ""
	var auth: Dictionary = await Api.guest()
	if not auth.ok:
		push_error("live tour: guest sign-in failed: %s" % auth.error)
		return
	Router._busy = false
	Router.goto(&"profile", {}, false)
	await _shot(out, i, "profile_signed_in", 2.5)
	# Guest → account upgrade, then a refreshed (non-guest) session.
	var uname := "Tour_%d" % (Time.get_unix_time_from_system() as int % 1000000)
	var up: Dictionary = await Api.post_json("/v1/profile/upgrade", {"username": uname, "password": "tour-password-123"})
	if not up.ok:
		push_error("live tour: upgrade failed: %s" % up.error)
	await Api.refresh()
	print("live tour: upgraded=%s guest=%s name=%s" % [up.ok, Api.user.get("isGuest"), Api.display_name()])
	Router._busy = false
	Router.goto(&"lobby", {}, false)
	await _shot(out, i + 1, "lobby_matchmaking", 2.5)
	var lobby := Router.current
	if lobby and lobby.has_method("_matchmake"):
		lobby.call("_matchmake", "/v1/matchmaking/rooms", {"levelId": "abyss_1", "maxPlayers": 4, "isPrivate": false})
		await _shot(out, i + 2, "lobby_room", 4.0)
	await Net.leave()
