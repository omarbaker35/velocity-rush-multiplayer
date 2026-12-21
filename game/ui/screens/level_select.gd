extends ScreenBase
## Stage select: themed animated thumbnails, difficulty rings, par/best times, lock state, CPU rival
## count and the start button. mode "play" (from PLAY) or "browse" (from LEVEL SELECT) — both can race.

var _mode := "play"
var _cards: Dictionary = {}
var _detail_title: Label
var _detail_desc: Label
var _detail_meta: Label
var _start: RingButton
var _char_label: Label
var _rivals: OptionButton

func setup(params: Dictionary) -> void:
	_mode = str(params.get("mode", "play"))

func _ready() -> void:
	if not GameState.is_unlocked(GameState.level()):
		GameState.level_id = Registry.levels()[0].id
	var root := UiKit.vbox(16)
	content.add_child(root)
	var top := UiKit.hbox()
	top.add_child(UiKit.header("LEVEL SELECT", "Clear a stage to unlock the next. Beat par for an S rank."))
	top.add_child(UiKit.spacer())
	top.add_child(back_button())
	root.add_child(top)

	var row := UiKit.hbox(18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(row)
	var i := 0
	for info in Registry.levels():
		row.add_child(_card(info, i))
		i += 1

	var bottom := UiKit.hbox(24)
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(bottom)
	var detail := UiKit.panel(Palette.GOLD)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dcol := UiKit.vbox(6)
	detail.add_child(dcol)
	_detail_title = UiKit.label("", 30, Palette.GOLD, true)
	dcol.add_child(_detail_title)
	_detail_desc = UiKit.wrap_label("", 18, Palette.WHITE)
	dcol.add_child(_detail_desc)
	_detail_meta = UiKit.label("", 17, Palette.TEXT_DIM)
	dcol.add_child(_detail_meta)
	bottom.add_child(detail)

	var side := UiKit.panel(Palette.CYAN)
	side.custom_minimum_size.x = 420
	var scol := UiKit.vbox(10)
	side.add_child(scol)
	var crow := UiKit.hbox(10)
	crow.add_child(UiKit.label("RACER", 16, Palette.TEXT_DIM, true))
	_char_label = UiKit.label("", 22, Palette.WHITE, true)
	_char_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crow.add_child(_char_label)
	var change := UiKit.small_button("CHANGE")
	change.pressed.connect(func() -> void: Router.goto(&"character_select", {"next": &"level_select"}))
	crow.add_child(change)
	scol.add_child(crow)
	var rrow := UiKit.hbox(10)
	rrow.add_child(UiKit.label("CPU RIVALS", 16, Palette.TEXT_DIM, true))
	rrow.add_child(UiKit.spacer())
	_rivals = OptionButton.new()
	for n in 4:
		_rivals.add_item("None (time attack)" if n == 0 else str(n), n)
	_rivals.select(GameState.rivals)
	_rivals.item_selected.connect(func(idx: int) -> void:
		GameState.rivals = idx
		GameState.save_progress())
	rrow.add_child(_rivals)
	scol.add_child(rrow)
	_start = RingButton.make("START RACE", Palette.GOLD, 380.0, 60.0)
	_start.pressed.connect(_start_race)
	scol.add_child(_start)
	bottom.add_child(side)
	_refresh()
	focus_first(_start)

func _card(info: LevelInfo, idx: int) -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(268, 250)
	btn.focus_mode = Control.FOCUS_ALL
	btn.toggle_mode = false
	var col := UiKit.vbox(6)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 14
	col.offset_right = -14
	col.offset_top = 12
	col.offset_bottom = -10
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(col)
	var thumb := LevelThumb.new()
	thumb.info = info
	thumb.locked = not GameState.is_unlocked(info)
	thumb.custom_minimum_size = Vector2(240, 120)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(thumb)
	var t := UiKit.label(info.display_name.to_upper(), 20, Palette.WHITE, true)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(t)
	var sub := UiKit.hbox(6)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := UiKit.label(info.subtitle, 16, Palette.GOLD_LIGHT)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.add_child(st)
	sub.add_child(UiKit.spacer())
	for d in 5:
		var e := RingEmblem.new()
		e.custom_minimum_size = Vector2(18, 18)
		e.flat = true
		e.glow = 0.0
		e.modulate = Color.WHITE if d < info.difficulty else Color(1, 1, 1, 0.18)
		sub.add_child(e)
	col.add_child(sub)
	var best := UiKit.label("", 15, Palette.TEXT_DIM)
	best.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(best)
	btn.pressed.connect(func() -> void:
		if GameState.is_unlocked(info):
			GameState.level_id = info.id
			GameState.save_progress()
			Audio.sfx(&"ui_select")
			_refresh()
		else:
			Audio.sfx(&"ui_denied")
			Events.toast.emit("Locked — clear %s first." % Registry.level(info.unlock_after).display_name + " " + Registry.level(info.unlock_after).subtitle, &"error"))
	btn.focus_entered.connect(func() -> void: _show_detail(info))
	btn.mouse_entered.connect(func() -> void: _show_detail(info); Audio.sfx(&"ui_move", 0.02, -6.0))
	btn.mouse_exited.connect(func() -> void: _show_detail(GameState.level()))
	_cards[info.id] = {"button": btn, "best": best, "thumb": thumb}
	UiKit.tween_in(btn, 0.06 * idx)
	return btn

func _refresh() -> void:
	for id in _cards:
		var info := Registry.level(id)
		var c: Dictionary = _cards[id]
		var sel: bool = id == GameState.level_id
		var unlocked := GameState.is_unlocked(info)
		var key := String(id)
		var bt := Scoring.format_time(int(GameState.best_time_ms[key])) if GameState.best_time_ms.has(key) else "--:--.--"
		(c["best"] as Label).text = ("PAR %s   BEST %s" % [Scoring.format_time(int(info.par_time_sec * 1000)), bt]) if unlocked else "LOCKED"
		var sb := UiTheme.box(Palette.NAVY_LIGHT if not sel else Palette.NAVY_LIFT, Palette.GOLD if sel else Color(Palette.GOLD, 0.3), 3 if sel else 1, 12, 18 if sel else 6, Color(Palette.GOLD, 0.35) if sel else Color(0, 0, 0, 0.4))
		var btn: Button = c["button"]
		for s in ["normal", "hover", "pressed", "focus"]:
			var x := sb.duplicate() as StyleBoxFlat
			if s == "hover" or s == "focus":
				x.border_color = Palette.CYAN if not sel else Palette.GOLD
				x.set_border_width_all(3)
			btn.add_theme_stylebox_override(s, x)
		(c["thumb"] as LevelThumb).locked = not unlocked
	_char_label.text = GameState.character().display_name.to_upper()
	_char_label.label_settings = Palette.label(22, Palette.character_color(GameState.character_id).lightened(0.3), true)
	_show_detail(GameState.level())
	_start.disabled = not GameState.is_unlocked(GameState.level())

func _show_detail(info: LevelInfo) -> void:
	_detail_title.text = "%s — %s" % [info.display_name.to_upper(), info.subtitle.to_upper()]
	_detail_desc.text = info.description
	var key := String(info.id)
	var bs := str(GameState.best_score.get(key, "—"))
	_detail_meta.text = "Difficulty %d/5 · Par %s · Best score %s" % [info.difficulty, Scoring.format_time(int(info.par_time_sec * 1000)), bs]
	if not GameState.is_unlocked(info):
		_detail_meta.text += " · Unlock by clearing " + Registry.level(info.unlock_after).display_name + " " + Registry.level(info.unlock_after).subtitle

func _start_race() -> void:
	if not GameState.is_unlocked(GameState.level()):
		return
	Router.goto(&"game", {"mode": "solo", "level": GameState.level_id})
