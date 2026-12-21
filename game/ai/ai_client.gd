class_name AiClient
extends Node
const OrbitDemoCoach := preload("res://ai/orbit_demo.gd")
## ORBIT AI client. Talks ONLY to the Velocity Rush backend (`POST /v1/ai/chat`), which holds the LLM
## credentials, applies rate limits / token budgets / caching, and builds the system prompt.
## The client never sees an LLM API key.
##
## Transport: HTTP + Server-Sent Events, read incrementally with HTTPClient so replies appear token by
## token. If the stream can't be established (proxy strips chunked responses, older server, etc.)
## we fall back to the JSON variant of the same endpoint.
##
## SSE events (one JSON object per `data:` line):
##   {"type":"delta","text":"..."}
##   {"type":"done","cached":bool,"remaining":int,"usage":{...}}
##   {"type":"error","message":"...","code":"..."}

signal started
signal delta(text: String)
signal finished(full_text: String, meta: Dictionary)
signal failed(message: String)

const PATH := "/v1/ai/chat"
const CONNECT_TIMEOUT := 10.0
const FIRST_BYTE_TIMEOUT := 45.0
const IDLE_TIMEOUT := 30.0
const MAX_HISTORY_SEND := 12       ## turns sent per request (server truncates again)
const MAX_MESSAGE_CHARS := 600

enum Phase { IDLE, CONNECTING, REQUESTING, STREAMING }

var phase := Phase.IDLE
var _http: HTTPClient
var _payload := ""
var _path := ""
var _timer := 0.0
var _buffer := PackedByteArray()
var _text := ""
var _got_first := false
var _retried_auth := false
var _body: Dictionary = {}
var _demo_token := 0

func busy() -> bool:
	return phase != Phase.IDLE

## Gameplay context the server may use to personalise answers. Only whitelisted, non-sensitive fields.
static func game_context() -> Dictionary:
	var best := {}
	for id in GameState.best_time_ms:
		best[str(id)] = {"timeMs": int(GameState.best_time_ms[id]), "score": int(GameState.best_score.get(id, 0))}
	var unlocked: Array = []
	for l in Registry.levels():
		if GameState.is_unlocked(l):
			unlocked.append(String(l.id))
	return {
		"character": String(GameState.character_id),
		"level": String(GameState.level_id),
		"playerLevel": GameState.player_level(),
		"unlocked": unlocked,
		"best": best,
		"races": GameState.races,
		"language": Settings.language,
	}

## history: Array of {role: "user"|"assistant", content: String}; the last entry is the new question.
func send(history: Array, personality: String) -> void:
	if busy():
		return
	var msgs: Array = []
	for m in history.slice(maxi(0, history.size() - MAX_HISTORY_SEND)):
		msgs.append({"role": m.role, "content": str(m.content).left(MAX_MESSAGE_CHARS * 4)})
	_body = {"messages": msgs, "personality": personality, "context": game_context()}
	_retried_auth = false
	_text = ""
	started.emit()
	# Demo chat needs no account, email, or backend. Use the live coach only when a real session exists.
	if Api.is_demo_session() or not Api.is_logged_in():
		await _answer_demo()
		return
	if Api.access_token.is_empty():
		if not await Api.refresh():
			await _answer_demo()
			return
	_open_stream()

func cancel() -> void:
	_demo_token += 1
	if _http:
		_http.close()
	_http = null
	phase = Phase.IDLE

# ------------------------------------------------------------------ streaming transport

func _open_stream() -> void:
	var url := Api.base_url()
	var tls := url.begins_with("https://")
	var rest := url.trim_prefix("https://").trim_prefix("http://")
	var slash := rest.find("/")
	var hostport := rest if slash < 0 else rest.left(slash)
	var prefix := "" if slash < 0 else rest.substr(slash).trim_suffix("/")
	var host := hostport
	var port := 443 if tls else 80
	var colon := hostport.rfind(":")
	if colon > 0 and not hostport.ends_with("]"):
		host = hostport.left(colon)
		port = int(hostport.substr(colon + 1))
	_path = prefix + PATH
	_http = HTTPClient.new()
	_http.read_chunk_size = 1024
	var err := _http.connect_to_host(host, port, TLSOptions.client() if tls else null)
	if err != OK:
		_fallback_json("connect error %s" % error_string(err))
		return
	_payload = JSON.stringify(_body.merged({"stream": true}))
	_buffer.clear()
	_got_first = false
	_timer = 0.0
	phase = Phase.CONNECTING

func _process(delta_t: float) -> void:
	if phase == Phase.IDLE or _http == null:
		return
	_timer += delta_t
	_http.poll()
	var st := _http.get_status()
	match phase:
		Phase.CONNECTING:
			if st == HTTPClient.STATUS_CONNECTED:
				var headers := Api.auth_headers()
				headers.append("Accept: text/event-stream")
				var err := _http.request(HTTPClient.METHOD_POST, _path, headers, _payload)
				if err != OK:
					_fallback_json("request error")
					return
				phase = Phase.REQUESTING
				_timer = 0.0
			elif st in [HTTPClient.STATUS_CANT_CONNECT, HTTPClient.STATUS_CANT_RESOLVE, HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_TLS_HANDSHAKE_ERROR]:
				_fallback_demo("can't connect")
			elif _timer > CONNECT_TIMEOUT:
				_fallback_demo("connect timeout")
		Phase.REQUESTING:
			if st == HTTPClient.STATUS_BODY or (st == HTTPClient.STATUS_CONNECTED and _http.has_response()):
				var code := _http.get_response_code()
				if code == 401 and not _retried_auth:
					_retried_auth = true
					cancel()
					if await Api.refresh():
						_open_stream()
					else:
						await _answer_demo()
					return
				var ctype := str(_http.get_response_headers_as_dictionary().get("Content-Type", _http.get_response_headers_as_dictionary().get("content-type", "")))
				if code >= 400 or not ctype.begins_with("text/event-stream"):
					_read_error_body(code)
					return
				phase = Phase.STREAMING
				_timer = 0.0
			elif st in [HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_DISCONNECTED]:
				_fallback_json("connection dropped before response")
			elif _timer > FIRST_BYTE_TIMEOUT:
				_fail("ORBIT took too long to answer. Try again.")
		Phase.STREAMING:
			if st == HTTPClient.STATUS_BODY:
				var chunk := _http.read_response_body_chunk()
				if chunk.size() > 0:
					_timer = 0.0
					_buffer.append_array(chunk)
					_drain_events()
				elif _timer > (IDLE_TIMEOUT if _got_first else FIRST_BYTE_TIMEOUT):
					_fail("ORBIT stopped responding.")
			else:
				# Body finished (connection kept alive or closed) without a terminal event.
				_drain_events()
				if phase == Phase.STREAMING:
					if _text.is_empty():
						_fail("ORBIT's reply was cut off. Try again.")
					else:
						_finish({"truncated": true})

## Reads the (non-SSE) error body to completion and reports a friendly message.
func _read_error_body(code: int) -> void:
	var bytes := PackedByteArray()
	var t := 0.0
	while _http and _http.get_status() == HTTPClient.STATUS_BODY and t < 5.0:
		_http.poll()
		var c := _http.read_response_body_chunk()
		if c.size() > 0:
			bytes.append_array(c)
		else:
			await get_tree().process_frame
			t += get_process_delta_time()
	var data: Variant = JsonUtil.parse(bytes.get_string_from_utf8())
	var msg := "ORBIT is unavailable (%d)." % code
	if data is Dictionary and data.get("error") is Dictionary:
		msg = str(data["error"].get("message", msg))
	if code == 429:
		msg = msg if msg != "" else "You're sending messages too fast."
	if code == 404 or code == 406 or (code >= 200 and code < 300):
		_fallback_json("server did not stream (%d)" % code)
		return
	if code >= 500 or code == 401 or code == 403:
		cancel()
		await _answer_demo()
		return
	_fail(msg)

func _drain_events() -> void:
	while true:
		var idx := _find_separator(_buffer)
		if idx < 0:
			return
		var raw := _buffer.slice(0, idx).get_string_from_utf8()
		_buffer = _buffer.slice(idx + 2)
		var data := ""
		for line in raw.split("\n"):
			line = line.strip_edges(false, true)
			if line.begins_with("data:"):
				data += line.substr(5).strip_edges()
		if data.is_empty():
			continue
		var ev: Variant = JsonUtil.parse(data)
		if not (ev is Dictionary):
			continue
		match str(ev.get("type", "")):
			"delta":
				var t := str(ev.get("text", ""))
				if not t.is_empty():
					_got_first = true
					_text += t
					delta.emit(t)
			"done":
				_finish(ev)
				return
			"error":
				_fail(str(ev.get("message", "ORBIT hit a problem.")))
				return

static func _find_separator(b: PackedByteArray) -> int:
	for i in range(b.size() - 1):
		if b[i] == 10 and b[i + 1] == 10:
			return i
	return -1

func _finish(meta: Dictionary) -> void:
	var full := _text
	cancel()
	finished.emit(full, meta)

func _fail(msg: String) -> void:
	cancel()
	failed.emit(msg)

func _fallback_demo(reason: String) -> void:
	push_warning("ORBIT: live coach unavailable (%s); using the in-game demo coach." % reason)
	cancel()
	_answer_demo()

# ------------------------------------------------------------------ JSON fallback

func _fallback_json(reason: String) -> void:
	cancel()
	push_warning("ORBIT: streaming unavailable (%s); using JSON fallback." % reason)
	phase = Phase.REQUESTING
	var res: Dictionary = await Api.post_json(PATH, _body.merged({"stream": false}))
	phase = Phase.IDLE
	if not res.ok:
		await _answer_demo()
		return
	var reply := str(res.data.get("reply", ""))
	_text = reply
	delta.emit(reply)
	finished.emit(reply, res.data)

func _answer_demo() -> void:
	_demo_token += 1
	var token := _demo_token
	phase = Phase.REQUESTING
	await get_tree().create_timer(0.28).timeout
	if token != _demo_token:
		return
	var question := ""
	var msgs: Array = _body.get("messages", [])
	if not msgs.is_empty():
		question = str(msgs[-1].get("content", ""))
	var reply := OrbitDemoCoach.reply(question, str(_body.get("personality", "coach")), _body.get("context", {}))
	_text = reply
	phase = Phase.IDLE
	delta.emit(reply)
	finished.emit(reply, {"demo": true})
