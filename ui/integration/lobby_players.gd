extends RefCounted
## Converts NetworkManager.players (peer_id -> {name, ready}) into the player
## Dictionary format of docs/INTEGRATION.md, used by the lobby and the HUD.


static func for_ui() -> Array:
	var local_id := NetworkManager.multiplayer.get_unique_id()
	var ids: Array = NetworkManager.players.keys()
	ids.sort()
	var result: Array = []
	for i in ids.size():
		var id: int = ids[i]
		var player: Dictionary = NetworkManager.players[id]
		result.append({
			"id": id,
			"name": str(player.name),
			"avatar": i % 4,
			"is_host": id == 1,
			"is_ready": bool(player.ready),
			"is_local": id == local_id,
			"connection": "connected",
		})
	return result
