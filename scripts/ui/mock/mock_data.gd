## *** MOCK DATA ONLY ***
## Fake players / results used to test the UI without the real game or network.
## Every name starts with "Mock" so it is easy to spot if it ever leaks into a build.
class_name MockData
extends RefCounted


static func lobby_players(count: int = 2, local_index: int = 0) -> Array:
	var names := ["Ruaa", "MockBot_Zip", "MockBot_Dash", "MockBot_Nova"]
	var players := []
	for i in clampi(count, 1, 2):
		players.append({
			"id": i + 1,
			"name": names[i],
			"avatar": i,
			"is_host": i == 0,
			"is_ready": i % 2 == 0,
			"is_local": i == local_index,
			"connection": "lagging" if i == 3 else "connected",
			"ping_ms": 0 if i == local_index else 30 + i * 25,
		})
	return players


static func hud_opponents(count: int = 1) -> Array:
	var names := ["MockBot_Zip", "MockBot_Dash", "MockBot_Nova"]
	var opponents := []
	for i in clampi(count, 0, 1):
		opponents.append({
			"id": i + 2,
			"name": names[i],
			"avatar": i + 1,
			"rings": 10 + i * 7,
			"position": i + 2,
			"progress": 0.3 - i * 0.08,
			"finished": false,
			"connection": "connected",
		})
	return opponents


static func single_results() -> Dictionary:
	return {"completed": true, "time": 83.47, "rings": 57, "lives": 2, "best_time": 79.12}


static func multiplayer_results() -> Array:
	return [
		{"id": 2, "name": "MockBot_Zip", "avatar": 1, "time": 81.20, "rings": 40, "finished": true, "is_local": false},
		{"id": 1, "name": "Ruaa", "avatar": 0, "time": 79.85, "rings": 52, "finished": true, "is_local": true},
	]
