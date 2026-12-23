extends TestCase
## Course-brief checks (Group 4 roles): data grid helper, TileSet terrain sets + custom data layers,
## same-keyboard p1_/p2_ input maps, and AnimationPlayer-driven UI.

func test_grid_is_the_source_of_truth() -> void:
	var g := Grid.from_rows(PackedStringArray(["  o ", "##/\\", "  H"]))
	eq(g.width, 4, "width")
	eq(g.height, 3, "height")
	eq(g.get_cell(Vector2i(2, 0)), "o", "ring cell")
	eq(g.get_cell(Vector2i(99, 99)), " ", "outside is empty")
	eq(g.get_cell(Vector2i(3, 2)), " ", "past a short row is empty")
	check(g.is_solid(Vector2i(0, 1)) and g.is_solid(Vector2i(2, 2)), "ground and secret wall are solid")
	check(not g.is_solid(Vector2i(2, 0)), "ring is not solid")
	eq(g.world_to_cell(Vector2(70, 40)), Vector2i(2, 1), "world to cell")
	eq(g.cell_to_world(Vector2i(2, 1)), Vector2(80, 48), "cell centre")
	g.set_cell(Vector2i(1, 0), "S")
	eq(g.get_cell(Vector2i(1, 0)), "S", "set_cell")
	eq(g.find_all("#").size(), 2, "find_all")

func test_level_is_built_from_its_grid() -> void:
	var lv := await make_level(&"shores_1")
	check(lv.grid != null, "level keeps its grid")
	eq(lv.grid.width, int(lv.summary["width"]), "grid width matches summary")
	eq(lv.grid.height, int(lv.summary["height"]), "grid height matches summary")
	for cell in lv.grid.find_all("#").slice(0, 40):
		check(lv.terrain.get_cell_source_id(cell) == 0, "every '#' became a tile at %s" % str(cell))
	lv.queue_free()

func test_tileset_has_terrain_set_and_custom_data() -> void:
	for theme in [&"shores", &"abyss"]:
		var ts := TilesetFactory.build(theme)
		eq(ts.get_terrain_sets_count(), 1, "terrain sets (%s)" % theme)
		eq(ts.get_terrain_set_mode(0), TileSet.TERRAIN_MODE_MATCH_SIDES, "terrain mode")
		eq(ts.get_terrains_count(0), 1, "terrains")
		eq(ts.get_custom_data_layers_count(), 4, "custom data layers")
		var names := [ts.get_custom_data_layer_name(0), ts.get_custom_data_layer_name(1),
			ts.get_custom_data_layer_name(2), ts.get_custom_data_layer_name(3)]
		eq(names, ["is_hazard", "surface_type", "speed_multiplier", "damage"], "layer names")
		var src := ts.get_source(0) as TileSetAtlasSource
		var top := src.get_tile_data(TilesetFactory.TOP, 0)
		eq(top.terrain_set, 0, "top tile terrain set")
		eq(top.get_custom_data("surface_type"), "grass", "top surface")
		eq(top.get_custom_data("is_hazard"), false, "top is not a hazard")
		near(float(top.get_custom_data("speed_multiplier")), 1.0, 0.001, "speed multiplier")
		eq(src.get_tile_data(TilesetFactory.ONE_WAY, 0).get_custom_data("surface_type"), "one_way", "one-way surface")

func test_two_local_player_input_maps() -> void:
	for prefix in ["p1_", "p2_"]:
		for action in Settings.PLAYER_ACTIONS:
			check(InputMap.has_action(StringName(prefix + String(action))), "%s%s registered" % [prefix, action])
	var p1_keys := []
	for ev in InputMap.action_get_events(&"p1_jump"):
		p1_keys.append((ev as InputEventKey).physical_keycode)
	var p2_keys := []
	for ev in InputMap.action_get_events(&"p2_jump"):
		p2_keys.append((ev as InputEventKey).physical_keycode)
	check(p1_keys != p2_keys, "players use different keys")
	# The driver reads its own action set and nothing else.
	Input.action_press(&"p2_move_right")
	eq(InputFrame.from_actions("p2_") & InputFrame.RIGHT, InputFrame.RIGHT, "p2 driver sees p2 input")
	eq(InputFrame.from_actions("p1_") & InputFrame.RIGHT, 0, "p1 driver ignores p2 input")
	eq(InputFrame.from_actions() & InputFrame.RIGHT, 0, "shared actions unchanged")
	eq(Drivers.LocalDriver.new("p2_").get_bits(null) & InputFrame.RIGHT, InputFrame.RIGHT, "LocalDriver prefix")
	Input.action_release(&"p2_move_right")

func test_main_menu_logo_uses_animation_player() -> void:
	var menu := Router.make_screen(&"main_menu") as Control
	add_child(menu)
	await get_tree().process_frame
	var players := menu.find_children("LogoAnimation", "AnimationPlayer", true, false)
	eq(players.size(), 1, "one AnimationPlayer on the logo")
	if players.size() == 1:
		var ap := players[0] as AnimationPlayer
		check(ap.has_animation(&"idle"), "idle animation exists")
		check(ap.is_playing(), "idle animation is playing")
	menu.queue_free()

## The instructor's brief: screens must exist as Godot scenes (.tscn) that open in the editor.
func test_screens_are_godot_scenes() -> void:
	var ids := [&"boot", &"main_menu", &"character_select", &"level_select", &"results", &"settings", &"profile", &"lobby", &"ai_chat"]
	for id in ids:
		var path := "res://ui/scenes/%s.tscn" % id
		check(ResourceLoader.exists(path), "%s exists" % path)
		var packed := load(path) as PackedScene
		check(packed != null, "%s loads as a PackedScene" % path)
		if packed == null:
			continue
		var node := packed.instantiate()
		check(node.get_child_count() > 0, "%s has a node tree" % path)
		check(node.get_script() == load(Router.SCREENS[id]), "%s runs its screen script" % path)
		var routed := Router.make_screen(id)
		check(routed.scene_file_path == path, "Router loads %s from the scene" % id)
		routed.free()
		node.free()
	for view in ["lobby_lan", "lobby_online", "lobby_signin", "profile_auth"]:
		check(load("res://ui/scenes/views/%s.tscn" % view) is PackedScene, "view scene %s loads" % view)

