extends Node
## Global signal bus. Systems emit here instead of holding references to each other.

# Gameplay
signal ring_collected(player_id: int, total: int)
signal player_hurt(player_id: int)
signal player_died(player_id: int)
signal player_respawned(player_id: int)
signal checkpoint_reached(player_id: int, index: int)
signal player_finished(player_id: int, time_ms: int)
signal enemy_destroyed(player_id: int)
signal race_countdown(seconds_left: int)
signal race_started
signal race_finished(results: Dictionary)
signal ability_used(player_id: int, ability: StringName)
signal camera_shake(strength: float, duration: float)

# Session / meta
signal auth_changed(logged_in: bool)
signal settings_changed
signal toast(message: String, kind: StringName)

# Networking
signal net_state_changed(state: StringName)
signal lobby_updated(lobby: Dictionary)
