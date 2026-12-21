class_name Protocol
extends RefCounted
## Wire-level constants and codecs shared by MatchServer and MatchClient. See docs/NETWORK_PROTOCOL.md.

const VERSION := 2                   # 2: LAN rooms + s_session_ended
const DEFAULT_PORT := 7777
const TICK_RATE := 60
const SNAPSHOT_EVERY := 3            # ticks → 20 Hz snapshots
const INPUT_REDUNDANCY := 4          # each input packet repeats the last N frames
const MAX_INPUT_QUEUE := 8
const INTERP_DELAY_TICKS := 6        # 100 ms remote interpolation buffer
const RECONNECT_GRACE_SEC := 30.0
const FINISH_GRACE_SEC := 30.0
const COUNTDOWN_SEC := 3
const RESULTS_SEC := 12.0
const LOAD_TIMEOUT_SEC := 12.0
const IDLE_ROOM_TIMEOUT_SEC := 60.0
const MAX_PLAYERS := 6
const LAN_DISCOVERY_PORT := 7778    # UDP: "who hosts a room?" query/answer on the local network
const LAN_TICKET_PREFIX := "lan1."
const LAN_ROOM_MAX := 4
const HELLO_TIMEOUT_SEC := 5.0       # a connected peer must present a valid ticket within this time

enum State { IDLE, LOBBY, LOADING, COUNTDOWN, RACING, RESULTS }

static func state_name(s: int) -> String:
	return ["idle", "lobby", "loading", "countdown", "racing", "results"][s]

# ------------------------------------------------------------------ input packets

static func encode_inputs(frames: PackedByteArray) -> PackedByteArray:
	return frames

static func decode_inputs(data: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	for b in data.slice(0, INPUT_REDUNDANCY):
		out.append(b & InputFrame.ALL)
	return out

# ------------------------------------------------------------------ snapshots
# Remote players: compact 22-byte record. Own player: full Player.get_state() (Variant array) for
# reconciliation, sent only to that client.

static func encode_remote(p: Player) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_32(p.player_id)
	b.put_float(p.global_position.x)
	b.put_float(p.global_position.y)
	b.put_16(clampi(int(p.velocity.x), -32000, 32000))
	b.put_16(clampi(int(p.velocity.y), -32000, 32000))
	b.put_8(p.facing)
	b.put_u16(p._flags())
	b.put_u16(p.rings)
	b.put_u8(clampi(int(p.energy), 0, 255))
	return b.data_array

static func decode_remote(data: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	return {
		"id": b.get_32(),
		"pos": Vector2(b.get_float(), b.get_float()),
		"vel": Vector2(b.get_16(), b.get_16()),
		"facing": b.get_8(),
		"flags": b.get_u16(),
		"rings": b.get_u16(),
		"energy": b.get_u8(),
	}

# ------------------------------------------------------------------ match tickets
# Format: base64url(json_claims) + "." + base64url(HMAC_SHA256(secret, base64url(json_claims)))
# Issued by the backend (backend/src/lib/tickets.ts), verified here with MATCH_TICKET_SECRET.

static func b64url(raw: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(raw).replace("+", "-").replace("/", "_").replace("=", "")

static func b64url_decode(s: String) -> PackedByteArray:
	var t := s.replace("-", "+").replace("_", "/")
	while t.length() % 4 != 0:
		t += "="
	return Marshalls.base64_to_raw(t)

static func hmac(secret: String, msg: String) -> PackedByteArray:
	var ctx := HMACContext.new()
	ctx.start(HashingContext.HASH_SHA256, secret.to_utf8_buffer())
	ctx.update(msg.to_utf8_buffer())
	return ctx.finish()

static func sign_ticket(claims: Dictionary, secret: String) -> String:
	var body := b64url(JSON.stringify(claims).to_utf8_buffer())
	return body + "." + b64url(hmac(secret, body))

static func constant_time_equals(a: PackedByteArray, b: PackedByteArray) -> bool:
	if a.size() != b.size():
		return false
	var diff := 0
	for i in a.size():
		diff |= a[i] ^ b[i]
	return diff == 0

## Returns the claims dictionary, or an empty dictionary when the ticket is invalid or expired.
static func verify_ticket(ticket: String, secret: String, now_unix: int) -> Dictionary:
	if secret.is_empty() or ticket.length() > 2048:
		return {}
	var parts := ticket.split(".")
	if parts.size() != 2:
		return {}
	var expected := hmac(secret, parts[0])
	if not constant_time_equals(expected, b64url_decode(parts[1])):
		return {}
	var parsed: Variant = JsonUtil.parse(b64url_decode(parts[0]).get_string_from_utf8())
	if not parsed is Dictionary:
		return {}
	var claims: Dictionary = parsed
	for k in ["room", "user", "name", "level", "exp"]:
		if not claims.has(k):
			return {}
	if int(claims["exp"]) < now_unix:
		return {}
	return claims

# ------------------------------------------------------------------ LAN tickets
# LAN rooms have no backend, so nothing can sign a ticket. A LAN "ticket" is an unsigned claim of
# {user, name, code}: `user` is a random per-window client id (stable across reconnects of that
# window), `code` is the room code shown on the host's screen. Trust boundary: anyone who can reach
# the host's UDP port and knows the code may join — acceptable for a LAN party, never used online.

static func make_lan_ticket(client_id: String, player_name: String, room_code: String) -> String:
	return LAN_TICKET_PREFIX + b64url(JSON.stringify({"user": client_id, "name": player_name, "code": room_code}).to_utf8_buffer())

## Returns {user, name, code} or {} if malformed.
static func parse_lan_ticket(ticket: String) -> Dictionary:
	if not ticket.begins_with(LAN_TICKET_PREFIX) or ticket.length() > 512:
		return {}
	var parsed: Variant = JsonUtil.parse(b64url_decode(ticket.substr(LAN_TICKET_PREFIX.length())).get_string_from_utf8())
	if not parsed is Dictionary:
		return {}
	var d: Dictionary = parsed
	var user := str(d.get("user", ""))
	if user.length() < 8 or user.length() > 64:
		return {}
	var nm := str(d.get("name", "")).strip_edges().substr(0, 24)
	return {"user": "lan-" + user, "name": nm if nm != "" else "Racer", "code": str(d.get("code", "")).to_upper()}

static func random_code(length: int = 4) -> String:
	const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789" # no 0/O/1/I
	var out := ""
	for i in length:
		out += ALPHABET[randi() % ALPHABET.length()]
	return out
