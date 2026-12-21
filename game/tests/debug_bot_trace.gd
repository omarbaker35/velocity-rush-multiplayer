extends TestCase
## Developer tool (not in the default suite): traces the bot through a level.
## godot --headless --path game -- --run-tests --suite-path=res://tests/debug_bot_trace.gd --level=shores_2 --char=bolt

func test_trace() -> void:
	var lid := StringName(str(GameConfig.get_arg("level", "shores_1")))
	var cid := StringName(str(GameConfig.get_arg("char", "bolt")))
	var lv: Level = await make_level(lid)
	var p: Player = await spawn(lv, cid, Drivers.BotDriver.new(1.0, 3))
	p.unlimited_lives = true
	lv.start_race()
	var last_x := 0.0
	var still := 0
	for i in 240 * 60:
		lv.step()
		if p.has_finished:
			print("finished at %s" % Scoring.format_time(p.finish_time_ms))
			return
		if absf(p.global_position.x - last_x) < 2.0:
			still += 1
		else:
			still = 0
		last_x = p.global_position.x
		if (i >= int(GameConfig.get_arg("from", "99999")) and i <= int(GameConfig.get_arg("to", "0"))) or i % 30 == 0 or (still > 0 and still % 20 == 0 and still < 200):
			print("t=%5d pos=(%6.0f,%5.0f) tile=(%d,%d) gs=%6.0f v=(%5.0f,%5.0f) floor=%s wall=%s roll=%s jump=%s bits=%d dead=%s" % [i, p.global_position.x, p.global_position.y, int(p.global_position.x / 32), int(p.global_position.y / 32), p.ground_speed, p.velocity.x, p.velocity.y, p.is_on_floor(), p.is_on_wall(), p.rolling, p.jumping, p.prev_bits, p.dead])
		if i % 600 == 0:
			await get_tree().process_frame
		if i > 60 * 40:
			break
