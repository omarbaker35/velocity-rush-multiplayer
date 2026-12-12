
extends Node2D

const Ring = preload("res://scripts/levels/ring.gd")
const SETTINGS = preload("res://ui/services/settings_store.gd")

@onready var _level: DemoLevel = $Level
@onready var _player: CharacterBody2D = $Player
@onready var _hud: RaceHUD = %HUD
@onready var _pause: PauseMenu = %Pause
@onready var _chat: CoachChat = %CoachChat

var _time: float = 0.0
var _rings: int = 0
var _lives: int = 3

var _spawn_position: Vector2
var _invincible_time: float = 0.0
var _game_finished: bool = false

# Backend integration
signal backend_initialized

var _backend_ready: bool = false
var _backend_initializing: bool = false
var _best_time: float = -1.0
var _player_name: String = "Player"

# Finish line
var _finish_x: float = 0.0

# Checkpoints
var _checkpoint_index: int = -1

var _checkpoint_positions: Array[Vector2] = [
	Vector2(450, 480),
	Vector2(1550, 430),
	Vector2(2700, 450),
	Vector2(3800, 400)
]

var _checkpoint_flags: Array[Line2D] = []


func _ready() -> void:
	# Configure player
	_spawn_position = _player.global_position

	var settings: Dictionary = SETTINGS.load_settings()

	_player_name = str(
		settings.get("player_name", "Player")
	).strip_edges()

	if _player_name.is_empty():
		_player_name = "Player"

	_player.display_name = _player_name
	_player.get_node("NameLabel").text = _player_name

	# Configure camera
	_level.camera.manual_control = false
	_level.camera.position_smoothing_enabled = true
	_level.camera.position_smoothing_speed = 5.0

	# Initialize HUD
	_hud.set_mode(UIRouter.Mode.SINGLE_PLAYER)

	_hud.set_local_player({
		"id": 1,
		"name": _player_name,
		"avatar": 0
	})

	_hud.set_rings(_rings)
	_hud.set_lives(_lives)

	# Connect UI signals
	_hud.coach_button_pressed.connect(_chat.toggle)

	_hud.pause_button_pressed.connect(
		func():
			if not _game_finished:
				_pause.open(false)
	)

	_pause.coach_pressed.connect(_chat.open)

	# Spawn collectible rings
	_spawn_rings()

	# Create hazard detector
	_setup_hazard_detector()

	# Create checkpoints
	_spawn_checkpoints()

	# Create finish line
	_spawn_finish_line()

	UIAudio.play_music("race")

	# Update GameState
	GameState.start_game()

	print("Real Gameplay Scene Loaded")

	# Connect to backend
	_initialize_backend()


# ==========================================
# Backend Integration
# ==========================================

func _initialize_backend() -> void:
	_backend_initializing = true

	print("Initializing backend connection...")

	_backend_ready = await ApiClient.ensure_player()

	if _backend_ready:
		_best_time = await ApiClient.load_best_time()

		print("Backend connected successfully.")
		print("Previous best time: ", _best_time)

	else:
		print("Backend unavailable. Playing offline.")

	_backend_initializing = false

	backend_initialized.emit()


func _save_and_show_results(completed: bool) -> void:
	var results: Dictionary = {
		"level": "Level1",
		"completed": completed,
		"time": _time,
		"rings": _rings,
		"lives": _lives,
		"best_time": _best_time
	}

	# Wait if player registration is still running
	if _backend_initializing:
		await backend_initialized

	results["best_time"] = _best_time

	# Save the result to the backend
	if _backend_ready:
		_hud.show_message(
			"SAVING RESULT...",
			Color.WHITE,
			2.0
		)

		var saved_result: Dictionary = await ApiClient.save_race_result(
			results
		)

		if not saved_result.is_empty():
			_best_time = float(
				saved_result.get("best_time", _best_time)
			)

			results["best_time"] = _best_time

			print("Race result saved to database.")
			print("Best time: ", _best_time)

		else:
			print("Race result could not be saved.")

	else:
		print("Offline mode: result not saved to backend.")

	# Show results even if the backend is unavailable
	UIRouter.show_results(results)


# ==========================================
# Gameplay
# ==========================================

func _process(delta: float) -> void:
	if _game_finished:
		return

	_time += delta

	_invincible_time = maxf(
		_invincible_time - delta, 0.0
	)

	# Follow player
	_level.camera.global_position = _player.global_position

	# Update HUD
	_hud.set_speed(absf(_player.velocity.x), 600.0)
	_hud.set_time(_time)

	var rect := _level.get_level_rect()

	var progress := clampf(
		(_player.position.x - rect.position.x)
		/ maxf(_finish_x - rect.position.x, 1.0),
		0.0,
		1.0
	)

	_hud.set_local_progress(progress)

	# Detect checkpoints
	_check_checkpoints()

	# Detect falling outside the map
	if _player.global_position.y > rect.end.y + 100.0:
		_lose_life()
		return

	# Detect race completion
	if _player.position.x >= _finish_x and _player.is_on_floor():
		_finish_race()


func _spawn_rings() -> void:
	var positions: Array[Vector2] = [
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

	for ring_position in positions:
		var ring = Ring.new()
		ring.position = ring_position
		ring.collected.connect(_on_ring_collected)
		add_child(ring)


func _on_ring_collected() -> void:
	if _game_finished:
		return

	_rings += 1
	_hud.set_rings(_rings)

	print("Rings collected: ", _rings)


# ==========================================
# Checkpoints
# ==========================================

func _spawn_checkpoints() -> void:
	for checkpoint_position in _checkpoint_positions:
		var marker := Node2D.new()
		marker.position = checkpoint_position

		var pole := Line2D.new()
		pole.width = 4.0
		pole.default_color = Color.WHITE
		pole.add_point(Vector2(0, 0))
		pole.add_point(Vector2(0, -65))

		marker.add_child(pole)

		var flag := Line2D.new()
		flag.width = 12.0
		flag.default_color = Color.GRAY
		flag.add_point(Vector2(0, -58))
		flag.add_point(Vector2(30, -58))

		marker.add_child(flag)

		var label := Label.new()
		label.text = "CHECKPOINT"
		label.position = Vector2(-45, -95)

		marker.add_child(label)

		_checkpoint_flags.append(flag)
		add_child(marker)


func _check_checkpoints() -> void:
	for i in range(_checkpoint_positions.size()):
		if i <= _checkpoint_index:
			continue

		var checkpoint_position := _checkpoint_positions[i]

		var distance := _player.position.distance_to(
			checkpoint_position
		)

		if distance < 65.0 and _player.is_on_floor():
			_activate_checkpoint(i)


func _activate_checkpoint(index: int) -> void:
	_checkpoint_index = index

	_spawn_position = _player.global_position

	_checkpoint_flags[index].default_color = Color.GREEN

	_hud.show_message(
		"CHECKPOINT!",
		Color.GREEN,
		1.5
	)

	UIAudio.play_sfx("confirm")

	print("Checkpoint reached: ", index + 1)
	print("Respawn position: ", _spawn_position)


# ==========================================
# Finish Line
# ==========================================

func _spawn_finish_line() -> void:
	var rect := _level.get_level_rect()

	_finish_x = rect.end.x - 128.0

	var ground_y: float = rect.end.y
	var cell_x := floori(_finish_x / DemoLevel.TILE_SIZE)
	var used := _level.ground.get_used_rect()

	for cell_y in range(used.position.y, used.end.y):
		var tile := _level.ground.get_cell_tile_data(
			Vector2i(cell_x, cell_y)
		)

		if tile != null:
			ground_y = cell_y * DemoLevel.TILE_SIZE
			break

	var marker := Node2D.new()
	marker.name = "FinishLine"
	marker.position = Vector2(_finish_x, ground_y)

	# Flag pole
	var pole := Line2D.new()
	pole.width = 5.0
	pole.default_color = Color.WHITE
	pole.add_point(Vector2(0, 0))
	pole.add_point(Vector2(0, -100))

	marker.add_child(pole)

	# Checkered finish flag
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

	print("Finish line created at X: ", _finish_x)


func _finish_race() -> void:
	if _game_finished:
		return

	_game_finished = true

	_pause.handle_escape_key = false

	_player.velocity = Vector2.ZERO
	_player.reset_boost()
	_player.set_physics_process(false)

	_hud.set_speed(0.0, 600.0)
	_hud.set_local_progress(1.0)

	_hud.show_message(
		"FINISH!",
		Color.GOLD,
		1.5
	)

	UIAudio.play_sfx("confirm")

	print("RACE COMPLETED!")
	print("Final time: ", _time)
	print("Final rings: ", _rings)
	print("Remaining lives: ", _lives)

	await get_tree().create_timer(2.0, false).timeout

	await _save_and_show_results(true)


# ==========================================
# Hazards
# ==========================================

func _setup_hazard_detector() -> void:
	var detector := Area2D.new()

	detector.name = "HazardDetector"
	detector.collision_layer = 0
	detector.collision_mask = TileQuery.HAZARD_COLLISION_LAYER_BIT

	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()

	rectangle.size = Vector2(30, 30)
	collision.shape = rectangle

	detector.add_child(collision)

	detector.body_shape_entered.connect(
		_on_hazard_entered
	)

	_player.add_child(detector)


func _on_hazard_entered(
	_body_rid: RID,
	body: Node2D,
	_body_shape_index: int,
	_local_shape_index: int
) -> void:
	if body is TileMapLayer:
		if body == _level.hazards:
			_lose_life.call_deferred()


# ==========================================
# Lives and Respawn
# ==========================================

func _lose_life() -> void:
	if _game_finished or _invincible_time > 0.0:
		return

	_invincible_time = 2.0

	_lives -= 1
	_rings = 0

	_hud.set_lives(_lives)
	_hud.set_rings(_rings)

	_hud.show_message(
		"LIFE LOST!",
		Color.RED,
		1.5
	)

	print("Lives remaining: ", _lives)

	_player.reset_boost()

	if _lives <= 0:
		_game_over()
		return

	# Respawn at the latest checkpoint
	_player.velocity = Vector2.ZERO
	_player.global_position = _spawn_position

	_level.camera.global_position = _player.global_position
	_level.camera.reset_smoothing()

	print("Respawned at: ", _spawn_position)


# ==========================================
# Game Over
# ==========================================

func _game_over() -> void:
	if _game_finished:
		return

	_game_finished = true

	_pause.handle_escape_key = false

	_player.velocity = Vector2.ZERO
	_player.set_physics_process(false)

	_hud.set_speed(0.0, 600.0)

	print("GAME OVER!")

	await _save_and_show_results(false)
