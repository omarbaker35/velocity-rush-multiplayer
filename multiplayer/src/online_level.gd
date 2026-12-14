
extends Node2D

const PLAYER := preload("res://scenes/player/PlaceholderPlayer.tscn")
const Ring := preload("res://scripts/levels/ring.gd")

const FALL_MARGIN := 200.0

const CHECKPOINT_POSITIONS := [
	Vector2(450, 480),
	Vector2(1550, 430),
	Vector2(2700, 450),
	Vector2(3800, 400)
]

const RING_POSITIONS := [
	Vector2(200, 510),
	Vector2(260, 510),
	Vector2(320, 510),
	Vector2(380, 510),
	Vector2(440, 510),
	Vector2(600, 445),
	Vector2(660, 445),
	Vector2(720, 445),
	Vector2(780, 445),
	Vector2(840, 445)
]

@onready var map: DemoLevel = $Map
@onready var players_root: Node2D = $Players
@onready var spawner: MultiplayerSpawner = $Spawner

var _finish_x: float = 0.0
var _race_completed: bool = false


func _ready() -> void:

	spawner.spawn_function = _create_player

	map.camera.manual_control = false
	map.camera.position_smoothing_enabled = true
	map.camera.position_smoothing_speed = 5.0
	map.camera.make_current()

	_finish_x = map.get_level_rect().end.x - 128.0

	# Create identical objects on all peers.
	_spawn_rings()
	_spawn_checkpoint_markers()
	_spawn_finish_line()

	if not multiplayer.is_server():
		return

	NetworkManager.players_changed.connect(_remove_leavers)

	var x := 96.0

	for id: int in NetworkManager.players:

		spawner.spawn({
			"id": id,
			"name": NetworkManager.players[id].name,
			"x": x
		})

		x += 32.0


# ==========================================
# Player spawning
# ==========================================

func _create_player(data: Dictionary) -> Node:

	var player := PLAYER.instantiate()

	player.name = str(data.id)
	player.peer_id = data.id
	player.display_name = data.name

	var spawn_position := Vector2(data.x, 480.0)

	player.position = spawn_position

	player.set_meta(
		"spawn_position",
		spawn_position
	)

	return player


# ==========================================
# Rings
# ==========================================

func _spawn_rings() -> void:

	for i in range(RING_POSITIONS.size()):

		var ring := Ring.new()

		ring.name = "Ring_%d" % i
		ring.position = RING_POSITIONS[i]
		ring.multiplayer_ring = true

		add_child(ring)

	print("Multiplayer rings created.")


# ==========================================
# Host gameplay
# ==========================================

func _physics_process(_delta: float) -> void:

	if not multiplayer.is_server():
		return

	if _race_completed:
		return

	var fall_limit_y := (
		map.get_level_rect().end.y + FALL_MARGIN
	)

	for player in players_root.get_children():

		if not player is CharacterBody2D:
			continue

		if player.eliminated or player.race_finished:
			continue

		if player.global_position.y > fall_limit_y:

			_handle_player_fall(player)

			continue

		_update_checkpoint(player)

		if player.position.x >= _finish_x:

			if player.is_on_floor():

				_handle_player_finish(player)

	_check_race_completed()


# ==========================================
# Checkpoints
# ==========================================

func _spawn_checkpoint_markers() -> void:

	for i in range(CHECKPOINT_POSITIONS.size()):

		var marker := Node2D.new()

		marker.name = "Checkpoint_%d" % i
		marker.position = CHECKPOINT_POSITIONS[i]

		var pole := Line2D.new()

		pole.width = 4.0
		pole.default_color = Color.WHITE

		pole.add_point(Vector2(0, 0))
		pole.add_point(Vector2(0, -65))

		marker.add_child(pole)

		var flag := Line2D.new()

		flag.width = 12.0
		flag.default_color = Color.GREEN

		flag.add_point(Vector2(0, -58))
		flag.add_point(Vector2(30, -58))

		marker.add_child(flag)

		var label := Label.new()

		label.text = "CHECKPOINT %d" % (i + 1)
		label.position = Vector2(-45, -95)

		marker.add_child(label)

		add_child(marker)


func _update_checkpoint(player) -> void:

	if not player.is_on_floor():
		return

	for i in range(CHECKPOINT_POSITIONS.size()):

		if i <= player.checkpoint_index:
			continue

		var checkpoint_position: Vector2 = (
			CHECKPOINT_POSITIONS[i]
		)

		if player.position.distance_to(checkpoint_position) < 65.0:

			player.checkpoint_index = i

			player.set_meta(
				"spawn_position",
				player.global_position
			)

			print(
				"Player ",
				player.peer_id,
				" reached checkpoint ",
				i + 1
			)


# ==========================================
# Lives and Respawn
# ==========================================

func _handle_player_fall(player) -> void:

	player.lives = maxi(player.lives - 1, 0)

	player.rings = 0

	print(
		"Player ",
		player.peer_id,
		" lost a life. Remaining: ",
		player.lives
	)

	if player.lives <= 0:

		player.eliminate_player()

		print("GAME OVER: ", player.display_name)

		return

	var respawn_position: Vector2 = player.get_meta(
		"spawn_position",
		Vector2(96, 480)
	)

	player.respawn_at(respawn_position)


# ==========================================
# Finish line
# ==========================================

func _spawn_finish_line() -> void:

	var rect := map.get_level_rect()

	var ground_y: float = rect.end.y

	var cell_x := floori(
		_finish_x / DemoLevel.TILE_SIZE
	)

	var used := map.ground.get_used_rect()

	for cell_y in range(used.position.y, used.end.y):

		var tile := map.ground.get_cell_tile_data(
			Vector2i(cell_x, cell_y)
		)

		if tile != null:

			ground_y = cell_y * DemoLevel.TILE_SIZE

			break

	var marker := Node2D.new()

	marker.name = "FinishLine"
	marker.position = Vector2(_finish_x, ground_y)

	var pole := Line2D.new()

	pole.width = 5.0
	pole.default_color = Color.WHITE

	pole.add_point(Vector2(0, 0))
	pole.add_point(Vector2(0, -100))

	marker.add_child(pole)

	for row in range(4):

		for column in range(6):

			var square := ColorRect.new()

			square.size = Vector2(10, 10)

			square.position = Vector2(
				column * 10,
				-100 + row * 10
			)

			square.color = Color.WHITE if (row + column) % 2 == 0 else Color.BLACK

			square.mouse_filter = Control.MOUSE_FILTER_IGNORE

			marker.add_child(square)

	var label := Label.new()

	label.text = "FINISH"
	label.position = Vector2(-25, -135)
	label.modulate = Color.GOLD

	marker.add_child(label)

	add_child(marker)


func _handle_player_finish(player) -> void:

	if player.race_finished or player.eliminated:
		return

	player.finish_player()

	print(
		"FINISH: ",
		player.display_name
	)


# ==========================================
# Race completion
# ==========================================

func _check_race_completed() -> void:

	if _race_completed:
		return

	var players := players_root.get_children()

	if players.is_empty():
		return

	for player in players:

		if not player.race_finished and not player.eliminated:
			return

	_race_completed = true

	print("MULTIPLAYER RACE COMPLETED")


# ==========================================
# Camera
# ==========================================

func _process(_delta: float) -> void:

	var local_id := multiplayer.get_unique_id()

	for player in players_root.get_children():

		if player.peer_id == local_id:

			if not player.eliminated:

				map.camera.global_position = player.global_position

			break


func _remove_leavers() -> void:

	for player in players_root.get_children():

		if not NetworkManager.players.has(player.peer_id):

			player.queue_free()
