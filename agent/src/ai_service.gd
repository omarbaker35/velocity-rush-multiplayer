extends Node
## Godot adapter for Omar's agent. The client never holds an API key.
## Integrated calls go through the backend. Direct agent access is for the agent module itself.

const SETTINGS := preload("res://ui/services/settings_store.gd")

signal reply_received(text: String, provider: String)
signal request_failed(message: String)

const REQUEST_TIMEOUT := 15.0

var _http: HTTPRequest
var _waiting := false
var _last_message := ""


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT
	add_child(_http)
	_http.request_completed.connect(_on_completed)


func ask(message: String, context: Dictionary = {}) -> void:
	var text := message.strip_edges()
	if text.is_empty():
		request_failed.emit("Message is empty.")
		reply_received.emit("Say what you need help with.", "mock")
		return
	var settings: Dictionary = SETTINGS.load_settings()
	if bool(settings.use_mock):
		reply_received.emit(_offline_reply(text), "mock")
		return
	if _waiting:
		request_failed.emit("Coach is still answering.")
		return
	_waiting = true
	_last_message = text
	var payload := {
		"request_id": "ui-%d" % Time.get_ticks_msec(),
		"player_id": str(settings.player_name),
		"message": text,
		"context": context,
	}
	var url := str(settings.backend_url).trim_suffix("/") + "/api/coach"
	var error := _http.request(
		url,
		PackedStringArray(["Content-Type: application/json", "Accept: application/json"]),
		HTTPClient.METHOD_POST,
		JSON.stringify(payload)
	)
	if error != OK:
		_waiting = false
		request_failed.emit("Backend unavailable.")
		reply_received.emit(_offline_reply(text), "offline-fallback")


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_waiting = false
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300 or typeof(parsed) != TYPE_DICTIONARY:
		request_failed.emit("Coach request failed (%d)." % code)
		reply_received.emit(_offline_reply(_last_message), "offline-fallback")
		return
	# Every AgentResponse carries "error": null on success, so test the value, not the key.
	var failure = parsed.get("error")
	if failure != null:
		var reason: String = str(failure.get("message", failure)) if typeof(failure) == TYPE_DICTIONARY else str(failure)
		request_failed.emit(reason)
		reply_received.emit(_offline_reply(_last_message), "offline-fallback")
		return
	reply_received.emit(str(parsed.get("message", "")), str(parsed.get("provider", "agent")))


func _offline_reply(message: String) -> String:
	var lower := message.to_lower()
	if "jump" in lower:
		return "Jump with Space. The host simulates the jump."
	if "ready" in lower:
		return "Each player toggles Ready. The host starts when at least two players are ready."
	if "host" in lower or "join" in lower:
		return "Host opens UDP port 7777. Join with the host IP, or leave the address empty for 127.0.0.1."
	return "Coach is offline. Host a lobby, ready up with a friend, then start the match."
