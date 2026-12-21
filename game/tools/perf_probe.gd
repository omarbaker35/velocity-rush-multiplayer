extends Node
## Dev tool: measures performance budgets.
##   godot --headless --path game -- --perf            server simulation cost (6 bots per level)
##   godot --path game -- --perf --render              client frame time on each level (vsync off)
## Prints PERF lines; exits 1 if a budget is exceeded.

const SERVER_TICKS := 1800          # 30 s of racing per level
const SERVER_BUDGET_US := 2000.0    # p99 per tick for one 6-player room (tick period is 16,667 µs)
const RENDER_SEC := 6.0
const RENDER_BUDGET_MS := 16.7      # p95 frame time: hold 60 fps for 95% of frames

func _ready() -> void:
	var ok: bool
	if GameConfig.has_flag("render"):
		ok = await _render()
	else:
		ok = await _server()
	get_tree().quit(0 if ok else 1)

func _server() -> bool:
	var ok := true
	for info in Registry.levels():
		var lv := Level.new()
		lv.setup(info, &"server")
		lv.set_physics_process(false)
		add_child(lv)
		await get_tree().physics_frame
		for i in 6:
			var p := lv.spawn_player(Registry.character(&"bolt" if i % 2 == 0 else &"umbra"), 10 + i, "B%d" % i, false, i, Drivers.BotDriver.new(0.8 + 0.04 * i, i + 1))
			p.input_enabled = true
		await get_tree().physics_frame
		lv.start_race()
		var times := PackedFloat32Array()
		for t in SERVER_TICKS:
			var t0 := Time.get_ticks_usec()
			lv.step()
			times.append(Time.get_ticks_usec() - t0)
		times.sort()
		var avg := 0.0
		for x in times:
			avg += x
		avg /= times.size()
		var p99 := times[int(times.size() * 0.99)]
		var rooms := int(16667.0 / maxf(avg, 1.0))
		print("PERF server %-9s avg %6.0f µs  p99 %6.0f µs  max %6.0f µs  → ~%d rooms/core at 60 Hz" % [info.id, avg, p99, times[-1], rooms])
		ok = ok and p99 <= SERVER_BUDGET_US
		lv.queue_free()
		await get_tree().process_frame
	return ok

func _render() -> bool:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var ok := true
	for info in Registry.levels():
		Router._busy = false
		Router.goto(&"game", {"mode": "solo", "level": info.id}, false)
		await get_tree().create_timer(4.0).timeout  # load + countdown; rivals start racing
		var frames := PackedFloat32Array()
		var cpu_render := 0.0
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		var end := Time.get_ticks_msec() + int(RENDER_SEC * 1000)
		var last := Time.get_ticks_usec()
		while Time.get_ticks_msec() < end:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			frames.append((now - last) / 1000.0)
			last = now
			cpu_render += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		frames.sort()
		var p95 := frames[int(frames.size() * 0.95)]
		var n := float(frames.size())
		print("PERF render %-9s median %5.2f ms  p95 %5.2f ms  (%d fps)  render-cpu %4.2f ms  draws %d  nodes %d" % [
			info.id, frames[frames.size() / 2], p95, int(1000.0 / frames[frames.size() / 2]), cpu_render / n,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		ok = ok and p95 <= RENDER_BUDGET_MS
	return ok
