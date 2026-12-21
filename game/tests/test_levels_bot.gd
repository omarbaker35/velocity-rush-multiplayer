extends TestCase
## Every stage must be completable by the CPU bot with both characters within the time limit.
## Also prints finish times, which are used to calibrate par times.

func test_all_levels_completable_by_bot() -> void:
	var fast := GameConfig.has_flag("fast")
	for info in Registry.levels():
		for char_id in [&"bolt", &"umbra"]:
			if fast and char_id == &"umbra":
				continue
			var lv: Level = await make_level(info.id)
			var bot := Drivers.BotDriver.new(1.0, 3)
			var p: Player = await spawn(lv, char_id, bot)
			lv.start_race()
			var max_ticks := int(240.0 * 60.0)
			var deaths := [0]
			p.died.connect(func(_pl: Player) -> void: deaths[0] += 1)
			p.unlimited_lives = true
			for i in max_ticks:
				lv.step()
				if p.has_finished:
					break
				if i % 600 == 0:
					await get_tree().process_frame
			var msg := "%s/%s finished=%s time=%s rings=%d deaths=%d x=%.0f/%.0f" % [info.id, char_id, p.has_finished,
				Scoring.format_time(p.finish_time_ms if p.has_finished else lv.race_time_ms()), p.rings, deaths[0], p.global_position.x, lv.summary["goal_x"]]
			print("    " + msg)
			check(p.has_finished, "bot could not finish: " + msg)
			lv.queue_free()
			await get_tree().process_frame
