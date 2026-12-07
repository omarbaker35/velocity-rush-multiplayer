extends RefCounted
## Offline roster used when the backend is not running.
## These rows are sample profiles, not live multiplayer peers.


static func players() -> Array:
	return [
		{"id": "mock-ruaa", "name": "Rua'a", "ready": true, "host": true},
		{"id": "mock-dalia", "name": "Dalia", "ready": false, "host": false},
		{"id": "mock-mumin", "name": "Mu'min", "ready": false, "host": false},
		{"id": "mock-omar", "name": "Omar", "ready": true, "host": false},
	]


static func room(host_name: String) -> Dictionary:
	var label := host_name.strip_edges()
	if label.is_empty():
		label = "Player"
	return {
		"id": "mock-room",
		"name": "%s lobby" % label,
		"status": "open",
		"max_players": 4,
	}
