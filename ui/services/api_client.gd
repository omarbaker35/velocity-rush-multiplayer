extends Node
## HTTP client for Dalia's backend. Falls back to mock data when offline or when
## settings.use_mock is true, so the UI can run on its own.

const SETTINGS := preload("res://ui/services/settings_store.gd")
const MOCK := preload("res://ui/services/mock_data.gd")

signal players_loaded(players: Array)
signal room_recorded(room: Dictionary)
signal request_failed(message: String)

var _http: HTTPRequest
var _pending := ""


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_completed)


func using_mock() -> bool:
	return bool(SETTINGS.load_settings().use_mock)


func mock_players() -> Array:
	return MOCK.players()


func load_players() -> void:
	if using_mock():
		players_loaded.emit(MOCK.players())
		return
	_send(HTTPClient.METHOD_GET, "/api/players", {}, "players")


func create_room(host_name: String) -> void:
	if using_mock():
		room_recorded.emit(MOCK.room(host_name))
		return
	_send(HTTPClient.METHOD_POST, "/api/rooms", {
		"name": "%s lobby" % host_name.strip_edges(),
		"host_name": host_name,
	}, "room")


func _send(method: int, path: String, body: Dictionary, kind: String) -> void:
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		request_failed.emit("Backend request already in progress.")
		_fallback(kind, body)
		return
	_pending = kind
	var settings: Dictionary = SETTINGS.load_settings()
	var url := str(settings.backend_url).trim_suffix("/") + path
	var payload := JSON.stringify(body) if method != HTTPClient.METHOD_GET else ""
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var error := _http.request(url, headers, method, payload)
	if error != OK:
		_pending = ""
		request_failed.emit("Backend unavailable (%s)." % error_string(error))
		_fallback(kind, body)


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var kind := _pending
	_pending = ""
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		request_failed.emit("Backend returned %d. Showing offline data." % code)
		_fallback(kind, {})
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if kind == "players" and typeof(parsed) == TYPE_DICTIONARY:
		players_loaded.emit(parsed.get("players", []))
	elif kind == "room" and typeof(parsed) == TYPE_DICTIONARY:
		room_recorded.emit(parsed.get("room", parsed))
	else:
		request_failed.emit("Unexpected backend payload.")
		_fallback(kind, {})


func _fallback(kind: String, body: Dictionary) -> void:
	if kind == "players":
		players_loaded.emit(MOCK.players())
	elif kind == "room":
		room_recorded.emit(MOCK.room(str(body.get("host_name", "Player"))))
