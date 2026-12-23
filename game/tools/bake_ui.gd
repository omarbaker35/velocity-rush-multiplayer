extends Node
## One-off scaffolding tool: `godot --headless --path game -- --bake-ui[=main_menu,settings] [--bake-print]`.
## Builds each screen the way the game does today, then saves the resulting node tree as
## res://ui/scenes/<id>.tscn (nodes created by reusable components themselves are not saved: the
## component rebuilds them in its own _ready). Nothing here runs in the shipped game.

## Sub-scenes ("views") of a screen: baked from what the legacy script builds into its Body container.
const LOBBY_VIEWS := {
	"lobby_lan": {"0/0/1": "NameEdit", "0/0/4": "LevelOption", "0/0/5": "HostButton", "0/0/8/0": "AddrEdit", "0/0/8/1": "CodeEdit",
		"0/0/8/2": "JoinButton", "1/0/0/2": "SearchButton", "1/0/1/0": "RoomsList"},
	"lobby_online": {"0/0/0": "QuickButton", "0/0/3": "LevelOption", "0/0/4/0": "SizeOption", "0/0/4/1": "PrivateCheck",
		"0/0/5": "CreateButton", "0/0/8/0": "CodeEdit", "0/0/8/1": "JoinButton", "1/0/0/2": "RefreshButton", "1/0/1/0": "RoomsList"},
	"lobby_signin": {"0/2": "GuestButton", "0/3": "SignInButton"},
}

const PROFILE_VIEWS := {
	"profile_auth": {"0/0/1": "UserEdit", "0/0/2": "PasswordEdit", "0/0/3": "StatusLabel", "0/0/4/0": "LoginButton",
		"0/0/4/1": "RegisterButton", "0/0/5": "GuestButton", "1/0": "DeviceBox"},
}

const PARAMS := {
	&"level_select": {"mode": "browse"},
	&"results": {},
}

## Readable names for the nodes the screens' scripts look up with %UniqueName. Path = child indices.
const RENAMES := {
	&"boot": {"0": "Background", "1": "Center", "1/0": "Column", "1/0/0": "Logo", "1/0/1": "PressPrompt", "2": "VersionLabel"},
	&"character_select": {},
	&"profile": {"1/0": "Root", "1/0/0": "Top", "1/0/0/0": "Header", "1/0/0/2": "BackButton", "1/0/1": "Body"},
	&"lobby": {"1/0": "Root", "1/0/0": "Top", "1/0/0/0": "Header", "1/0/0/2": "LanTab", "1/0/0/3": "OnlineTab", "1/0/0/4": "BackButton",
		"1/0/1": "StatusLabel", "1/0/2": "Body"},
	&"ai_chat": {"1/0": "Root", "1/0/0": "Top", "1/0/0/0": "Avatar", "1/0/0/1/0": "Title", "1/0/0/1/1": "StatusLabel",
		"1/0/0/3": "CoachButton", "1/0/0/4": "HypeButton", "1/0/0/5": "ChillButton", "1/0/0/6": "ClearButton", "1/0/0/7": "BackButton",
		"1/0/1": "ChatPanel", "1/0/1/0": "Scroll", "1/0/1/0/0": "Messages", "1/0/2": "Chips",
		"1/0/3": "InputRow", "1/0/3/0": "InputField", "1/0/3/1": "SendButton"},
	&"settings": {"1/0": "Root", "1/0/0": "Top", "1/0/0/0": "Header", "1/0/0/2": "BackButton", "1/0/1": "Tabs",
		"1/0/1/0": "Audio", "1/0/1/1": "Video", "1/0/1/2": "Controls", "1/0/1/3": "Accessibility", "1/0/1/4": "Language", "1/0/1/5": "Credits"},
	&"results": {
		"1/0": "Root", "1/0/0": "Header", "1/0/0/1/0": "ResultTitle", "1/0/0/1/1": "ResultSubtitle", "1/0/1": "Row",
		"1/0/1/0": "LeftPanel", "1/0/1/0/0/0": "Grade", "1/0/1/0/0/1/2": "TimeValue", "1/0/1/0/0/2/2": "RingsValue",
		"1/0/1/0/0/3/2": "EnemiesValue", "1/0/1/0/0/4/2": "PlaceValue", "1/0/1/0/0/6/2": "ScoreValue",
		"1/0/1/1": "Right", "1/0/1/1/0": "StandingsPanel", "1/0/1/1/0/0": "Standings",
		"1/0/1/1/1": "RewardsPanel", "1/0/1/1/1/0": "RewardsBox", "1/0/1/1/1/0/1": "SubmitLabel",
		"1/0/2": "Buttons", "1/0/2/0": "ReplayButton", "1/0/2/1": "NextButton", "1/0/2/2": "MenuButton"},
	&"main_menu": {
		"1/0": "Root", "1/0/0": "Logo", "1/0/1": "Middle", "1/0/2": "Footer",
		"1/0/1/0": "BoltHero", "1/0/1/0/0": "BoltPreview", "1/0/1/0/1": "BoltName", "1/0/1/0/2": "BoltTagline", "1/0/1/0/3": "BoltTimer",
		"1/0/1/1": "Menu", "1/0/1/1/0": "PlayButton", "1/0/1/1/1": "MultiplayerButton", "1/0/1/1/2": "CharacterButton",
		"1/0/1/1/3": "LevelsButton", "1/0/1/1/4": "AiButton", "1/0/1/1/5": "ProfileButton", "1/0/1/1/6": "SettingsButton", "1/0/1/1/7": "ExitButton",
		"1/0/1/2": "UmbraHero", "1/0/1/2/0": "UmbraPreview", "1/0/1/2/1": "UmbraName", "1/0/1/2/2": "UmbraTagline", "1/0/1/2/3": "UmbraTimer",
		"1/0/2/0": "ServerDot", "1/0/2/1": "StatusLabel", "1/0/2/2": "Spacer", "1/0/2/3": "VersionLabel",
	},
}

func _names_for(id: StringName) -> Dictionary:
	match id:
		&"character_select":
			return _card_names()
		&"level_select":
			return _level_names()
	return RENAMES.get(id, {})

func _card_names() -> Dictionary:
	var d := {"1/0": "Root", "1/0/0": "Top", "1/0/0/0": "Header", "1/0/0/0/1/0": "ScreenTitle", "1/0/0/0/1/1": "ScreenSubtitle",
		"1/0/0/2": "BackButton", "1/0/1": "Row"}
	var keys := ["Bolt", "Umbra"]
	for i in 2:
		var b := "1/0/1/%d" % i
		var k: String = keys[i]
		d[b] = k + "Card"
		var c := b + "/0" # PanelContainer -> its single VBoxContainer
		d[c + "/0"] = k + "Head"
		d[c + "/0/0"] = k + "Emblem"
		d[c + "/0/1/0"] = k + "Name"
		d[c + "/0/1/1"] = k + "Species"
		d[c + "/1/0"] = k + "Preview"
		d[c + "/1/1/0"] = k + "StatSpeed"
		d[c + "/1/1/1"] = k + "StatAccel"
		d[c + "/1/1/2"] = k + "StatControl"
		d[c + "/1/1/3"] = k + "StatJump"
		d[c + "/1/1/4"] = k + "Traits"
		d[c + "/3/1"] = k + "AbilityName"
		d[c + "/4"] = k + "AbilityText"
		d[c + "/5"] = k + "Description"
		d[c + "/6"] = k + "SelectButton"
	return d

func _level_names() -> Dictionary:
	var d := {"1/0": "Root", "1/0/0": "Top", "1/0/0/0": "Header", "1/0/0/0/1/0": "ScreenTitle", "1/0/0/0/1/1": "ScreenSubtitle",
		"1/0/0/2": "BackButton", "1/0/1": "Row", "1/0/2": "Bottom",
		"1/0/2/0": "DetailPanel", "1/0/2/0/0/0": "DetailTitle", "1/0/2/0/0/1": "DetailDesc", "1/0/2/0/0/2": "DetailMeta",
		"1/0/2/1": "SidePanel", "1/0/2/1/0/0/1": "RacerName", "1/0/2/1/0/0/2": "ChangeButton",
		"1/0/2/1/0/1/2": "RivalsOption", "1/0/2/1/0/2": "StartButton"}
	for i in 4:
		var b := "1/0/1/%d" % i
		var n := str(i + 1)
		d[b] = "Card" + n
		d[b + "/0/0"] = "Thumb" + n
		d[b + "/0/1"] = "Title" + n
		d[b + "/0/2/0"] = "Subtitle" + n
		for e in 5:
			d[b + "/0/2/%d" % (e + 2)] = "Dot%s_%d" % [n, e + 1]
		d[b + "/0/3"] = "Best" + n
	return d

func _ready() -> void:
	await get_tree().process_frame
	Settings.reduced_motion = true
	# A neutral "design state" so the saved scenes do not capture the developer's own progress.
	GameState.cleared = {"shores_1": true}
	GameState.best_time_ms = {}
	GameState.best_score = {}
	GameState.last_results = {"mode": "solo", "levelId": "shores_1", "rivals": 1, "players": [
		{"name": "You", "characterId": "bolt", "placement": 1, "timeMs": 31000, "rings": 40, "score": 9000, "finished": true, "isLocal": true, "enemies": 3},
		{"name": "Kestrel", "characterId": "umbra", "placement": 2, "timeMs": 36500, "rings": 22, "score": 5200, "finished": true, "isLocal": false}],
		"local": {"name": "You", "characterId": "bolt", "placement": 1, "timeMs": 31000, "rings": 40, "score": 9000, "enemies": 3, "finished": true, "isLocal": true},
		"grade": "A", "progress": {}}
	var only := str(GameConfig.get_arg("bake-ui", ""))
	var ids: Array = Router.SCREENS.keys() if only.is_empty() or only == "true" else only.split(",")
	for id in ids:
		var sid := StringName(id)
		if sid == &"game" or (sid == &"boot" and (only.is_empty() or only == "true")):
			continue
		await _bake(sid)
	get_tree().quit()

func _bake(id: StringName) -> void:
	# Build from the original script-built version (tools/legacy/<id>.gd, kept only as the baking source).
	var legacy := "res://tools/legacy/%s.gd" % id
	var script: GDScript = load(legacy if ResourceLoader.exists(legacy) else Router.SCREENS[id])
	var node: Node = script.new()
	node.name = String(id).to_pascal_case()
	if node.has_method("setup"):
		node.setup(PARAMS.get(id, {}))
	var holder := Node.new() # a plain parent: a screen named like an autoload (Settings) cannot sit under /root
	get_tree().root.add_child(holder)
	holder.add_child(node)
	for i in 8:
		await get_tree().process_frame
	if id == &"lobby":
		await _bake_lobby_views(node)
	elif id == &"profile":
		await _save_view(node.get("_body"), "profile_auth", PROFILE_VIEWS)
		for c in (node.get("_body") as Control).get_children():
			c.queue_free()
		for i in 2:
			await get_tree().process_frame
		for c in (node.get("_body") as Control).get_children():
			(node.get("_body") as Control).remove_child(c)
	_own(node, node)
	_rename(node, _names_for(id))
	if ResourceLoader.exists(legacy):
		node.set_script(load(Router.SCREENS[id])) # the scene runs the new, scene-wired script
	if GameConfig.has_flag("bake-print"):
		_print(node, 0)
	var packed := PackedScene.new()
	var err := packed.pack(node)
	if err != OK:
		printerr("pack failed for %s: %s" % [id, err])
	else:
		var path := "res://ui/scenes/%s.tscn" % id
		err = ResourceSaver.save(packed, path)
		print("baked %s -> %s (%s)" % [id, path, "ok" if err == OK else error_string(err)])
	holder.queue_free()
	await get_tree().process_frame

func _bake_lobby_views(node: Node) -> void:
	var body: Control = node.get("_body")
	await _save_view(body, "lobby_lan")
	node._mode = "online"
	Api.refresh_token = "bake"
	Api.user = {"id": "bake", "username": "Racer"}
	node._build_matchmaking()
	for i in 4:
		await get_tree().process_frame
	await _save_view(body, "lobby_online")
	Api.refresh_token = ""
	Api.user = {}
	node._build_matchmaking()
	for i in 4:
		await get_tree().process_frame
	await _save_view(body, "lobby_signin")
	for c in body.get_children(): # the frame scene has an empty Body; views are loaded into it
		body.remove_child(c)
		c.queue_free()

func _save_view(body: Control, view: String, table: Dictionary = LOBBY_VIEWS) -> void:
	var v: Node = null
	for c in body.get_children():
		if not c.is_queued_for_deletion():
			v = c
	_own(v, v)
	_rename(v, table[view])
	for l in v.find_children("RoomsList", "VBoxContainer", true, true):
		for c in l.get_children():
			c.owner = null
	v.name = view.to_pascal_case()
	var packed := PackedScene.new()
	packed.pack(v)
	var path := "res://ui/scenes/views/%s.tscn" % view
	print("baked view %s -> %s (%s)" % [view, path, error_string(ResourceSaver.save(packed, path))])

func _rename(root: Node, names: Dictionary) -> void:
	# Resolve every index path first (renaming does not change child order), then rename.
	var targets := {}
	for path: String in names:
		var n: Node = root
		for idx in path.split("/"):
			n = n.get_child(int(idx))
		targets[n] = names[path]
	for n: Node in targets:
		n.name = targets[n]
		n.unique_name_in_owner = true
	_tidy(root)

## Engine-generated "@Label@27" names become plain class names ("Label", "Label2", ...).
func _tidy(n: Node) -> void:
	for c in n.get_children():
		if c.owner == null:
			continue
		if String(c.name).begins_with("@"):
			c.name = String(c.name).split("@", false)[0]
		_tidy(c)

func _is_component(n: Node) -> bool:
	var s: Script = n.get_script()
	return s != null and s.resource_path.begins_with("res://ui/components/")

func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		if c is RichTextLabel and c.text.length() > 2000: # long runtime-filled text (licences) stays out of the scene
			c.text = ""
		if c is CanvasItem and c.modulate.a < 1.0: # entrance tweens start transparent; scenes save the resting state
			c.modulate.a = 1.0
		if c is Control and c.scale != Vector2.ONE:
			c.scale = Vector2.ONE
		if c is RingButton: # these overrides are applied by RingButton._ready itself; keep the scene clean
			for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				c.remove_theme_stylebox_override(st)
			c.remove_theme_constant_override("h_separation")
			c.remove_theme_constant_override("icon_max_width")
		if not _is_component(c):
			_own(c, root)

func _print(n: Node, depth: int) -> void:
	var extra := ""
	if n is Label:
		extra = " '%s'" % n.text
	elif n is BaseButton and "text" in n:
		extra = " '%s'" % n.text
	print("  ".repeat(depth), n.name, " : ", n.get_class(), extra)
	for c in n.get_children():
		if c.owner == null and c != n:
			continue
		_print(c, depth + 1)
