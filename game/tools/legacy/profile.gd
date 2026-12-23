extends ScreenBase
## Account & progression: sign in / register / guest, server profile stats, achievements and
## leaderboards (ranked = server-verified multiplayer, time attack = validated solo runs).

var _body: VBoxContainer
var _lb_table: GridContainer
var _lb_level: OptionButton
var _lb_kind: OptionButton
var _lb_status: Label

func _ready() -> void:
	var root := UiKit.vbox(16)
	content.add_child(root)
	var top := UiKit.hbox()
	top.add_child(UiKit.header("PROFILE", "Your racer card, achievements and the global leaderboards."))
	top.add_child(UiKit.spacer())
	top.add_child(back_button())
	root.add_child(top)
	_body = UiKit.vbox(14)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_body)
	Events.auth_changed.connect(func(_l: bool) -> void: _build())
	_build()

func _clear() -> void:
	for c in _body.get_children():
		c.queue_free()

func _build() -> void:
	_clear()
	if Api.is_logged_in():
		_build_profile()
	else:
		_build_auth()

# ------------------------------------------------------------------ signed out

func _build_auth() -> void:
	var row := UiKit.hbox(24)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var form := UiKit.panel(Palette.GOLD)
	form.custom_minimum_size.x = 520
	var col := UiKit.vbox(12)
	form.add_child(col)
	col.add_child(UiKit.label("SIGN IN OR CREATE AN ACCOUNT", 22, Palette.GOLD, true))
	var user := LineEdit.new()
	user.placeholder_text = "Username (3–20 letters, numbers, _)"
	user.max_length = 20
	col.add_child(user)
	var pass_edit := LineEdit.new()
	pass_edit.placeholder_text = "Password (min. 8 characters)"
	pass_edit.secret = true
	pass_edit.max_length = 128
	col.add_child(pass_edit)
	var status := UiKit.wrap_label("", 16, Palette.RED)
	col.add_child(status)
	var buttons := UiKit.hbox(10)
	col.add_child(buttons)
	var login := RingButton.make("SIGN IN", Palette.GOLD, 230.0, 52.0)
	var register := RingButton.make("CREATE ACCOUNT", Palette.CYAN, 250.0, 52.0)
	buttons.add_child(login)
	buttons.add_child(register)
	var guest := RingButton.make("PLAY AS GUEST", Palette.BLUE, 490.0, 52.0)
	col.add_child(guest)
	col.add_child(UiKit.wrap_label("Demo play needs no email. Guest works offline on this device; online leaderboards still need the servers.", 15, Palette.TEXT_DIM))
	var busy := func(on: bool) -> void:
		login.disabled = on
		register.disabled = on
		guest.disabled = on
	var validate := func() -> String:
		var u := user.text.strip_edges()
		if not RegEx.create_from_string("^[A-Za-z0-9_]{3,20}$").search(u):
			return "Username must be 3–20 characters: letters, numbers or _."
		if pass_edit.text.length() < 8:
			return "Password must be at least 8 characters."
		return ""
	login.pressed.connect(func() -> void:
		var err: String = validate.call()
		if not err.is_empty():
			status.text = err
			return
		busy.call(true)
		status.text = ""
		var res: Dictionary = await Api.login(user.text.strip_edges(), pass_edit.text)
		if not is_inside_tree(): return
		busy.call(false)
		if not res.ok:
			status.text = res.error
		else:
			Events.toast.emit("Welcome back, %s!" % Api.display_name(), &"success"))
	register.pressed.connect(func() -> void:
		var err: String = validate.call()
		if not err.is_empty():
			status.text = err
			return
		busy.call(true)
		status.text = ""
		var res: Dictionary = await Api.register(user.text.strip_edges(), pass_edit.text)
		if not is_inside_tree(): return
		busy.call(false)
		if not res.ok:
			status.text = res.error
		else:
			Events.toast.emit("Account created. Welcome, %s!" % Api.display_name(), &"success"))
	guest.pressed.connect(func() -> void:
		busy.call(true)
		var res: Dictionary = await Api.guest()
		if not is_inside_tree(): return
		busy.call(false)
		if not res.ok:
			status.text = res.error
		else:
			Events.toast.emit("Playing as %s" % Api.display_name(), &"success"))
	row.add_child(form)
	row.add_child(_local_card())
	focus_first(user)

func _local_card() -> Control:
	var p := UiKit.panel(Palette.CYAN)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := UiKit.vbox(10)
	p.add_child(col)
	col.add_child(UiKit.label("THIS DEVICE", 22, Palette.CYAN, true))
	col.add_child(_kv("Racer level", str(GameState.player_level())))
	col.add_child(_kv("XP", str(GameState.xp)))
	col.add_child(_kv("Races", str(GameState.races)))
	col.add_child(_kv("Wins", str(GameState.wins)))
	col.add_child(_kv("Rings collected", str(GameState.total_rings)))
	col.add_child(_kv("Stages cleared", "%d / %d" % [GameState.cleared.size(), Registry.levels().size()]))
	for l in Registry.levels():
		var key := String(l.id)
		if GameState.best_time_ms.has(key):
			col.add_child(_kv("%s %s best" % [l.display_name, l.subtitle], Scoring.format_time(int(GameState.best_time_ms[key]))))
	return p

func _kv(k: String, v: String, vc := Palette.WHITE) -> Control:
	var r := UiKit.hbox()
	r.add_child(UiKit.label(k, 18, Palette.TEXT_DIM))
	r.add_child(UiKit.spacer())
	r.add_child(UiKit.label(v, 20, vc, true))
	return r

# ------------------------------------------------------------------ signed in

func _build_profile() -> void:
	var head := UiKit.hbox(16)
	_body.add_child(head)
	var name_l := UiKit.label(Api.display_name().to_upper(), 34, Palette.GOLD, true)
	head.add_child(name_l)
	if Api.user.get("isGuest", false):
		head.add_child(UiKit.label("GUEST", 16, Palette.TEXT_DIM, true))
	head.add_child(UiKit.spacer())
	var upgrade_box := VBoxContainer.new()
	if Api.user.get("isGuest", false):
		var save := UiKit.small_button("SAVE ACCOUNT")
		save.pressed.connect(func() -> void: upgrade_box.visible = not upgrade_box.visible)
		head.add_child(save)
	var out := UiKit.small_button("SIGN OUT")
	out.pressed.connect(func() -> void: await Api.logout())
	head.add_child(out)
	if Api.user.get("isGuest", false):
		upgrade_box.visible = false
		_body.add_child(upgrade_box)
		_build_upgrade(upgrade_box)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(tabs)
	var stats := UiKit.vbox(10)
	stats.name = "Stats"
	tabs.add_child(stats)
	var ach := UiKit.vbox(8)
	ach.name = "Achievements"
	tabs.add_child(ach)
	var lb := UiKit.vbox(10)
	lb.name = "Leaderboards"
	tabs.add_child(lb)
	tabs.set_tab_title(0, "STATS")
	tabs.set_tab_title(1, "ACHIEVEMENTS")
	tabs.set_tab_title(2, "LEADERBOARDS")
	_load_stats(stats)
	_load_achievements(ach)
	_build_leaderboard(lb)
	focus_first(tabs.get_tab_bar())

## Guest → permanent account: keeps all stats, rating and achievements under a chosen username.
func _build_upgrade(box: VBoxContainer) -> void:
	var panel := UiKit.panel(Palette.CYAN)
	box.add_child(panel)
	var col := UiKit.vbox(10)
	panel.add_child(col)
	col.add_child(UiKit.label("SAVE YOUR PROGRESS", 20, Palette.CYAN, true))
	col.add_child(UiKit.wrap_label("Pick a username and password to keep this racer's stats, rating and achievements and sign in on any device.", 15, Palette.TEXT_DIM))
	var row := UiKit.hbox(10)
	col.add_child(row)
	var user := LineEdit.new()
	user.placeholder_text = "Username"
	user.max_length = 20
	user.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pw := LineEdit.new()
	pw.placeholder_text = "Password (min. 8)"
	pw.secret = true
	pw.max_length = 128
	pw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var go := RingButton.make("CREATE ACCOUNT", Palette.CYAN, 260.0, 48.0)
	row.add_child(user)
	row.add_child(pw)
	row.add_child(go)
	var status := UiKit.wrap_label("", 15, Palette.RED)
	col.add_child(status)
	go.pressed.connect(func() -> void:
		var u := user.text.strip_edges()
		if not RegEx.create_from_string("^[A-Za-z0-9_]{3,20}$").search(u):
			status.text = "Username must be 3–20 characters: letters, numbers or _."
			Audio.sfx(&"ui_denied")
			return
		if pw.text.length() < 8:
			status.text = "Password must be at least 8 characters."
			Audio.sfx(&"ui_denied")
			return
		go.disabled = true
		status.text = ""
		var res: Dictionary = await Api.post_json("/v1/profile/upgrade", {"username": u, "password": pw.text})
		if not is_instance_valid(go):
			return
		go.disabled = false
		if not res.ok:
			status.text = str(res.error)
			Audio.sfx(&"ui_denied")
			return
		# New tokens carry guest=false; refresh re-saves the session and rebuilds this screen.
		Audio.sfx(&"ui_select")
		await Api.refresh()
		Events.toast.emit("Account saved. Welcome, %s!" % Api.display_name(), &"success"))

func _load_stats(box: VBoxContainer) -> void:
	var loading := UiKit.label("Loading profile…", 18, Palette.TEXT_DIM)
	box.add_child(loading)
	var res: Dictionary = await Api.get_json("/v1/profile/me")
	if not is_instance_valid(box):
		return
	loading.queue_free()
	if not res.ok:
		box.add_child(UiKit.label("Couldn't load profile: %s" % res.error, 18, Palette.RED))
		return
	var s: Dictionary = res.data.get("stats", {})
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 60)
	box.add_child(grid)
	for pair in [["Level", s.get("level", 1)], ["XP", s.get("xp", 0)], ["Rating", s.get("rating", 1000)], ["Races", s.get("races", 0)],
			["Wins", s.get("wins", 0)], ["Rings collected", s.get("totalRings", 0)], ["Best score", s.get("bestScore", 0)], ["Member since", str(res.data.get("createdAt", "")).substr(0, 10)]]:
		grid.add_child(_kv(str(pair[0]), UiKit.num(pair[1])))
	var xp := int(s.get("xp", 0))
	var lvl := int(s.get("level", 1))
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 1.0
	var cur := 120.0 * (lvl - 1) * (lvl - 1)
	var nxt := 120.0 * lvl * lvl
	bar.value = clampf((xp - cur) / maxf(nxt - cur, 1.0), 0.0, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(500, 16)
	bar.add_theme_stylebox_override("background", UiTheme.box(Palette.NAVY_DEEP, Color(Palette.GOLD, 0.4), 1, 6))
	bar.add_theme_stylebox_override("fill", UiTheme.box(Palette.GOLD, Color.TRANSPARENT, 0, 6))
	box.add_child(UiKit.label("Progress to level %d" % (lvl + 1), 16, Palette.TEXT_DIM))
	box.add_child(bar)

func _load_achievements(box: VBoxContainer) -> void:
	var res: Dictionary = await Api.get_json("/v1/achievements")
	if not is_instance_valid(box):
		return
	if not res.ok:
		box.add_child(UiKit.label("Couldn't load achievements: %s" % res.error, 18, Palette.RED))
		return
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var list := UiKit.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for a in res.data.get("achievements", []):
		var r := UiKit.hbox(12)
		var e := RingEmblem.new()
		e.custom_minimum_size = Vector2(34, 34)
		var unlocked: bool = a.get("unlockedAt") != null
		e.modulate = Color.WHITE if unlocked else Color(1, 1, 1, 0.2)
		e.selected = false
		r.add_child(e)
		var c := UiKit.vbox(0)
		c.add_child(UiKit.label(str(a.get("name", "")), 20, Palette.GOLD if unlocked else Palette.TEXT_DIM, true))
		c.add_child(UiKit.label(str(a.get("description", "")), 16, Palette.WHITE if unlocked else Palette.TEXT_DIM))
		r.add_child(c)
		list.add_child(r)

func _build_leaderboard(box: VBoxContainer) -> void:
	var controls := UiKit.hbox(12)
	box.add_child(controls)
	_lb_level = OptionButton.new()
	for l in Registry.levels():
		_lb_level.add_item("%s %s" % [l.display_name, l.subtitle])
	controls.add_child(_lb_level)
	_lb_kind = OptionButton.new()
	_lb_kind.add_item("Ranked (server-verified races)")
	_lb_kind.add_item("Time attack (validated solo runs)")
	controls.add_child(_lb_kind)
	var refresh := UiKit.small_button("REFRESH")
	controls.add_child(refresh)
	_lb_status = UiKit.label("", 16, Palette.TEXT_DIM)
	box.add_child(_lb_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_lb_table = GridContainer.new()
	_lb_table.columns = 5
	_lb_table.add_theme_constant_override("h_separation", 40)
	_lb_table.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_lb_table)
	_lb_level.item_selected.connect(func(_i: int) -> void: _load_leaderboard())
	_lb_kind.item_selected.connect(func(_i: int) -> void: _load_leaderboard())
	refresh.pressed.connect(_load_leaderboard)
	_load_leaderboard()

func _load_leaderboard() -> void:
	for c in _lb_table.get_children():
		c.queue_free()
	var level: LevelInfo = Registry.levels()[_lb_level.selected]
	var kind := "ranked" if _lb_kind.selected == 0 else "time_attack"
	_lb_status.text = "Loading…"
	var res: Dictionary = await Api.get_json("/v1/leaderboards/%s?type=%s&limit=50" % [level.id, kind], false)
	if not is_instance_valid(_lb_table):
		return
	if not res.ok:
		_lb_status.text = "Couldn't load leaderboard: %s" % res.error
		return
	var entries: Array = res.data.get("entries", [])
	_lb_status.text = "No times yet — be the first!" if entries.is_empty() else "%d racers" % entries.size()
	for h in ["#", "RACER", "CHARACTER", "TIME", "SCORE"]:
		_lb_table.add_child(UiKit.label(h, 15, Palette.TEXT_DIM, true))
	var me := str(Api.user.get("id", ""))
	for e in entries:
		var col := Palette.GOLD if str(e.get("userId", "")) == me else Palette.WHITE
		_lb_table.add_child(UiKit.label(UiKit.num(e.get("rank", 0)), 18, col, true))
		_lb_table.add_child(UiKit.label(str(e.get("displayName", "")), 18, col))
		_lb_table.add_child(UiKit.label(Registry.character(StringName(str(e.get("characterId", "bolt")))).display_name, 18, col))
		_lb_table.add_child(UiKit.label(Scoring.format_time(int(e.get("timeMs", 0))), 18, col))
		_lb_table.add_child(UiKit.label(UiKit.num(e.get("score", 0)), 18, col))
