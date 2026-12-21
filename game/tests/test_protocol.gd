extends TestCase

const SECRET := "test-secret-0123456789abcdef"

func test_ticket_roundtrip() -> void:
	var now := int(Time.get_unix_time_from_system())
	var claims := {"room": "r1", "user": "u1", "name": "Ava", "level": "shores_1", "max": 4, "exp": now + 60}
	var t := Protocol.sign_ticket(claims, SECRET)
	var out := Protocol.verify_ticket(t, SECRET, now)
	eq(out.get("user"), "u1")
	eq(out.get("room"), "r1")

func test_ticket_rejects_tampering_and_expiry() -> void:
	var now := int(Time.get_unix_time_from_system())
	var t := Protocol.sign_ticket({"room": "r1", "user": "u1", "name": "A", "level": "shores_1", "exp": now + 60}, SECRET)
	check(Protocol.verify_ticket(t, "other-secret-0123456789", now).is_empty(), "wrong secret rejected")
	var parts := t.split(".")
	var forged := Protocol.b64url(JSON.stringify({"room": "r1", "user": "admin", "name": "A", "level": "shores_1", "exp": now + 60}).to_utf8_buffer()) + "." + parts[1]
	check(Protocol.verify_ticket(forged, SECRET, now).is_empty(), "forged claims rejected")
	check(Protocol.verify_ticket(t, SECRET, now + 120).is_empty(), "expired rejected")
	check(Protocol.verify_ticket("garbage", SECRET, now).is_empty(), "garbage rejected")
	check(Protocol.verify_ticket(t, "", now).is_empty(), "empty secret never verifies")

func test_ticket_compatible_with_backend_vector() -> void:
	# Known-answer test shared with backend/test/tickets.test.ts.
	var claims_json := '{"room":"room-1","user":"user-1","name":"Ava","level":"shores_1","max":4,"code":"ABCD","private":false,"exp":4102444800}'
	var body := Protocol.b64url(claims_json.to_utf8_buffer())
	var sig := Protocol.b64url(Protocol.hmac("known-answer-secret-123", body))
	eq(sig, "aEjhuHMQrAgQnnjk9RRA6FcMMQWqd-mYkQFBWI-g-qQ", "HMAC known answer")

func test_remote_snapshot_roundtrip() -> void:
	var p := Player.new()
	p.stats = Registry.character(&"bolt")
	p.player_id = 42
	p.position = Vector2(1234.5, -77.25)
	p.velocity = Vector2(612.0, -300.0)
	p.facing = -1
	p.rolling = true
	p.rings = 37
	p.energy = 80.0
	var d := Protocol.decode_remote(Protocol.encode_remote(p))
	eq(d["id"], 42)
	near(d["pos"].x, 1234.5, 0.01)
	near(d["pos"].y, -77.25, 0.01)
	eq(d["vel"], Vector2(612, -300))
	eq(d["facing"], -1)
	check(d["flags"] & 1 != 0, "rolling flag")
	eq(d["rings"], 37)
	eq(d["energy"], 80)
	check(Protocol.encode_remote(p).size() <= 24, "compact remote record")
	p.free()

func test_input_decode_clamps() -> void:
	var d := Protocol.decode_inputs(PackedByteArray([255, 1, 2, 3, 4, 5]))
	eq(d.size(), Protocol.INPUT_REDUNDANCY, "redundancy cap")
	eq(d[0], 63, "bits masked")
