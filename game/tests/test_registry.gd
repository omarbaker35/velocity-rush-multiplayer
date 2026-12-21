extends TestCase

func test_characters_are_mechanically_distinct() -> void:
	var b := Registry.character(&"bolt")
	var u := Registry.character(&"umbra")
	check(b.ability_kind != u.ability_kind, "different abilities")
	check(b.can_charge_roll != u.can_charge_roll, "charge roll is Bolt-only")
	var diffs := 0
	for prop in ["accel", "top_speed", "air_accel", "gravity", "jump_velocity", "friction", "brake"]:
		if not is_equal_approx(float(b.get(prop)), float(u.get(prop))):
			diffs += 1
	check(diffs >= 6, "movement stats differ in >= 6 parameters (got %d)" % diffs)
	check(b.rating_accel() > u.rating_accel(), "Bolt accelerates faster")
	check(u.rating_control() > b.rating_control(), "Umbra has more air control")

func test_levels_parse_and_have_required_markers() -> void:
	for info in Registry.levels():
		var lv: Level = await make_level(info.id)
		var s := lv.summary
		gt(s["rings"], 30, "%s rings" % info.id)
		gt(s["checkpoints"], 0, "%s checkpoints" % info.id)
		gt(s["goal_x"], s["start"].x + 3000.0, "%s course length" % info.id)
		check(lv.terrain.get_used_cells().size() > 500, "%s has terrain" % info.id)
		lv.queue_free()
		await get_tree().process_frame

func test_level_unlock_chain() -> void:
	var ids := Registry.levels().map(func(l: LevelInfo) -> StringName: return l.id)
	eq(ids[0], &"shores_1")
	for l in Registry.levels():
		if l.unlock_after != &"":
			check(Registry.has_level(l.unlock_after), "%s unlock_after exists" % l.id)
