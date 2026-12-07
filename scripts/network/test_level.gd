extends Node2D
## Test arena: the host spawns one player per lobby entry and removes leavers.

const PLAYER := preload("res://scenes/player/PlaceholderPlayer.tscn")

@onready var players_root: Node2D = $Players
@onready var spawner: MultiplayerSpawner = $Spawner


func _ready() -> void:
	spawner.spawn_function = _create_player
	$HUD/LeaveButton.pressed.connect(NetworkManager.leave_game)
	if not multiplayer.is_server():
		return
	NetworkManager.players_changed.connect(_remove_leavers)
	var x := 200.0
	for id: int in NetworkManager.players:
		spawner.spawn({"id": id, "name": NetworkManager.players[id].name, "x": x})
		x += 150.0


## Runs on every peer with the data the host passed to spawn().
func _create_player(data: Dictionary) -> Node:
	var player := PLAYER.instantiate()
	player.name = str(data.id)
	player.peer_id = data.id
	player.display_name = data.name
	player.position = Vector2(data.x, 400.0)
	return player


func _remove_leavers() -> void:
	for player in players_root.get_children():
		if not NetworkManager.players.has(player.peer_id):
			player.queue_free()
