
extends Node
## HTTP client - Role 2 Backend Integration.

const SETTINGS := preload("res://ui/services/settings_store.gd")
const MOCK := preload("res://ui/services/mock_data.gd")

const PLAYER_PATH := "user://player_identity.cfg"

var _identity_path := PLAYER_PATH

signal players_loaded(players: Array)
signal room_recorded(room: Dictionary)
signal request_failed(message: String)

signal player_created(player: Dictionary)
signal race_result_saved(result: Dictionary)
signal race_results_loaded(results: Array)
signal best_time_loaded(best_time: float)

var _http: HTTPRequest
var _pending := ""

var player_id: String = ""
var player_token: String = ""
var player_name: String = ""
var _identity_backend_url: String = ""


func _ready() -> void:

	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_completed)

	_load_player_identity()


func using_mock() -> bool:

	return bool(SETTINGS.load_settings().use_mock)


func mock_players() -> Array:

	return MOCK.players()


func _backend_url() -> String:

	return str(
		SETTINGS.load_settings().backend_url
	).trim_suffix("/")


# ==========================================
# Player Identity Persistence
# ==========================================

func _clear_player_identity() -> void:

	player_id = ""
	player_token = ""
	player_name = ""
	_identity_backend_url = ""


func _save_player_identity() -> void:

	var cfg := ConfigFile.new()

	cfg.set_value("player", "id", player_id)
	cfg.set_value("player", "token", player_token)
	cfg.set_value("player", "name", player_name)
	cfg.set_value(
		"player",
		"backend_url",
		_identity_backend_url
	)

	var error := cfg.save(_identity_path)

	if error != OK:

		request_failed.emit(
			"Could not save player identity."
		)

	else:

		print("Player identity saved: ", player_name)


func _load_player_identity() -> void:

	_clear_player_identity()

	var cfg := ConfigFile.new()

	if cfg.load(_identity_path) != OK:
		return

	player_id = str(
		cfg.get_value("player", "id", "")
	)

	player_token = str(
		cfg.get_value("player", "token", "")
	)

	player_name = str(
		cfg.get_value("player", "name", "")
	)

	_identity_backend_url = str(
		cfg.get_value("player", "backend_url", "")
	)

	if not has_player():

		_clear_player_identity()

		return

	print("Saved player identity loaded: ", player_name)


func has_player() -> bool:

	return (
		not player_id.is_empty()
		and not player_token.is_empty()
		and _identity_backend_url == _backend_url()
	)


# ==========================================
# Single Player Registration
# ==========================================

func ensure_player() -> bool:

	if using_mock():
		return false

	# Restore single-player identity.
	if _identity_path != PLAYER_PATH:

		_identity_path = PLAYER_PATH

		_load_player_identity()

	if has_player():
		return true

	var settings: Dictionary = SETTINGS.load_settings()

	var name := str(
		settings.get("player_name", "Player")
	).strip_edges()

	if name.is_empty():
		name = "Player"

	var player: Dictionary = await create_player(name)

	return not player.is_empty()


# ==========================================
# Multiplayer Player Registration
# ==========================================

func ensure_multiplayer_player(
	racer_name: String
) -> bool:

	if using_mock():
		return false

	var clean_name := racer_name.strip_edges()

	if clean_name.is_empty():
		clean_name = "Player"

	# Separate identity for each player and backend.
	var identity_key := (
		_backend_url() + "|" + clean_name
	).sha256_text()

	_identity_path = (
		"user://player_%s.cfg" % identity_key
	)

	_load_player_identity()

	if has_player() and player_name == clean_name:

		print(
			"Multiplayer identity loaded: ",
			player_name
		)

		return true

	_clear_player_identity()

	var player: Dictionary = await create_player(
		clean_name
	)

	if player.is_empty():

		print("Multiplayer registration failed.")

		return false

	print(
		"Multiplayer player registered: ",
		player_name
	)

	return true


# ==========================================
# Existing Players and Rooms
# ==========================================

func load_players() -> void:

	if using_mock():

		players_loaded.emit(MOCK.players())

		return

	_send(
		HTTPClient.METHOD_GET,
		"/api/players",
		{},
		"players"
	)


func create_room(host_name: String) -> void:

	if using_mock():

		room_recorded.emit(MOCK.room(host_name))

		return

	_send(
		HTTPClient.METHOD_POST,
		"/api/rooms",
		{
			"name": "%s lobby" % host_name.strip_edges(),
			"host_name": host_name
		},
		"room"
	)


# ==========================================
# Create Player
# ==========================================

func create_player(name: String) -> Dictionary:

	var server_url := _backend_url()

	var response: Dictionary = await _race_request(
		HTTPClient.METHOD_POST,
		"/api/players",
		{"name": name},
		false
	)

	var player: Dictionary = response.get(
		"player",
		{}
	)

	if player.is_empty():
		return {}

	player_id = str(
		player.get("id", "")
	)

	player_token = str(
		player.get("token", "")
	)

	player_name = str(
		player.get("name", name)
	)

	_identity_backend_url = server_url

	if not has_player():

		request_failed.emit(
			"Invalid player identity."
		)

		return {}

	_save_player_identity()

	player_created.emit(player)

	print(
		"Backend player created: ",
		player_name
	)

	return player


# ==========================================
# Save Race Result
# ==========================================

func save_race_result(
	results: Dictionary
) -> Dictionary:

	if not has_player():

		request_failed.emit(
			"Player has not been registered."
		)

		return {}

	var payload := {
		"player_id": player_id,
		"level": str(
			results.get("level", "Level1")
		),
		"time": float(
			results.get("time", 0.0)
		),
		"rings": int(
			results.get("rings", 0)
		),
		"lives": int(
			results.get("lives", 0)
		),
		"completed": bool(
			results.get("completed", false)
		)
	}

	var response: Dictionary = await _race_request(
		HTTPClient.METHOD_POST,
		"/api/race-results",
		payload
	)

	var result: Dictionary = response.get(
		"result",
		{}
	)

	if result.is_empty():
		return {}

	race_result_saved.emit(result)

	print("Race result saved successfully.")

	print("Player: ", player_name)

	print(
		"Best time: ",
		result.get("best_time", -1.0)
	)

	return result


# ==========================================
# Load Race Results
# ==========================================

func load_race_results() -> Array:

	if not has_player():

		request_failed.emit(
			"Player has not been registered."
		)

		return []

	var response: Dictionary = await _race_request(
		HTTPClient.METHOD_GET,
		"/api/race-results/" + player_id.uri_encode(),
		{}
	)

	if not response.has("results"):
		return []

	var results: Array = response["results"]

	race_results_loaded.emit(results)

	print(
		"Race results loaded: ",
		results.size()
	)

	return results


# ==========================================
# Load Best Time
# ==========================================

func load_best_time() -> float:

	if not has_player():

		request_failed.emit(
			"Player has not been registered."
		)

		return -1.0

	var response: Dictionary = await _race_request(
		HTTPClient.METHOD_GET,
		"/api/best-time/" + player_id.uri_encode(),
		{}
	)

	if not response.has("best_time"):
		return -1.0

	var best_time: float = float(
		response["best_time"]
	)

	best_time_loaded.emit(best_time)

	print("Best time loaded: ", best_time)

	return best_time


# ==========================================
# Dedicated HTTP Request
# ==========================================

func _race_request(
	method: int,
	path: String,
	body: Dictionary,
	use_token: bool = true
) -> Dictionary:

	if using_mock():

		request_failed.emit(
			"Mock mode is enabled."
		)

		return {}

	var request := HTTPRequest.new()

	request.timeout = 10.0

	add_child(request)

	var url := _backend_url() + path

	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json"
	])

	if use_token and has_player():

		headers.append(
			"X-Player-Token: " + player_token
		)

	var payload := ""

	if method != HTTPClient.METHOD_GET:

		payload = JSON.stringify(body)

	var error := request.request(
		url,
		headers,
		method,
		payload
	)

	if error != OK:

		request.queue_free()

		request_failed.emit(
			"Backend unavailable: " + error_string(error)
		)

		return {}

	var response: Array = await request.request_completed

	request.queue_free()

	var result: int = int(response[0])

	var code: int = int(response[1])

	var response_body: PackedByteArray = response[3]

	if result != HTTPRequest.RESULT_SUCCESS:

		request_failed.emit("HTTP request failed.")

		return {}

	if code < 200 or code >= 300:

		request_failed.emit(
			"Backend returned HTTP %d." % code
		)

		print("Backend request failed: ", code)

		return {}

	var parsed = JSON.parse_string(
		response_body.get_string_from_utf8()
	)

	if typeof(parsed) != TYPE_DICTIONARY:

		request_failed.emit(
			"Unexpected backend response."
		)

		return {}

	return parsed


# ==========================================
# Existing HTTP Requests
# ==========================================

func _send(
	method: int,
	path: String,
	body: Dictionary,
	kind: String
) -> void:

	if not _pending.is_empty() or _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:

		request_failed.emit(
			"Backend request already in progress."
		)

		_fallback(kind, body)

		return

	_pending = kind

	var url := _backend_url() + path

	var payload := JSON.stringify(body) if method != HTTPClient.METHOD_GET else ""

	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json"
	])

	if has_player():

		headers.append(
			"X-Player-Token: " + player_token
		)

	var error := _http.request(
		url,
		headers,
		method,
		payload
	)

	if error != OK:

		_pending = ""

		request_failed.emit(
			"Backend unavailable (%s)." % error_string(error)
		)

		_fallback(kind, body)


func _on_completed(
	result: int,
	code: int,
	_headers: PackedStringArray,
	body: PackedByteArray
) -> void:

	var kind := _pending

	_pending = ""

	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:

		request_failed.emit(
			"Backend returned %d. Showing offline data." % code
		)

		_fallback(kind, {})

		return

	var parsed = JSON.parse_string(
		body.get_string_from_utf8()
	)

	if kind == "players" and typeof(parsed) == TYPE_DICTIONARY:

		players_loaded.emit(
			parsed.get("players", [])
		)

	elif kind == "room" and typeof(parsed) == TYPE_DICTIONARY:

		room_recorded.emit(
			parsed.get("room", parsed)
		)

	else:

		request_failed.emit(
			"Unexpected backend payload."
		)

		_fallback(kind, {})


func _fallback(
	kind: String,
	body: Dictionary
) -> void:

	if kind == "players":

		players_loaded.emit(
			MOCK.players()
		)

	elif kind == "room":

		room_recorded.emit(
			MOCK.room(
				str(body.get("host_name", "Player"))
			)
		)
