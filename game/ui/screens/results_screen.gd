extends ScreenBase
## Post-race results: winner banner, grade, standings table, rewards and progression.
## Solo runs are also submitted to the backend (validated server-side) when the player is signed in.

var _r: Dictionary
var _rewards_box: VBoxContainer
var _submit_label: Label

func _ready() -> void:
	_r = GameState.last_results
	var info := Registry.level(StringName(str(_r.get("levelId", "shores_1"))))
	var local: Dictionary = _r.get("local", {})
	var online: bool = _r.get("mode", "solo") == "online"
	var finished := bool(local.get("finished", false))
	Audio.play_music(&"results")
	Audio.sfx(&"victory" if finished and int(local.get("placement", 9)) == 1 else (&"finish" if finished else &"defeat"))

	var root := UiKit.vbox(14)
	content.add_child(root)
	var players: Array = _r.get("players", [])
	var winner: Dictionary = players[0] if not players.is_empty() else {}
	var title := "RESULTS"
	if players.size() > 1 and winner.get("finished", false):
		title = "YOU WIN!" if winner.get("isLocal", false) else "%s WINS!" % str(winner.get("name", "")).to_upper()
	elif not finished:
		title = "GAME OVER" if _r.get("gameOver", false) else "DID NOT FINISH"
	else:
		title = "STAGE CLEAR!"
	root.add_child(UiKit.header(title, "%s — %s" % [info.display_name, info.subtitle]))

	var row := UiKit.hbox(24)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)

	# Grade + personal summary
	var left := UiKit.panel(Palette.GOLD)
	left.custom_minimum_size.x = 380
	var lc := UiKit.vbox(8)
	left.add_child(lc)
	var grade := Scoring.grade(int(local.get("timeMs", 0)), info.par_time_sec, finished)
	var g := UiKit.label(grade, 140, _grade_color(grade), true, HORIZONTAL_ALIGNMENT_CENTER)
	g.label_settings = Palette.label(140, _grade_color(grade), true, 18)
	lc.add_child(g)
	g.pivot_offset = Vector2(170, 90)
	g.scale = Vector2(0.2, 0.2)
	create_tween().tween_property(g, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	lc.add_child(_stat("TIME", Scoring.format_time(int(local.get("timeMs", 0)))))
	lc.add_child(_stat("RINGS", UiKit.num(local.get("rings", 0))))
	lc.add_child(_stat("ENEMIES", str(local.get("enemies", 0))))
	lc.add_child(_stat("PLACE", "%d / %d" % [int(local.get("placement", 1)), players.size()]))
	lc.add_child(HSeparator.new())
	lc.add_child(_stat("FINAL SCORE", UiKit.num(local.get("score", 0)), Palette.GOLD, 30))
	row.add_child(left)

	# Standings + rewards
	var right := UiKit.vbox(12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var table := UiKit.panel(Palette.CYAN)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	table.add_child(grid)
	for h in ["#", "RACER", "TIME", "RINGS", "SCORE", ""]:
		grid.add_child(UiKit.label(h, 15, Palette.TEXT_DIM, true))
	for p in players:
		var col := Palette.GOLD if p.get("isLocal", false) else Palette.WHITE
		grid.add_child(UiKit.label(str(p.get("placement", "")), 20, col, true))
		var name_l := UiKit.label("%s (%s)" % [p.get("name", "?"), Registry.character(StringName(str(p.get("characterId", "bolt")))).display_name], 18, col)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_l)
		grid.add_child(UiKit.label(Scoring.format_time(int(p.get("timeMs", 0))) if p.get("finished", false) else "DNF", 18, col))
		grid.add_child(UiKit.label(UiKit.num(p.get("rings", 0)), 18, col))
		grid.add_child(UiKit.label(UiKit.num(p.get("score", 0)), 18, col))
		grid.add_child(UiKit.label("★" if int(p.get("placement", 0)) == 1 and p.get("finished", false) else "", 18, Palette.GOLD))
	right.add_child(table)

	var rewards := UiKit.panel(Palette.GOLD)
	_rewards_box = UiKit.vbox(6)
	rewards.add_child(_rewards_box)
	_rewards_box.add_child(UiKit.label("REWARDS", 18, Palette.TEXT_DIM, true))
	var progress: Dictionary = _r.get("progress", {})
	if progress.get("xp_gained", 0) > 0:
		_reward("+%d XP  ·  Level %d" % [progress["xp_gained"], GameState.player_level()])
	if progress.get("new_best_time", false):
		_reward("New personal best time!")
	if progress.get("new_best_score", false) and finished:
		_reward("New high score!")
	for u in progress.get("unlocked", []):
		_reward("Unlocked: %s" % u)
	var srv: Dictionary = _r.get("rewards", {})
	if srv.has("xp"):
		_reward("+%d XP (server)  ·  Rating %+d" % [int(srv.get("xp", 0)), int(srv.get("ratingDelta", 0))])
	for a in srv.get("achievements", []):
		_reward("Achievement: %s" % a)
	_submit_label = UiKit.label("", 15, Palette.TEXT_DIM)
	_rewards_box.add_child(_submit_label)
	if online:
		if str(Net.client.lobby.get("room", "")).begins_with("lan-") if Net.client else false:
			_submit_label.text = "LAN race — unranked. Back to the room in a few seconds…"
		else:
			_submit_label.text = "Result verified by the race server." if _r.get("verified", false) else "Race server could not reach the backend — result not recorded."
		# The server reopens the room a few seconds after the race; follow it so everyone can ready up.
		Events.lobby_updated.connect(func(lobby: Dictionary) -> void:
			if is_inside_tree() and not has_meta("leaving") and str(lobby.get("state", "")) == "lobby":
				set_meta("leaving", true)
				Router.goto(&"lobby", {"resume": true}, false))
	right.add_child(rewards)

	var buttons := UiKit.hbox(14)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(buttons)
	var first: Button
	if online:
		var lobby := RingButton.make("BACK TO LOBBY", Palette.GOLD, 300.0, 54.0)
		lobby.pressed.connect(func() -> void: Router.goto(&"lobby", {"resume": true}, false))
		buttons.add_child(lobby)
		first = lobby
	else:
		var replay := RingButton.make("REPLAY", Palette.GOLD, 240.0, 54.0)
		replay.pressed.connect(func() -> void: Router.goto(&"game", {"mode": "solo", "level": info.id}, false))
		buttons.add_child(replay)
		first = replay
		var next := _next_level(info)
		if next and GameState.is_unlocked(next):
			var nb := RingButton.make("NEXT LEVEL", Palette.CYAN, 260.0, 54.0)
			nb.pressed.connect(func() -> void:
				GameState.level_id = next.id
				GameState.save_progress()
				Router.goto(&"game", {"mode": "solo", "level": next.id}, false))
			buttons.add_child(nb)
	var menu := RingButton.make("MAIN MENU", Palette.BLUE, 260.0, 54.0)
	menu.pressed.connect(func() -> void:
		if online:
			Net.leave()
		Router.goto(&"main_menu", {}, false))
	buttons.add_child(menu)
	focus_first(first)
	if not online:
		_submit_solo(info, local)

func on_back() -> void:
	Router.goto(&"main_menu", {}, false)

func _stat(name: String, value: String, color := Palette.WHITE, size := 22) -> Control:
	var r := UiKit.hbox()
	r.add_child(UiKit.label(name, 16, Palette.TEXT_DIM, true))
	r.add_child(UiKit.spacer())
	r.add_child(UiKit.label(value, size, color, true))
	return r

func _reward(text: String) -> void:
	var r := UiKit.hbox(8)
	var e := RingEmblem.new()
	e.custom_minimum_size = Vector2(24, 24)
	r.add_child(e)
	r.add_child(UiKit.label(text, 18, Palette.GOLD_LIGHT))
	_rewards_box.add_child(r)
	UiKit.tween_in(r, 0.2 + 0.1 * _rewards_box.get_child_count(), Vector2(20, 0))

static func _grade_color(g: String) -> Color:
	match g:
		"S": return Palette.GOLD
		"A": return Palette.CYAN
		"B": return Palette.BLUE.lightened(0.3)
		"C": return Palette.WHITE
		_: return Palette.TEXT_DIM

func _next_level(info: LevelInfo) -> LevelInfo:
	for l in Registry.levels():
		if l.unlock_after == info.id:
			return l
	return null

## Solo runs are client-simulated, so the backend recomputes the score, applies plausibility checks
## (ring/enemy totals, minimum course time) and lists them on the separate "time attack" board.
func _submit_solo(info: LevelInfo, local: Dictionary) -> void:
	if not Api.is_logged_in():
		_submit_label.text = "Sign in from PROFILE to post your times to the leaderboards."
		return
	_submit_label.text = "Submitting run…"
	var res: Dictionary = await Api.post_json("/v1/runs", {
		"levelId": String(info.id), "characterId": String(GameState.character_id),
		"finished": bool(local.get("finished", false)), "timeMs": int(local.get("timeMs", 0)),
		"rings": int(local.get("rings", 0)), "enemies": int(local.get("enemies", 0)),
		"rivals": int(_r.get("rivals", 0)), "clientVersion": GameConfig.version,
	})
	if not is_inside_tree():
		return
	if res.ok:
		var d: Dictionary = res.data
		_submit_label.text = "Run recorded on the time-attack leaderboard (server score %s)." % UiKit.num(d.get("score", 0))
		for a in d.get("achievements", []):
			_reward("Achievement: %s" % a)
	else:
		_submit_label.text = "Run not submitted: %s" % res.error
