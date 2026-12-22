extends Node
## Gameplay screen. Composes Level + HUD + pause menu and runs the race flow.
##   mode "solo":   local player + optional CPU rivals, local authority, results → Results screen.
##   mode "online": level in client mode driven by Net.client (server-authoritative).

var mode := "solo"
var level_id: StringName = &"shores_1"
var level: Level
var hud: Hud
var pause_menu: PauseMenu
var local: Player
var _ending := false
var _game_over := false

func setup(params: Dictionary) -> void:
	mode = str(params.get("mode", "solo"))
	level_id = params.get("level", GameState.level_id)

func _ready() -> void:
	var info := Registry.level(level_id)
	Audio.play_music(info.music)
	level = Level.new()
	level.setup(info, &"client" if mode == "online" else &"solo")
	add_child(level)
	hud = Hud.new()
	add_child(hud)
	pause_menu = PauseMenu.new()
	pause_menu.online = mode == "online"
	pause_menu.restart_requested.connect(_restart)
	pause_menu.quit_requested.connect(_quit)
	add_child(pause_menu)
	if mode == "online":
		_setup_online()
	else:
		_setup_solo(info)

# ------------------------------------------------------------------ solo

func _setup_solo(info: LevelInfo) -> void:
	var local_driver: Object = Drivers.LocalDriver.new()
	if GameConfig.has_flag("npc-demo"): # recording: walk up to the NPC and stay there
		local_driver = Drivers.NpcWalker.new()
		local_driver.level = level
	local = level.spawn_player(GameState.character(), 1, Api.display_name() if Api.is_logged_in() else "You", true, 0, local_driver)
	var rival_names := ["Kestrel", "Nyx", "Comet"]
	for i in GameState.rivals:
		var cid: StringName = &"umbra" if (GameState.character_id == &"bolt") == (i % 2 == 0) else &"bolt"
		var bot := Drivers.BotDriver.new(0.55 + 0.15 * i, 100 + i)
		level.spawn_player(Registry.character(cid), 10 + i, rival_names[i], false, i + 1, bot)
	hud.bind(level, local, false)
	_connect_player_fx(local)
	local.died.connect(_on_local_died)
	_countdown()

func _countdown() -> void:
	await get_tree().create_timer(0.8).timeout
	for n in [3, 2, 1]:
		hud.callout(str(n), Palette.WHITE, 120, 0.4)
		Audio.sfx(&"countdown")
		Events.race_countdown.emit(n)
		await get_tree().create_timer(1.0, false).timeout
	hud.callout("GO!", Palette.GOLD, 130, 0.5)
	Audio.sfx(&"go")
	level.start_race()
	Events.race_started.emit()

func _physics_process(_delta: float) -> void:
	if mode != "solo" or _ending or local == null:
		return
	if local.has_finished:
		_end_solo(true)
	elif level.racing and level.race_time_ms() > int(level.info.time_limit_sec * 1000.0):
		hud.callout("TIME UP", Palette.RED, 96, 1.2)
		_end_solo(false)

func _on_local_died(p: Player) -> void:
	Audio.sfx(&"death")
	Events.camera_shake.emit(10.0, 0.3)
	if not p.unlimited_lives and p.lives <= 0:
		_game_over = true
		hud.callout("GAME OVER", Palette.RED, 96, 1.4)
		_end_solo(false)

func _end_solo(finished: bool) -> void:
	_ending = true
	if finished:
		hud.callout("FINISH!", Palette.GOLD, 110, 1.2)
		Audio.sfx(&"finish")
	await get_tree().create_timer(2.6, false).timeout
	var order := level.standings()
	var n := order.size()
	var rows: Array = []
	var local_row := {}
	for i in n:
		var p := order[i]
		var fin := p.has_finished
		var t := p.finish_time_ms if fin else level.race_time_ms()
		var placement := i + 1
		var score := Scoring.compute(p.rings, p.enemies, t, level.info.par_time_sec, placement if fin else 0, n) if fin else p.rings * Scoring.RING_POINTS + p.enemies * Scoring.ENEMY_POINTS
		var row := {"name": p.display_name, "characterId": String(p.stats.id), "placement": placement, "finished": fin,
			"timeMs": t, "rings": p.rings, "enemies": p.enemies, "score": score, "isLocal": p == local}
		rows.append(row)
		if p == local:
			local_row = row
	var progress := GameState.record_solo_result(level_id, bool(local_row["finished"]), int(local_row["timeMs"]), int(local_row["rings"]), int(local_row["score"]), int(local_row["placement"]))
	GameState.last_results = {"mode": "solo", "levelId": String(level_id), "players": rows, "local": local_row,
		"progress": progress, "gameOver": _game_over, "rivals": GameState.rivals}
	Router.goto(&"results", {}, false)

# ------------------------------------------------------------------ online

func _setup_online() -> void:
	var c := Net.client
	if c == null:
		Router.goto(&"lobby", {}, false)
		return
	c.attach_level(level)
	local = c.local_player
	hud.bind(level, local, true)
	if local:
		_connect_player_fx(local)
	c.countdown.connect(_on_net_countdown)
	c.race_started.connect(_on_net_start)
	c.results_received.connect(_on_net_results)
	c.connection_lost.connect(_on_net_lost)
	c.player_finished.connect(func(peer: int, _t: int) -> void:
		if local and peer == local.player_id:
			hud.callout("FINISH!", Palette.GOLD, 110, 1.2)
			Audio.sfx(&"finish"))

func _on_net_countdown(n: int) -> void:
	hud.callout(str(n), Palette.WHITE, 120, 0.4)
	Audio.sfx(&"countdown")

func _on_net_start() -> void:
	hud.callout("GO!", Palette.GOLD, 130, 0.5)
	Audio.sfx(&"go")

func _on_net_results(results: Dictionary) -> void:
	var rows: Array = []
	var local_row := {}
	for r in results.get("players", []):
		var row: Dictionary = r.duplicate()
		row["isLocal"] = int(r.get("peer", 0)) == Net.client.my_id
		rows.append(row)
		if row["isLocal"]:
			local_row = row
	var rewards: Dictionary = results.get("rewards", {})
	var mine: Dictionary = rewards.get(str(local_row.get("userId", "")), {}) if rewards.get(str(local_row.get("userId", ""))) is Dictionary else {}
	GameState.last_results = {"mode": "online", "levelId": results.get("levelId", String(level_id)), "players": rows,
		"local": local_row, "rewards": mine, "verified": results.get("verified", false)}
	await get_tree().create_timer(1.5).timeout
	Net.client.detach_level()
	Router.goto(&"results", {}, false)

func _on_net_lost(reason: String) -> void:
	Events.toast.emit(reason, &"error")
	Net.client.detach_level()
	Router.goto(&"lobby", {}, false)

# ------------------------------------------------------------------ shared

func _connect_player_fx(p: Player) -> void:
	p.jumped.connect(func(_pl: Player) -> void: Audio.sfx(&"jump"))
	p.ability_used.connect(func(_pl: Player, kind: StringName) -> void:
		Audio.sfx(kind)
		if kind == &"rift_dash" or kind == &"charge_roll":
			Events.camera_shake.emit(3.0, 0.1))
	p.hurt.connect(func(_pl: Player) -> void: Audio.sfx(&"hurt"))
	p.enemy_destroyed.connect(func(_pl: Player) -> void: pass)
	p.respawned.connect(func(_pl: Player) -> void: Audio.sfx(&"respawn"))

func _restart() -> void:
	get_tree().paused = false
	Router.goto(&"game", {"mode": "solo", "level": level_id}, false)

func _quit() -> void:
	get_tree().paused = false
	if mode == "online":
		Net.client.detach_level()
		await Net.leave()
		Router.goto(&"lobby", {}, false)
	else:
		Router.goto(&"main_menu", {}, false)

func _exit_tree() -> void:
	get_tree().paused = false


class PauseMenu extends CanvasLayer:
	signal restart_requested
	signal quit_requested
	var online := false
	var _root: Control
	var _first: Button

	func _ready() -> void:
		layer = 50
		process_mode = Node.PROCESS_MODE_ALWAYS
		_root = Control.new()
		_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_root.visible = false
		add_child(_root)
		var dim := ColorRect.new()
		dim.color = Color(Palette.NAVY_DEEP, 0.72)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_root.add_child(dim)
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_root.add_child(center)
		var panel := UiKit.panel(Palette.GOLD)
		center.add_child(panel)
		var col := UiKit.vbox(12)
		panel.add_child(col)
		col.add_child(UiKit.header("PAUSED", "Online races keep running while this menu is open." if online else ""))
		var resume := RingButton.make("RESUME", Palette.GOLD, 360.0, 54.0)
		resume.pressed.connect(toggle)
		col.add_child(resume)
		_first = resume
		if not online:
			var restart := RingButton.make("RESTART", Palette.CYAN, 360.0, 54.0)
			restart.pressed.connect(func() -> void: restart_requested.emit())
			col.add_child(restart)
		for spec in [["Music", "music_volume"], ["Sound Effects", "sfx_volume"]]:
			var row := UiKit.hbox(10)
			var l := UiKit.label(spec[0], 18, Palette.TEXT_DIM)
			l.custom_minimum_size.x = 150
			row.add_child(l)
			var s := HSlider.new()
			s.min_value = 0.0
			s.max_value = 1.0
			s.step = 0.05
			s.value = Settings.get(spec[1])
			s.custom_minimum_size.x = 200
			var prop: String = spec[1]
			s.value_changed.connect(func(v: float) -> void:
				Settings.set(prop, v)
				Settings.apply_audio()
				Settings.save_settings())
			row.add_child(s)
			col.add_child(row)
		var quit := RingButton.make("LEAVE MATCH" if online else "QUIT TO MENU", Palette.RED, 360.0, 54.0)
		quit.pressed.connect(func() -> void: quit_requested.emit())
		col.add_child(quit)

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"pause") or (event.is_action_pressed(&"ui_cancel") and _root.visible):
			get_viewport().set_input_as_handled()
			toggle()

	func toggle() -> void:
		_root.visible = not _root.visible
		if not online:
			get_tree().paused = _root.visible
		Audio.sfx(&"pause" if _root.visible else &"ui_back")
		if _root.visible:
			_first.grab_focus()
