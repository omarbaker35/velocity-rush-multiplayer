extends TestCase
## Rewind/replay determinism (what client reconciliation relies on) and server input handling.

func _inputs(n: int, seed_value: int) -> PackedByteArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out := PackedByteArray()
	var cur := InputFrame.RIGHT
	for i in n:
		if i % 12 == 0:
			cur = InputFrame.RIGHT
			if rng.randf() < 0.35: cur |= InputFrame.JUMP
			if rng.randf() < 0.2: cur |= InputFrame.ABILITY
			if rng.randf() < 0.1: cur = InputFrame.DOWN | InputFrame.RIGHT
		out.append(cur)
	return out

func test_state_rewind_replay_is_deterministic() -> void:
	for char_id in [&"bolt", &"umbra"]:
		var lv: Level = await make_level(&"shores_1")
		var p: Player = await spawn(lv, char_id)
		settle(p)
		var inputs := _inputs(360, 7)
		var snapshot: Array = []
		var taken: Array = []
		lv.ring_taken.connect(func(id: int, _pl: Player) -> void: taken.append(lv.ring_by_id(id)))
		lv.enemy_taken.connect(func(id: int, _pl: Player) -> void: taken.append(lv.enemy_by_id(id)))
		var world_t0 := 0.0
		var trace_a: Array = []
		for i in inputs.size():
			if i >= 180:
				trace_a.append([p.global_position, p.ground_speed, p.is_on_floor(), p._flags(), p.energy, p.rings, p.velocity, p._floor_normal, p.get_floor_normal()])
			if i == 180:
				snapshot = p.get_state()
				taken.clear()
				world_t0 = lv.world_time
			lv.world_time += Player.DT
			lv.update_world()
			p.simulate(inputs[i])
		var final_a := p.global_position
		var speed_a := p.ground_speed
		for e in taken:
			e.restore()
		await get_tree().physics_frame
		lv.world_time = world_t0
		lv.update_world()
		p.set_state(snapshot)
		var reported := false
		for i in range(180, inputs.size()):
			var a: Array = trace_a[i - 180]
			if not reported and (a[0] as Vector2).distance_to(p.global_position) > 0.5:
				reported = true
				print("    first divergence at tick %d: A=%s B=%s | A=%s B=%s" % [i, a, [p.global_position, p.ground_speed, p.is_on_floor(), p._flags(), p.energy, p.rings, p.velocity, p._floor_normal, p.get_floor_normal()], trace_a[i - 181] if i > 180 else [], inputs[i]])
			lv.world_time += Player.DT
			lv.update_world()
			p.simulate(inputs[i])
		check(final_a.distance_to(p.global_position) < 1.0, "%s replay position diverged: %s vs %s" % [char_id, final_a, p.global_position])
		near(p.ground_speed, speed_a, 1.0, "%s replay speed" % char_id)
		lv.queue_free()
		await get_tree().process_frame

func test_server_slot_consumes_inputs_in_order_and_repeats_last() -> void:
	var s := MatchServer.PlayerSlot.new()
	s.inputs = {1: InputFrame.RIGHT, 2: InputFrame.JUMP, 4: InputFrame.LEFT}
	eq(s.get_bits(null), InputFrame.RIGHT)
	eq(s.get_bits(null), InputFrame.JUMP)
	eq(s.get_bits(null), InputFrame.JUMP, "missing seq 3 repeats last input")
	eq(s.acked, 2, "ack does not advance past a gap")

func test_server_input_validation_and_rate_limit() -> void:
	var ms := MatchServer.new()
	ms.state = Protocol.State.RACING
	var slot := MatchServer.PlayerSlot.new()
	slot.user_id = "u"
	slot.peer = 5
	slot.player = Player.new()
	ms.slots["u"] = slot
	ms.peer_to_user[5] = "u"
	slot.input_budget = 3.0
	ms.on_input(5, 4, PackedByteArray([1, 2, 1, 2]))
	eq(slot.inputs.size(), 3, "rate limited to the budget")
	ms.on_input(5, 10, PackedByteArray([1, 2, 3, 4, 5, 6]))
	eq(slot.inputs.size(), 3, "oversized packet ignored")
	ms.on_input(99, 11, PackedByteArray([1]))
	eq(slot.inputs.size(), 3, "unknown peer ignored")
	slot.input_budget = 10.0
	ms.on_input(5, 2, PackedByteArray([2]))
	check(not slot.inputs.has(2) or slot.inputs.size() == 3, "stale sequence ignored")
	slot.player.free()
	ms.free()

## Regression: after a reconnect the client restarts its input sequence at 1 while the server is
## still expecting ~600. The server must adopt the new sequence instead of discarding every input.
func test_server_adopts_restarted_input_sequence() -> void:
	var ms := MatchServer.new()
	ms.state = Protocol.State.RACING
	var slot := MatchServer.PlayerSlot.new()
	slot.user_id = "u"
	slot.peer = 7
	slot.player = Player.new()
	slot.resync = false
	slot.next_seq = 640
	slot.input_budget = 10.0
	ms.slots["u"] = slot
	ms.peer_to_user[7] = "u"
	ms.on_input(7, 630, PackedByteArray([1]))
	eq(slot.inputs.size(), 0, "slightly old input is still ignored")
	ms.on_input(7, 3, PackedByteArray([1, 2, 1]))
	eq(slot.next_seq, 1, "restarted sequence adopted")
	eq(slot.inputs.size(), 3, "new inputs accepted")
	eq(slot.get_bits(slot.player), 1, "consumed in order")
	eq(slot.acked, 1, "ack follows the new sequence")
	slot.player.free()
	ms.free()
