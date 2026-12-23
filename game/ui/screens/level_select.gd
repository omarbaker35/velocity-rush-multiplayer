extends ScreenBase
## Stage select: themed animated thumbnails, difficulty rings, par/best times, lock state, CPU rival
## count and the start button. mode "play" (from PLAY) or "browse" (from LEVEL SELECT) — both can race.

var _mode := "play"
var _cards: Dictionary = {}
@onready var _detail_title: Label = %DetailTitle
@onready var _detail_desc: Label = %DetailDesc
@onready var _detail_meta: Label = %DetailMeta
@onready var _start: RingButton = %StartButton
@onready var _char_label: Label = %RacerName
@onready var _rivals: OptionButton = %RivalsOption

func setup(params: Dictionary) -> void:
	_mode = str(params.get("mode", "play"))

func _ready() -> void:
	# Layout: res://ui/scenes/level_select.tscn (four stage cards, detail panel, racer + rivals + START).
	if not GameState.is_unlocked(GameState.level()):
		GameState.level_id = Registry.levels()[0].id
	wire_back(%BackButton)
	var i := 0
	for info in Registry.levels():
		_setup_card(info, i)
		i += 1
	UiKit.hook_small_button(%ChangeButton)
	%ChangeButton.pressed.connect(func() -> void: Router.goto(&"character_select", {"next": &"level_select"}))
	_rivals.clear()
	for n in 4:
		_rivals.add_item("None (time attack)" if n == 0 else str(n), n)
	_rivals.select(GameState.rivals)
	_rivals.item_selected.connect(func(idx: int) -> void:
		GameState.rivals = idx
		GameState.save_progress())
	_start.pressed.connect(_start_race)
	_refresh()
	focus_first(_start)

func _setup_card(info: LevelInfo, idx: int) -> void:
	var n := str(idx + 1)
	var btn: Button = get_node("%Card" + n)
	var thumb: LevelThumb = get_node("%Thumb" + n)
	thumb.info = info
	thumb.locked = not GameState.is_unlocked(info)
	(get_node("%Title" + n) as Label).text = info.display_name.to_upper()
	(get_node("%Subtitle" + n) as Label).text = info.subtitle
	for d in 5:
		(get_node("%%Dot%s_%d" % [n, d + 1]) as RingEmblem).modulate = Color.WHITE if d < info.difficulty else Color(1, 1, 1, 0.18)
	var best: Label = get_node("%Best" + n)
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
