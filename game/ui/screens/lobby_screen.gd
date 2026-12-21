extends ScreenBase
## Multiplayer lobby.
## LAN view (default, no account or backend needed): HOST GAME starts a room server owned by this
## window; JOIN GAME connects another window/computer by address + room code; FIND ROOMS discovers
## rooms on the local network. Every player runs their own game window (own camera, HUD, input).
## Online view: quick match, create room (public/private, level, size), join by code, browse
## public rooms through the backend. Room view (after connecting to the allocated game server): player slots with
## character, ready state, host crown and ping; character / ready toggles; host start & level pick.

var _body: VBoxContainer
var _status: Label
var _slots: VBoxContainer
var _ready_btn: RingButton
var _start_btn: RingButton
var _level_opt: OptionButton
var _code_label: Label
var _char_buttons: Dictionary = {}
var _rooms_list: VBoxContainer
var _in_room := false
var _busy := false
var _mode := "lan"                 # lan | online
var _autojoin: Dictionary = {}     # from --lan-join (second window opened by the host)
var _autohost: Dictionary = {}     # from --lan-host
var _lan_info: Label

func setup(params: Dictionary) -> void:
	_in_room = bool(params.get("resume", false))
	_autojoin = params.get("autojoin", {})
	_autohost = params.get("autohost", {})
	_mode = str(params.get("mode", _mode))

func _ready() -> void:
	Audio.play_music(&"menu")
	var root := UiKit.vbox(14)
	content.add_child(root)
	var top := UiKit.hbox()
	top.add_child(UiKit.header("MULTIPLAYER", "One game window per player · authoritative server · up to %d racers." % Protocol.LAN_ROOM_MAX))
	top.add_child(UiKit.spacer())
	var lan_tab := UiKit.small_button("LAN / LOCAL")
	lan_tab.pressed.connect(func() -> void: _switch_mode("lan"))
	top.add_child(lan_tab)
	var online_tab := UiKit.small_button("ONLINE")
	online_tab.pressed.connect(func() -> void: _switch_mode("online"))
	top.add_child(online_tab)
	top.add_child(back_button())
	root.add_child(top)
	_status = UiKit.label("", 17, Palette.TEXT_DIM)
	root.add_child(_status)
	_body = UiKit.vbox(14)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_body)
	Net.state_changed.connect(_on_net_state)
	if Net.client == null:
		Net.client = MatchClient.new()
		Net.add_child(Net.client)
	Net.client.lobby_changed.connect(_on_lobby)
	Net.client.rejected.connect(_on_rejected)
	Net.client.connection_lost.connect(_on_lost)
	if _in_room and Net.state == &"connected" and not Net.client.lobby.is_empty():
		_build_room()
		_on_lobby(Net.client.lobby)
	elif not _autohost.is_empty():
		var lid := StringName(str(_autohost.get("level", "shores_1")))
		_host_lan(lid if Registry.has_level(lid) else &"shores_1", int(_autohost.get("port", Protocol.DEFAULT_PORT)), str(_autohost.get("code", "")))
	elif not _autojoin.is_empty():
		_build_room()
		_status.text = "Joining %s:%d…" % [_autojoin["host"], int(_autojoin["port"])]
		Net.join_lan(str(_autojoin["host"]), int(_autojoin["port"]), str(_autojoin["code"]), GameState.character_id, GameState.player_name, 10)
	else:
		_build_matchmaking()

func _switch_mode(m: String) -> void:
	if _in_room or _busy:
		return
	Audio.sfx(&"ui_select")
	_mode = m
	_build_matchmaking()

func on_back() -> void:
	Audio.sfx(&"ui_back")
	if _in_room:
		await Net.leave()
		_in_room = false
		_build_matchmaking()
	else:
		Router.goto(&"main_menu", {}, false)

func _clear() -> void:
	for c in _body.get_children():
		c.queue_free()

# ------------------------------------------------------------------ matchmaking

func _build_matchmaking() -> void:
	_clear()
	_in_room = false
	_set_window_role("")
	if _mode == "lan":
		_build_lan()
		return
	if not Api.is_logged_in():
		var p := UiKit.panel(Palette.GOLD)
		var col := UiKit.vbox(12)
		p.add_child(col)
		col.add_child(UiKit.label("SIGN IN TO RACE ONLINE", 26, Palette.GOLD, true))
		col.add_child(UiKit.wrap_label("Online races are verified by our servers, so you need an account. A guest account takes one click.", 18, Palette.WHITE))
		var guest := RingButton.make("PLAY AS GUEST", Palette.GOLD, 320.0, 54.0)
		guest.pressed.connect(func() -> void:
			guest.disabled = true
			var res: Dictionary = await Api.guest()
			if not is_inside_tree(): return
			guest.disabled = false
			if res.ok:
				_build_matchmaking()
			else:
				_status.text = res.error)
		guest.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(guest)
		var prof := RingButton.make("SIGN IN / REGISTER", Palette.CYAN, 320.0, 54.0)
		prof.pressed.connect(func() -> void: Router.goto(&"profile"))
		prof.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(prof)
		_body.add_child(p)
		focus_first(guest)
		return
	_status.text = "Signed in as %s · racing as %s" % [Api.display_name(), GameState.character().display_name]
	var row := UiKit.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)

	var left := UiKit.panel(Palette.GOLD)
	left.custom_minimum_size.x = 470
	var lc := UiKit.vbox(12)
	left.add_child(lc)
	var quick := RingButton.make("QUICK MATCH", Palette.GOLD, 420.0, 56.0)
	quick.pressed.connect(func() -> void: _matchmake("/v1/matchmaking/quick", {"levelId": String(GameState.level_id)}))
	lc.add_child(quick)
	lc.add_child(HSeparator.new())
	lc.add_child(UiKit.label("CREATE ROOM", 20, Palette.GOLD, true))
	var lvl := OptionButton.new()
	for l in Registry.levels():
		lvl.add_item("%s %s" % [l.display_name, l.subtitle])
	lvl.select(maxi(0, Registry.levels().find(GameState.level())))
	lc.add_child(lvl)
	var opts := UiKit.hbox(14)
	var size_opt := OptionButton.new()
	for n in range(2, Protocol.MAX_PLAYERS + 1):
		size_opt.add_item("%d players" % n)
	size_opt.select(2)
	opts.add_child(size_opt)
	var private := CheckButton.new()
	private.text = "Private (code only)"
	opts.add_child(private)
	lc.add_child(opts)
	var create := RingButton.make("CREATE ROOM", Palette.CYAN, 420.0, 52.0)
	create.pressed.connect(func() -> void:
		_matchmake("/v1/matchmaking/rooms", {"levelId": String(Registry.levels()[lvl.selected].id),
			"maxPlayers": size_opt.selected + 2, "isPrivate": private.button_pressed}))
	lc.add_child(create)
	lc.add_child(HSeparator.new())
	lc.add_child(UiKit.label("JOIN BY CODE", 20, Palette.GOLD, true))
	var jrow := UiKit.hbox(10)
	var code := LineEdit.new()
	code.placeholder_text = "ROOM CODE"
	code.max_length = 6
	code.custom_minimum_size.x = 200
	code.text_changed.connect(func(t: String) -> void:
		var up := t.to_upper()
		if up != t:
			code.text = up
			code.caret_column = up.length())
	jrow.add_child(code)
	var join := UiKit.small_button("JOIN")
	join.pressed.connect(func() -> void:
		var c := code.text.strip_edges().to_upper()
		if c.length() < 4:
			_status.text = "Enter the 4–6 character room code."
			return
		_matchmake("/v1/matchmaking/join", {"code": c}))
	code.text_submitted.connect(func(_t: String) -> void: join.pressed.emit())
	jrow.add_child(join)
	lc.add_child(jrow)
	row.add_child(left)

	var right := UiKit.panel(Palette.CYAN)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rc := UiKit.vbox(10)
	right.add_child(rc)
	var rh := UiKit.hbox()
	rh.add_child(UiKit.label("PUBLIC ROOMS", 20, Palette.CYAN, true))
	rh.add_child(UiKit.spacer())
	var refresh := UiKit.small_button("REFRESH")
	refresh.pressed.connect(_load_rooms)
	rh.add_child(refresh)
	rc.add_child(rh)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rc.add_child(scroll)
	_rooms_list = UiKit.vbox(8)
	_rooms_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rooms_list)
	row.add_child(right)
	_load_rooms()
	focus_first(quick)

func _load_rooms() -> void:
	if _rooms_list == null or not is_instance_valid(_rooms_list):
		return
	for c in _rooms_list.get_children():
		c.queue_free()
	_rooms_list.add_child(UiKit.label("Loading…", 17, Palette.TEXT_DIM))
	var res: Dictionary = await Api.get_json("/v1/matchmaking/rooms")
	if not is_instance_valid(_rooms_list):
		return
	for c in _rooms_list.get_children():
		c.queue_free()
	if not res.ok:
		_rooms_list.add_child(UiKit.wrap_label("Couldn't reach matchmaking: %s" % res.error, 17, Palette.RED))
		return
	var rooms: Array = res.data.get("rooms", [])
	if rooms.is_empty():
		_rooms_list.add_child(UiKit.wrap_label("No open public rooms right now. Create one or try Quick Match!", 17, Palette.TEXT_DIM))
	for r in rooms:
		var line := UiKit.hbox(12)
		var info := Registry.level(StringName(str(r.get("levelId", "shores_1"))))
		var l := UiKit.label("%s — %s %s" % [r.get("hostName", "Room"), info.display_name, info.subtitle], 18)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(l)
		line.add_child(UiKit.label("%d/%d" % [int(r.get("players", 0)), int(r.get("maxPlayers", 4))], 18, Palette.GOLD, true))
		var j := UiKit.small_button("JOIN")
		j.pressed.connect(func() -> void: _matchmake("/v1/matchmaking/join", {"code": str(r.get("code", ""))}))
		line.add_child(j)
		_rooms_list.add_child(line)

## Ask the backend for a room + signed ticket, then connect to the allocated game server.
func _matchmake(path: String, body: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	_status.text = "Finding a server…"
	var res: Dictionary = await Api.post_json(path, body)
	_busy = false
	if not is_inside_tree():
		return
	if not res.ok:
		_status.text = res.error
		Audio.sfx(&"ui_denied")
		return
	var d: Dictionary = res.data
	_status.text = "Connecting to %s…" % str(d.get("serverId", "game server"))
	Net.join(str(d.get("host", "")), int(d.get("port", Protocol.DEFAULT_PORT)), str(d.get("ticket", "")), GameState.character_id)
	_build_room()

# ------------------------------------------------------------------ LAN

func _build_lan() -> void:
	_status.text = "LAN play: no account needed. Each player uses their own game window — on this computer or another one on the same network."
	var row := UiKit.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)

	var left := UiKit.panel(Palette.GOLD)
	left.custom_minimum_size.x = 500
	var lc := UiKit.vbox(10)
	left.add_child(lc)
	lc.add_child(UiKit.label("YOUR NAME", 18, Palette.TEXT_DIM, true))
	var name_edit := LineEdit.new()
	name_edit.text = GameState.player_name
	name_edit.max_length = 24
	name_edit.text_changed.connect(func(t: String) -> void:
		GameState.player_name = t.strip_edges() if t.strip_edges() != "" else "Racer"
		GameState.save_progress())
	lc.add_child(name_edit)
	lc.add_child(HSeparator.new())
	lc.add_child(UiKit.label("CREATE ROOM", 20, Palette.GOLD, true))
	var lvl := OptionButton.new()
	for l in Registry.levels():
		lvl.add_item("%s %s" % [l.display_name, l.subtitle])
	lvl.select(maxi(0, Registry.levels().find(GameState.level())))
	lc.add_child(lvl)
	var host := RingButton.make("HOST GAME", Palette.GOLD, 450.0, 56.0)
	host.pressed.connect(func() -> void: _host_lan(Registry.levels()[lvl.selected].id))
	lc.add_child(host)
	lc.add_child(HSeparator.new())
	lc.add_child(UiKit.label("JOIN ROOM", 20, Palette.GOLD, true))
	var jrow := UiKit.hbox(10)
	var addr := LineEdit.new()
	addr.placeholder_text = "HOST ADDRESS"
	addr.text = "127.0.0.1"
	addr.custom_minimum_size.x = 200
	addr.tooltip_text = "127.0.0.1 = a room hosted on this computer. For another computer use the address shown on the host's screen."
	jrow.add_child(addr)
	var code := LineEdit.new()
	code.placeholder_text = "CODE"
	code.max_length = 6
	code.custom_minimum_size.x = 110
	code.text_changed.connect(func(t: String) -> void:
		var up := t.to_upper()
		if up != t:
			code.text = up
			code.caret_column = up.length())
	jrow.add_child(code)
	var join := UiKit.small_button("JOIN GAME")
	join.pressed.connect(func() -> void:
		var c := code.text.strip_edges().to_upper()
		if c.length() < 4:
			_status.text = "Enter the 4-letter room code shown on the host's screen."
			Audio.sfx(&"ui_denied")
			return
		_join_lan(addr.text.strip_edges(), c))
	code.text_submitted.connect(func(_t: String) -> void: join.pressed.emit())
	jrow.add_child(join)
	lc.add_child(jrow)
	row.add_child(left)

	var right := UiKit.panel(Palette.CYAN)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rc := UiKit.vbox(10)
	right.add_child(rc)
	var rh := UiKit.hbox()
	rh.add_child(UiKit.label("ROOMS ON YOUR NETWORK", 20, Palette.CYAN, true))
	rh.add_child(UiKit.spacer())
	var refresh := UiKit.small_button("SEARCH")
	refresh.pressed.connect(_discover)
	rh.add_child(refresh)
	rc.add_child(rh)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rc.add_child(scroll)
	_rooms_list = UiKit.vbox(8)
	_rooms_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rooms_list)
	row.add_child(right)
	_discover()
	focus_first(host)

func _discover() -> void:
	if _rooms_list == null or not is_instance_valid(_rooms_list):
		return
	for c in _rooms_list.get_children():
		c.queue_free()
	_rooms_list.add_child(UiKit.label("Searching…", 17, Palette.TEXT_DIM))
	var rooms: Array = await Net.discover_lan_rooms(1.0)
	if not is_instance_valid(_rooms_list):
		return
	for c in _rooms_list.get_children():
		c.queue_free()
	if rooms.is_empty():
		_rooms_list.add_child(UiKit.wrap_label("No rooms found. Host one, or join by address + code (discovery can be blocked by firewalls or Wi-Fi isolation).", 17, Palette.TEXT_DIM))
	for r: Dictionary in rooms:
		var line := UiKit.hbox(12)
		var info := Registry.level(StringName(str(r.get("level", "shores_1"))))
		var l := UiKit.label("%s — %s %s  [%s]" % [r.get("host", "Room"), info.display_name, info.subtitle, r.get("code", "")], 18)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(l)
		line.add_child(UiKit.label("%d/%d" % [int(r.get("players", 0)), int(r.get("max", 4))], 18, Palette.GOLD, true))
		var j := UiKit.small_button("JOIN")
		j.disabled = str(r.get("state", "lobby")) != "lobby"
		j.pressed.connect(func() -> void: _join_lan(str(r.get("address", "127.0.0.1")), str(r.get("code", "")), int(r.get("port", Protocol.DEFAULT_PORT))))
		line.add_child(j)
		_rooms_list.add_child(line)

func _host_lan(level: StringName, port := Protocol.DEFAULT_PORT, code_hint := "") -> void:
	if _busy:
		return
	_busy = true
	_status.text = "Starting room server…"
	_build_room()
	var code: String = await Net.host_lan(port, level, GameState.character_id, GameState.player_name, code_hint)
	_busy = false
	if code.is_empty() or not is_inside_tree():
		return
	_status.text = "Room %s created — connecting…" % code

## Address may be "host" or "host:port".
func _join_lan(address: String, code: String, port := Protocol.DEFAULT_PORT) -> void:
	var host := address if address != "" else "127.0.0.1"
	if host.count(":") == 1:
		port = int(host.get_slice(":", 1))
		host = host.get_slice(":", 0)
	_status.text = "Connecting to %s:%d…" % [host, port]
	Net.join_lan(host, port, code, GameState.character_id, GameState.player_name)
	_build_room()

## Opens a second, fully independent game window that joins this room (local two-player testing).
func _open_second_window() -> void:
	var code := str(Net.client.lobby.get("code", ""))
	var args := Net.self_launch_args(["--position", "700,80"], ["--lan-join=127.0.0.1:%d" % Net.lan_port(), "--code=" + code,
		"--player-name=Player 2", "--character=" + ("umbra" if GameState.character_id == &"bolt" else "bolt")])
	var pid := OS.create_process(OS.get_executable_path(), args)
	Events.toast.emit("Second window launched" if pid > 0 else "Couldn't open a second window", &"info" if pid > 0 else &"error")

## Window title shows which player this window is, so two windows side by side are easy to tell apart.
func _set_window_role(role: String) -> void:
	if GameConfig.is_headless():
		return
	var base := str(ProjectSettings.get_setting("application/config/name", "Velocity Rush"))
	get_window().title = base if role.is_empty() else "%s — %s" % [base, role]

# ------------------------------------------------------------------ room

func _build_room() -> void:
	_clear()
	_in_room = true
	var row := UiKit.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var left := UiKit.panel(Palette.GOLD)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lc := UiKit.vbox(10)
	left.add_child(lc)
	var head := UiKit.hbox(12)
	head.add_child(UiKit.label("ROOM", 20, Palette.TEXT_DIM, true))
	_code_label = UiKit.label("…", 30, Palette.GOLD, true)
	head.add_child(_code_label)
	var copy := UiKit.small_button("COPY CODE")
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(str(Net.client.lobby.get("code", "")))
		Events.toast.emit("Room code copied", &"info"))
	head.add_child(copy)
	lc.add_child(head)
	_lan_info = UiKit.wrap_label("", 16, Palette.CYAN)
	lc.add_child(_lan_info)
	_slots = UiKit.vbox(8)
	lc.add_child(_slots)
	row.add_child(left)

	var right := UiKit.panel(Palette.CYAN)
	right.custom_minimum_size.x = 420
	var rc := UiKit.vbox(12)
	right.add_child(rc)
	rc.add_child(UiKit.label("YOUR RACER", 18, Palette.TEXT_DIM, true))
	var crow := UiKit.hbox(10)
	for c in Registry.characters():
		var b := RingButton.make(c.display_name.to_upper(), Palette.character_color(c.id), 190.0, 50.0)
		b.pressed.connect(func() -> void:
			GameState.character_id = c.id
			GameState.save_progress()
			Net.client.set_character(c.id)
			_refresh_char_buttons())
		crow.add_child(b)
		_char_buttons[c.id] = b
	rc.add_child(crow)
	rc.add_child(UiKit.label("LEVEL (host)", 18, Palette.TEXT_DIM, true))
	_level_opt = OptionButton.new()
	for l in Registry.levels():
		_level_opt.add_item("%s %s" % [l.display_name, l.subtitle])
	_level_opt.item_selected.connect(func(i: int) -> void: Net.client.set_level(Registry.levels()[i].id))
	rc.add_child(_level_opt)
	_ready_btn = RingButton.make("READY", Palette.GOLD, 380.0, 56.0)
	_ready_btn.pressed.connect(func() -> void:
		var me := Net.client.my_entry()
		Net.client.set_ready(not bool(me.get("ready", false))))
	rc.add_child(_ready_btn)
	_start_btn = RingButton.make("START RACE", Palette.CYAN, 380.0, 56.0)
	_start_btn.pressed.connect(func() -> void: Net.client.request_start())
	rc.add_child(_start_btn)
	if _mode == "lan" and _autojoin.is_empty():
		var second := UiKit.small_button("OPEN 2ND GAME WINDOW (LOCAL TEST)")
		second.tooltip_text = "Starts another independent copy of the game that joins this room as Player 2."
		second.pressed.connect(_open_second_window)
		second.visible = false
		second.name = "SecondWindow"
		rc.add_child(second)
	var leave := RingButton.make("LEAVE ROOM", Palette.RED, 380.0, 50.0)
	leave.pressed.connect(on_back)
	rc.add_child(leave)
	row.add_child(right)
	_refresh_char_buttons()
	focus_first(_ready_btn)

func _refresh_char_buttons() -> void:
	for id in _char_buttons:
		(_char_buttons[id] as RingButton).emblem.selected = id == GameState.character_id

func _on_lobby(lobby: Dictionary) -> void:
	if not _in_room or _slots == null or not is_instance_valid(_slots):
		return
	if GameConfig.has_flag("demo-bot"):
		_demo_bot_step(lobby)
	_code_label.text = str(lobby.get("code", "")) if str(lobby.get("code", "")) != "" else "—"
	var is_lan := str(lobby.get("room", "")).begins_with("lan-")
	if is_lan and Net.is_lan_host():
		var addrs := Net.lan_addresses()
		_lan_info.text = "Other players: JOIN GAME → address %s, code %s. (Same computer: 127.0.0.1)" % [
			" or ".join(addrs) if not addrs.is_empty() else "127.0.0.1", lobby.get("code", "")]
	elif is_lan:
		_lan_info.text = "LAN room hosted by another window. If the host leaves, the session ends."
	else:
		_lan_info.text = ""
	var second := find_child("SecondWindow", true, false)
	if second:
		second.visible = Net.is_lan_host()
	var my_index := 0
	for i in (lobby.get("players", []) as Array).size():
		if int(lobby["players"][i].get("peer", 0)) == Net.client.my_id:
			my_index = i + 1
	if my_index > 0:
		_set_window_role("P%d %s%s" % [my_index, Net.client.my_entry().get("name", ""), " (host)" if Net.client.is_host() else ""])
	var state := str(lobby.get("state", "lobby"))
	var players: Array = lobby.get("players", [])
	var host := Net.client.is_host()
	var me := Net.client.my_entry()
	for c in _slots.get_children():
		c.queue_free()
	var maxp := int(lobby.get("max", 4))
	for i in maxp:
		var line := PanelContainer.new()
		line.add_theme_stylebox_override("panel", UiTheme.box(Palette.NAVY_LIGHT, Color(Palette.GOLD, 0.25), 1, 10))
		var h := UiKit.hbox(12)
		line.add_child(h)
		if i < players.size():
			var p: Dictionary = players[i]
			var cs := Registry.character(StringName(str(p.get("character", "bolt"))))
			var e := RingEmblem.new()
			e.custom_minimum_size = Vector2(32, 32)
			e.rim_color = Palette.character_color(cs.id)
			e.selected = bool(p.get("ready", false))
			h.add_child(e)
			var nm := ("♛ " if p.get("host", false) else "") + str(p.get("name", "?"))
			if int(p.get("peer", 0)) == Net.client.my_id:
				nm += "  (you)"
			var l := UiKit.label(nm, 20, Palette.GOLD if int(p.get("peer", 0)) == Net.client.my_id else Palette.WHITE, true)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			h.add_child(UiKit.label(cs.display_name, 18, Palette.character_color(cs.id).lightened(0.3)))
			var connected := bool(p.get("connected", true))
			var ping := int(p.get("ping", 0))
			var conn := UiKit.label("DISCONNECTED" if not connected else "%d ms" % ping, 16, Palette.RED if not connected else (Palette.SUCCESS if ping < 120 else Palette.WARNING))
			h.add_child(conn)
			h.add_child(UiKit.label("READY" if p.get("ready", false) else "…", 18, Palette.SUCCESS if p.get("ready", false) else Palette.TEXT_DIM, true))
		else:
			h.add_child(UiKit.label("Open slot", 18, Palette.TEXT_DIM))
		_slots.add_child(line)
	var lvl_idx := Registry.levels().find(Registry.level(StringName(str(lobby.get("level", "shores_1")))))
	if lvl_idx >= 0 and _level_opt.selected != lvl_idx:
		_level_opt.select(lvl_idx)
	_level_opt.disabled = not host or state != "lobby"
	var is_ready := bool(me.get("ready", false))
	_ready_btn.text = "NOT READY" if is_ready else "READY"
	_ready_btn.disabled = state != "lobby"
	var others_ready := players.all(func(p: Dictionary) -> bool: return p.get("ready", false) or p.get("host", false))
	var enough := players.size() >= int(lobby.get("minPlayers", 1))
	_start_btn.visible = host
	_start_btn.disabled = not (others_ready and enough and state == "lobby")
	match state:
		"lobby":
			_status.text = ("You're the host — start when everyone is ready." if host else "Waiting for the host to start…") + ("" if enough else " (need %d players)" % int(lobby.get("minPlayers", 1)))
		"loading", "countdown", "racing":
			_status.text = "Race in progress…"
		"results":
			_status.text = "Results are in. Next race soon."

## --demo-bot: drive this window's racer with the built-in bot and get the race going hands-free.
func _demo_bot_step(lobby: Dictionary) -> void:
	if Net.client.input_driver == null:
		Net.client.input_driver = Drivers.BotDriver.new(1.0, hash(GameState.player_name))
	if str(lobby.get("state", "")) != "lobby" or Net.client.my_entry().is_empty():
		return
	if not Net.client.my_entry().get("ready", false):
		Net.client.set_ready(true)
	var list: Array = lobby.get("players", [])
	var raced := int(Net.client.get_meta("demo_races", 0))
	if Net.client.is_host() and raced > 0 and not Net.client.has_meta("demo_level_set_%d" % raced):
		# Each demo race is on the next stage, so a recording shows every level.
		Net.client.set_meta("demo_level_set_%d" % raced, true)
		var levels := Registry.levels()
		Net.client.set_level(levels[raced % levels.size()].id)
		return
	if Net.client.is_host() and list.size() >= 2 and list.all(func(p: Dictionary) -> bool: return p.get("ready", false)):
		if Net.client.has_meta("demo_start_pending"):
			return
		Net.client.set_meta("demo_start_pending", true)
		await get_tree().create_timer(2.0).timeout
		Net.client.remove_meta("demo_start_pending")
		Net.client.request_start()

func _on_net_state(s: StringName) -> void:
	if not is_inside_tree():
		return
	match s:
		&"connecting": _status.text = "Connecting to game server…"
		&"reconnecting": _status.text = "Connection lost — reconnecting…"
		&"connected": _status.text = "Connected."
		&"offline":
			if _in_room:
				_status.text = "Disconnected."

func _on_rejected(reason: String) -> void:
	if not is_inside_tree():
		return
	Events.toast.emit(reason, &"error")
	_build_matchmaking()
	_status.text = reason

func _on_lost(reason: String) -> void:
	if not is_inside_tree():
		return
	Events.toast.emit(reason, &"error")
	_build_matchmaking()
	_status.text = reason
