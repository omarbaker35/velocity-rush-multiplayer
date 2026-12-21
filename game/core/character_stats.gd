class_name CharacterStats
extends Resource
## All per-character tuning. Designers edit data/characters/*.tres; movement code never hardcodes values.
## Licensing hook: assign `sprite_frames` (animations: idle, run, sprint, jump, roll, hurt, ability)
## to replace the procedural renderer with licensed or commissioned art.

@export var id: StringName = &"bolt"
@export var display_name: String = "Bolt"
@export var species: String = ""
@export var tagline: String = ""
@export_multiline var description: String = ""
@export_group("Look")
@export var primary_color: Color = Color("#087BFF")
@export var secondary_color: Color = Color("#FFFFFF")
@export var accent_color: Color = Color("#FFD700")
@export var trail_color: Color = Color("#00D9FF")
@export var ear_style: int = 0 ## 0 = long rabbit ears, 1 = tufted lynx ears
@export var sprite_frames: SpriteFrames
@export_group("Ground")
@export var accel: float = 900.0
@export var brake: float = 2600.0
@export var friction: float = 900.0
@export var top_speed: float = 640.0
@export var max_speed: float = 1500.0
@export var slope_factor: float = 900.0
@export_group("Air")
@export var air_accel: float = 900.0
@export var air_drag: float = 0.985
@export var gravity: float = 1500.0
@export var jump_velocity: float = 640.0
@export var jump_cut: float = 0.45
@export var max_fall_speed: float = 1200.0
@export var coyote_time: float = 0.09
@export var jump_buffer: float = 0.12
@export_group("Rolling")
@export var roll_min_speed: float = 120.0
@export var roll_friction: float = 220.0
@export var roll_brake: float = 900.0
@export var roll_slope_down: float = 1500.0
@export var roll_slope_up: float = 450.0
@export var can_charge_roll: bool = true
@export var charge_base: float = 750.0
@export var charge_per_tap: float = 120.0
@export var charge_max: float = 1250.0
@export_group("Ability")
@export var ability_kind: StringName = &"boost" ## &"boost" or &"rift_dash"
@export var ability_name: String = "Overdrive Boost"
@export_multiline var ability_description: String = ""
@export var energy_max: float = 100.0
@export var energy_per_ring: float = 5.0
@export var energy_regen_per_sec: float = 4.0
@export var boost_speed: float = 980.0
@export var boost_drain_per_sec: float = 32.0
@export var boost_min_energy: float = 15.0
@export var dash_speed: float = 1150.0
@export var dash_time: float = 0.17
@export var dash_cost: float = 30.0
@export var dash_cooldown: float = 0.55
@export var dash_carry: float = 0.75

## 1–10 ratings derived from the real numbers so the UI can never lie about a character.
func rating_speed() -> int:
	return clampi(roundi(remap(top_speed, 450.0, 800.0, 1.0, 10.0)), 1, 10)

func rating_accel() -> int:
	return clampi(roundi(remap(accel, 500.0, 1100.0, 1.0, 10.0)), 1, 10)

func rating_control() -> int:
	return clampi(roundi(remap(air_accel, 600.0, 1300.0, 1.0, 10.0)), 1, 10)

func rating_jump() -> int:
	var h := jump_velocity * jump_velocity / (2.0 * gravity)
	return clampi(roundi(remap(h, 100.0, 170.0, 1.0, 10.0)), 1, 10)
