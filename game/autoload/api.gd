extends Node
## Backend REST client. Holds the short-lived access token in memory and the rotating refresh token
## in user://session.cfg. Every call returns a Dictionary: {ok, status, data, error}.
## Usage: var res: Dictionary = await Api.get_json("/v1/profile/me")

const SESSION_PATH := "user://session.cfg"

var access_token: String = ""
var refresh_token: String = ""
var user: Dictionary = {}
var _refreshing := false

func _ready() -> void:
	_load_session()

func is_logged_in() -> bool:
	return not refresh_token.is_empty() and not user.is_empty()

func is_demo_session() -> bool:
	return bool(user.get("demo", false))

func display_name() -> String:
	return str(user.get("displayName", "Guest"))

func base_url() -> String:
	return GameConfig.backend_url

# ------------------------------------------------------------------ session

func _load_session() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_PATH) != OK:
		return
	refresh_token = str(cfg.get_value("session", "refresh", ""))
	var u: Variant = cfg.get_value("session", "user", {})
	user = u if u is Dictionary else {}

func _save_session() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("session", "refresh", refresh_token)
	cfg.set_value("session", "user", user)
	cfg.save(SESSION_PATH)

func _apply_auth(data: Dictionary) -> void:
	access_token = str(data.get("accessToken", ""))
	refresh_token = str(data.get("refreshToken", refresh_token))
	if data.get("user") is Dictionary:
		user = data["user"]
	_save_session()
	Events.auth_changed.emit(true)

func logout() -> void:
	if not refresh_token.is_empty() and not is_demo_session():
		await post_json("/v1/auth/logout", {"refreshToken": refresh_token}, false)
	access_token = ""
	refresh_token = ""
	user = {}
	_save_session()
	Events.auth_changed.emit(false)

func register(username: String, password: String, email: String = "") -> Dictionary:
	var body := {"username": username, "password": password}
	if not email.is_empty():
		body["email"] = email
	var res := await post_json("/v1/auth/register", body, false)
	if res.ok:
		_apply_auth(res.data)
	return res

func login(username: String, password: String) -> Dictionary:
	var res := await post_json("/v1/auth/login", {"username": username, "password": password}, false)
	if res.ok:
		_apply_auth(res.data)
	return res

func guest() -> Dictionary:
	var res := await post_json("/v1/auth/guest", {}, false)
	if res.ok:
		_apply_auth(res.data)
		return res
	# Demo / offline: keep a local guest so PROFILE and ORBIT still work with no server.
	if res.status == 0:
		_apply_local_guest()
		return {"ok": true, "status": 0, "data": {"user": user}, "error": ""}
	return res

func _apply_local_guest() -> void:
	access_token = ""
	refresh_token = "demo-local"
	user = {"id": "demo-guest", "displayName": "Guest", "isGuest": true, "demo": true}
	_save_session()
	Events.auth_changed.emit(true)

## Exchanges the refresh token for a new access token (refresh tokens rotate on every use).
func refresh() -> bool:
	if is_demo_session():
		return false
	if refresh_token.is_empty():
		return false
	if _refreshing:
		while _refreshing:
			await get_tree().process_frame
		return not access_token.is_empty()
	_refreshing = true
	var res := await _request(HTTPClient.METHOD_POST, "/v1/auth/refresh", {"refreshToken": refresh_token}, false)
	_refreshing = false
	if res.ok:
		_apply_auth(res.data)
		return true
	if res.status == 401:
		access_token = ""
		refresh_token = ""
		user = {}
		_save_session()
		Events.auth_changed.emit(false)
	return false

# ------------------------------------------------------------------ requests

func get_json(path: String, auth: bool = true) -> Dictionary:
	return await _with_auth(HTTPClient.METHOD_GET, path, null, auth)

func post_json(path: String, body: Variant, auth: bool = true) -> Dictionary:
	return await _with_auth(HTTPClient.METHOD_POST, path, body, auth)

func patch_json(path: String, body: Variant, auth: bool = true) -> Dictionary:
	return await _with_auth(HTTPClient.METHOD_PATCH, path, body, auth)

func _with_auth(method: int, path: String, body: Variant, auth: bool) -> Dictionary:
	if auth and access_token.is_empty() and not refresh_token.is_empty():
		await refresh()
	var res := await _request(method, path, body, auth)
	if auth and res.status == 401 and await refresh():
		res = await _request(method, path, body, auth)
	return res

func auth_headers() -> PackedStringArray:
	var h := PackedStringArray(["Content-Type: application/json", "Accept: application/json",
		"X-Client-Version: %s" % GameConfig.version])
	if not access_token.is_empty():
		h.append("Authorization: Bearer %s" % access_token)
	return h

func _request(method: int, path: String, body: Variant, auth: bool) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = GameConfig.http_timeout_sec
	add_child(http)
	var headers := auth_headers()
	if not auth:
		headers = PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var payload := "" if body == null else JSON.stringify(body)
	var err := http.request(base_url() + path, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "data": {}, "error": "Could not start request (%s)" % error_string(err)}
	var result: Array = await http.request_completed
	http.queue_free()
	var status: int = result[1]
	var text := (result[3] as PackedByteArray).get_string_from_utf8()
	var data: Variant = JsonUtil.parse(text) if not text.is_empty() else {}
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": 0, "data": {}, "error": _transport_error(result[0])}
	var ok := status >= 200 and status < 300
	var error_msg := ""
	if not ok:
		error_msg = "Server error (%d)" % status
		if data is Dictionary and data.has("error"):
			var e: Variant = data["error"]
			error_msg = str(e.get("message", error_msg)) if e is Dictionary else str(e)
	return {"ok": ok, "status": status, "data": data if data != null else {}, "error": error_msg}

static func _transport_error(code: int) -> String:
	match code:
		HTTPRequest.RESULT_CANT_CONNECT, HTTPRequest.RESULT_CANT_RESOLVE, HTTPRequest.RESULT_CONNECTION_ERROR:
			return "Can't reach the Velocity Rush servers. Check your connection."
		HTTPRequest.RESULT_TIMEOUT:
			return "The server took too long to respond."
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:
			return "Secure connection failed."
		_:
			return "Network error (%d)." % code
