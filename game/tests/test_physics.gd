extends TestCase
## Movement-system tests run against the real Solar Shores terrain at the start line (flat ground).

var lv: Level

func before_each() -> void:
	lv = await make_level(&"shores_1")

func after_each() -> void:
	lv.queue_free()
	await get_tree().process_frame

func run(p: Player, bits: int, ticks: int) -> void:
	for i in ticks:
		p.simulate(bits)

func test_accelerates_to_top_speed_and_stops() -> void:
	var p: Player = await spawn(lv, &"bolt")
	settle(p)
	check(p.is_on_floor(), "standing on the start line")
	run(p, InputFrame.RIGHT, 50)
	near(p.ground_speed, p.stats.top_speed, 1.0, "reaches but does not exceed top speed")
	run(p, 0, 60)
	near(p.ground_speed, 0.0, 0.01, "friction brings the player to rest")

func test_jump_height_matches_stats() -> void:
	var p: Player = await spawn(lv, &"bolt")
	settle(p)
	var y0 := p.global_position.y
	var min_y := y0
	for i in 70:
		p.simulate(InputFrame.JUMP)
		min_y = minf(min_y, p.global_position.y)
	var expected := p.stats.jump_velocity * p.stats.jump_velocity / (2.0 * p.stats.gravity)
	near(y0 - min_y, expected, expected * 0.08, "full jump height")
	check(p.is_on_floor(), "lands again")
	check(not p.jumping, "jump state cleared on landing")

func test_variable_jump_height() -> void:
	var p: Player = await spawn(lv, &"bolt")
	settle(p)
	var y0 := p.global_position.y
	var min_y := y0
	for i in 70:
		p.simulate(InputFrame.JUMP if i < 3 else 0)
		min_y = minf(min_y, p.global_position.y)
	var full := p.stats.jump_velocity * p.stats.jump_velocity / (2.0 * p.stats.gravity)
	lt(y0 - min_y, full * 0.5, "tap jump is much lower than a held jump")

func test_bolt_charge_roll_launches() -> void:
	var p: Player = await spawn(lv, &"bolt")
	settle(p)
	var seq := [InputFrame.DOWN, InputFrame.DOWN | InputFrame.JUMP, InputFrame.DOWN, InputFrame.DOWN | InputFrame.JUMP, InputFrame.DOWN, InputFrame.DOWN | InputFrame.JUMP, InputFrame.DOWN]
	for b in seq:
		p.simulate(b)
	check(p.charging, "charging while holding down")
	p.simulate(0)
	check(p.rolling, "released into a roll")
	gt(absf(p.ground_speed), p.stats.charge_base, "launch speed exceeds base charge")

func test_umbra_cannot_charge_roll() -> void:
	var p: Player = await spawn(lv, &"umbra")
	settle(p)
	p.simulate(InputFrame.DOWN)
	p.simulate(InputFrame.DOWN | InputFrame.JUMP)
	check(not p.charging, "Umbra has no charge roll")
	check(p.jumping, "Umbra jumps instead")

func test_bolt_boost_exceeds_top_speed() -> void:
	var p: Player = await spawn(lv, &"bolt")
	settle(p)
	p.energy = p.stats.energy_max
	run(p, InputFrame.RIGHT | InputFrame.ABILITY, 40)
	check(p.boosting, "boosting while holding ability")
	gt(p.ground_speed, p.stats.top_speed * 1.3, "boost speed")
	lt(p.energy, p.stats.energy_max, "boost drains energy")

func test_boost_requires_energy() -> void:
	var p: Player = await spawn(lv, &"bolt")
	settle(p)
	p.energy = 0.0
	run(p, InputFrame.RIGHT | InputFrame.ABILITY, 20)
	check(not p.boosting, "no boost without energy")

func test_umbra_rift_dash_distance_and_air_limit() -> void:
	var p: Player = await spawn(lv, &"umbra")
	settle(p)
	p.energy = p.stats.energy_max
	var x0 := p.global_position.x
	p.simulate(InputFrame.ABILITY | InputFrame.RIGHT)
	check(p.dashing, "dash started")
	check(p.is_invulnerable(), "invulnerable while dashing")
	var ticks := int(ceil(p.stats.dash_time / Player.DT))
	run(p, 0, ticks)
	var d := p.global_position.x - x0
	near(d, p.stats.dash_speed * p.stats.dash_time, p.stats.dash_speed * p.stats.dash_time * 0.15, "dash distance")
	var expected_energy := minf(p.stats.energy_max - p.stats.dash_cost + p.rings * p.stats.energy_per_ring, p.stats.energy_max)
	near(p.energy, expected_energy, 2.0, "dash cost (net of rings collected mid-dash)")
	# One air dash per jump
	run(p, 0, 40)
	p.energy = p.stats.energy_max
	p.simulate(InputFrame.JUMP)
	run(p, InputFrame.JUMP, 5)
	p.simulate(InputFrame.ABILITY | InputFrame.UP)
	check(p.air_dash_used, "air dash consumed")
	run(p, 0, 15)
	var e := p.energy
	p.simulate(InputFrame.ABILITY | InputFrame.UP)
	check(not p.dashing or p.energy >= e, "second air dash refused")

func test_landing_preserves_momentum() -> void:
	var p: Player = await spawn(lv, &"bolt")
	settle(p)
	p.global_position += Vector2(0, -60)
	p.velocity = Vector2(820, 250)
	p.force_air = 1
	for i in 30:
		p.simulate(InputFrame.RIGHT)
		if p.is_on_floor():
			break
	check(p.is_on_floor(), "landed")
	gt(p.ground_speed, 760.0, "horizontal momentum kept above top speed after landing")

func test_spring_launch_goes_airborne() -> void:
	var p: Player = await spawn(lv, &"bolt")
	settle(p)
	var y0 := p.global_position.y
	p.launch(Vector2(0, -950))
	run(p, 0, 10)
	check(not p.is_on_floor(), "airborne after spring")
	lt(p.global_position.y, y0 - 60.0, "rose after spring")

func test_ring_collection() -> void:
	var p: Player = await spawn(lv, &"bolt")
	var ring: Ring = lv.rings[0]
	p.global_position = ring.global_position + Vector2(0, 20)
	p.simulate(0)
	eq(p.rings, 1, "ring counted")
	check(ring.collected, "ring marked collected")
	p.simulate(0)
	eq(p.rings, 1, "ring cannot be collected twice")

func test_hit_loses_health_and_rings_then_invulnerable() -> void:
	var p: Player = await spawn(lv, &"bolt")
	settle(p)
	p.rings = 15
	p.take_hit(p.global_position + Vector2(20, 0))
	eq(p.health, Player.MAX_HEALTH - 1, "health lost")
	eq(p.rings, 5, "ring penalty")
	check(p.is_invulnerable(), "mercy invulnerability")
	p.take_hit(p.global_position)
	eq(p.health, Player.MAX_HEALTH - 1, "no damage while invulnerable")
	lt(p.velocity.x, 0.0, "knocked away from the hazard")

func test_death_and_respawn_at_checkpoint() -> void:
	var p: Player = await spawn(lv, &"bolt")
	settle(p)
	var cp := p.global_position + Vector2(200, 0)
	p.reach_checkpoint(0, cp)
	var lives := p.lives
	p.die()
	check(p.dead, "dead")
	eq(p.lives, lives - 1, "life lost")
	run(p, 0, int(Player.RESPAWN_DELAY / Player.DT) + 2)
	check(not p.dead, "respawned")
	eq(p.global_position, cp, "at checkpoint")
	eq(p.health, Player.MAX_HEALTH, "health restored")

func test_falling_out_of_world_kills() -> void:
	var p: Player = await spawn(lv, &"bolt")
	p.global_position = Vector2(p.global_position.x, p.kill_y + 10.0)
	p.simulate(0)
	check(p.dead, "fell out of the world")

func test_characters_feel_different() -> void:
	var b: Player = await spawn(lv, &"bolt", null, 0)
	var u: Player = await spawn(lv, &"umbra", null, 1)
	settle(b)
	settle(u)
	run(b, InputFrame.RIGHT, 18)
	run(u, InputFrame.RIGHT, 18)
	gt(b.ground_speed, u.ground_speed + 50.0, "Bolt is quicker off the line")
	run(b, InputFrame.RIGHT, 50)
	run(u, InputFrame.RIGHT, 50)
	gt(u.ground_speed, b.ground_speed, "Umbra has the higher top speed")
