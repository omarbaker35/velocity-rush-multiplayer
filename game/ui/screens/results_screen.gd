extends ScreenBase
## Post-race results: winner banner, grade, standings table, rewards and progression.
## Solo runs are also submitted to the backend (validated server-side) when the player is signed in.

var _r: Dictionary
@onready var _rewards_box: VBoxContainer = %RewardsBox
@onready var _submit_label: Label = %SubmitLabel

func _ready() -> void:
	# Layout: res://ui/scenes/results.tscn (banner, grade + stats, standings table, rewards, buttons).
	# The standings rows, reward lines and button set depend on the race and are filled in here.
	_r = GameState.last_results
	var info := Registry.level(StringName(str(_r.get("levelId", "shores_1"))))
	var local: Dictionary = _r.get("local", {})
	var online: bool = _r.get("mode", "solo") == "online"
	var finished := bool(local.get("finished", false))
	Audio.play_music(&"results")
	Audio.sfx(&"victory" if finished and int(local.get("placement", 9)) == 1 else (&"finish" if finished else &"defeat"))

	var players: Array = _r.get("players", [])
	var winner: Dictionary = players[0] if not players.is_empty() else {}
	var title := "RESULTS"
	if players.size() > 1 and winner.get("finished", false):
		title = "YOU WIN!" if winner.get("isLocal", false) else "%s WINS!" % str(winner.get("name", "")).to_upper()
	elif not finished:
		title = "GAME OVER" if _r.get("gameOver", false) else "DID NOT FINISH"
	else:
		title = "STAGE CLEAR!"
	%ResultTitle.text = title
	%ResultSubtitle.text = "%s — %s" % [info.display_name, info.subtitle]

	var grade := Scoring.grade(int(local.get("timeMs", 0)), info.par_time_sec, finished)
	var g: Label = %Grade
	g.text = grade
	g.label_settings = Palette.label(140, _grade_color(grade), true, 18)
	g.pivot_offset = Vector2(170, 90)
	g.scale = Vector2(0.2, 0.2)
	create_tween().tween_property(g, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	%TimeValue.text = Scoring.format_time(int(local.get("timeMs", 0)))
	%RingsValue.text = UiKit.num(local.get("rings", 0))
	%EnemiesValue.text = str(local.get("enemies", 0))
	%PlaceValue.text = "%d / %d" % [int(local.get("placement", 1)), players.size()]
	%ScoreValue.text = UiKit.num(local.get("score", 0))

	_fill_standings(players)
	_fill_rewards(finished)
	_submit_label.text = ""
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

	var replay: RingButton = %ReplayButton
	var nb: RingButton = %NextButton
	var menu: RingButton = %MenuButton
	if online:
		replay.text = "BACK TO LOBBY"
		replay.custom_minimum_size.x = 300.0
		replay.pressed.connect(func() -> void: Router.goto(&"lobby", {"resume": true}, false))
		nb.queue_free()
	else:
		replay.pressed.connect(func() -> void: Router.goto(&"game", {"mode": "solo", "level": info.id}, false))
		var next := _next_level(info)
		if next and GameState.is_unlocked(next):
			nb.pressed.connect(func() -> void:
				GameState.level_id = next.id
				GameState.save_progress()
				Router.goto(&"game", {"mode": "solo", "level": next.id}, false))
		else:
			nb.queue_free()
	menu.pressed.connect(func() -> void:
		if online:
			Net.leave()
		Router.goto(&"main_menu", {}, false))
	focus_first(replay)
	if not online:
		_submit_solo(info, local)

## Standings grid: the six header labels live in the scene; one row of six labels per racer follows.
func _fill_standings(players: Array) -> void:
	var grid: GridContainer = %Standings
	while grid.get_child_count() > 6:
		var extra := grid.get_child(grid.get_child_count() - 1)
		grid.remove_child(extra)
		extra.queue_free()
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

func _fill_rewards(finished: bool) -> void:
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

func on_back() -> void:
	Router.goto(&"main_menu", {}, false)

func _reward(text: String) -> void:
	var r := UiKit.hbox(8)
	var e := RingEmblem.new()
	e.custom_minimum_size = Vector2(24, 24)
	r.add_child(e)
	r.add_child(UiKit.label(text, 18, Palette.GOLD_LIGHT))
	_rewards_box.add_child(r)
	_rewards_box.move_child(r, _submit_label.get_index()) # keep the status line last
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
