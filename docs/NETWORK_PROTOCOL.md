# Ring Rush — Network Protocol (v1)

Source of truth: `game/net/protocol.gd` (constants, codecs, tickets), `game/autoload/net.gd` (RPCs),
`game/net/match_server.gd`, `game/net/match_client.gd`, `backend/src/lib/tickets.ts`,
`backend/src/routes/matchmaking.ts`, `backend/src/routes/internal.ts`.

## 1. Topology

```
Game client ──HTTPS/JSON──▶ Backend API ◀──HTTP/JSON (X-Server-Key)── Game server(s)
     │                         │  PostgreSQL                               ▲
     └────────── ENet/UDP (signed join ticket) ────────────────────────────┘
```

* One **authoritative game server process per room** (headless Godot). It runs the only simulation
  whose results count. Clients never send positions, rings, hits or finish times.
* The backend allocates servers, issues **join tickets**, and records results the server reports.
  Clients cannot write competitive results (solo time-attack runs are a separate, unverified board).

## 2. Matchmaking → join

1. Client (`Authorization: Bearer <access token>`) calls one of:
   `POST /v1/matchmaking/rooms {levelId, maxPlayers 2–6, isPrivate}` ·
   `POST /v1/matchmaking/join {code}` · `POST /v1/matchmaking/quick {levelId?}`.
2. Backend picks a live, idle game server (`FOR UPDATE SKIP LOCKED`) and returns
   `{roomId, code, levelId, maxPlayers, isPrivate, serverId, host, port, ticket, expiresIn}`.
3. Client connects with ENet to `host:port` and sends `c_hello(ticket, protocol_version, character)`.
4. Server verifies the ticket and binds the connection to the ticket's user id.

### Join ticket

```
ticket = b64url(claims_json) + "." + b64url(HMAC_SHA256(MATCH_TICKET_SECRET, b64url(claims_json)))
claims = {"room","user","name","level","max","code","private","exp"}   (this key order)
```

* `exp` = unix seconds; lifetime `TICKET_TTL_SEC` (default 60 s). Expired tickets are rejected.
* Verification is constant-time and bounded (ticket ≤ 2048 chars; malformed JSON is rejected quietly).
* Known-answer vector (asserted by both the backend and Godot test suites): secret
  `known-answer-secret-123`, claims
  `{"room":"room-1","user":"user-1","name":"Ava","level":"shores_1","max":4,"code":"ABCD","private":false,"exp":4102444800}`
  → signature `aEjhuHMQrAgQnnjk9RRA6FcMMQWqd-mYkQFBWI-g-qQ`.

## 3. Transport

* ENet over UDP, default port **7777**, 2 channels, range-coder compression (both sides must enable it).
* Channel 0 reliable (lobby, events); channel 1 `unreliable_ordered` (inputs, snapshots).
* Tick rate 60 Hz; snapshots every 3 ticks (20 Hz).
* A connection must present a valid ticket within **5 s** (`HELLO_TIMEOUT_SEC`) or it is dropped,
  so idle connections cannot exhaust server slots.

## 4. Messages

All client → server RPCs are `any_peer`; the server identifies the sender by its ENet peer id and
ignores anything from a peer without a bound slot. All server → client RPCs are `authority`-only
(a client cannot invoke them on other clients).

| Client → server | Payload | Server checks |
|---|---|---|
| `c_hello` | ticket, version, character | version match, ticket HMAC + expiry, room match, capacity, lobby state (except reconnect) |
| `c_set_character` | character id | known character, lobby state |
| `c_set_ready` | bool | lobby state |
| `c_set_level` | level id | host only, known level, lobby state |
| `c_start` | — | host only, ≥ `minPlayers`, everyone else ready |
| `c_loaded` | — | — |
| `c_input` | last_seq, frames[] | ≤ 4 frames, each a valid 6-bit mask, sequence window, rate budget |
| `c_leave` | — | — |

| Server → client | Payload |
|---|---|
| `s_welcome` | your_id (stable match id, see §6), lobby |
| `s_reject` | human-readable reason (then disconnect) |
| `s_lobby` | `{room, code, private, max, level, state, players[{peer, user, name, character, ready, host, connected, ping}], minPlayers}` |
| `s_race_load` | level id, roster `[{peer, user, name, character, slot}]`, taken ring ids, taken enemy ids |
| `s_countdown` | seconds left (3, 2, 1) |
| `s_race_start` | server tick |
| `s_snapshot` | tick, world_time, race_ticks, ack_seq, own full state, remotes[] |
| `s_ring` / `s_enemy` | entity id, by (match id) |
| `s_finish` | by (match id), time ms |
| `s_results` | standings + `rewards` from the backend + `verified` |

### Inputs

One byte per tick: `LEFT 1 | RIGHT 2 | UP 4 | DOWN 8 | JUMP 16 | ABILITY 32` (values ≥ 64 are invalid).
Each `c_input` carries the newest sequence number and the last up-to-4 frames (redundancy against
loss). The server keeps a per-player queue (max 8), consumes exactly one frame per tick in sequence
order, repeats the previous frame when the next one hasn't arrived, and rate-limits new frames to
~1 per tick (burst budget 6) to defeat speed hacks. A sequence that jumps more than 120 ahead
*or behind* is treated as a client restart (reconnect / race reload) and adopted.

### Snapshots

* `own_state`: the full deterministic player state (position, velocity, ground speed, timers, energy,
  rings, health, checkpoint, …) for the receiving player, plus `ack_seq` = last input applied.
* `remotes[]`: 22-byte records — `id i32, x f32, y f32, vx i16, vy i16, facing i8, flags u16,
  rings u16, energy u8`.

## 5. Client prediction and reconciliation

* The local player is simulated immediately with the same deterministic `Player.simulate()` the
  server runs; each tick's input and resulting position is stored in a history keyed by sequence.
* On a snapshot, if the stored position at `ack_seq` differs from the server's by more than the
  epsilon, the client restores the server state and replays the un-acknowledged inputs; the visual
  error is smoothed out over a few frames. Rings/enemies/health always take the server's values.
* Remote players are interpolated 100 ms (6 ticks) behind.
* The client advances `world_time` locally and nudges it toward `server time + RTT/2`, so moving
  platforms and enemies (pure functions of `world_time`) line up with the server.

## 6. Identity, disconnects and reconnection

* Each player slot has a **stable match id** (its first peer id). Lobby entries, roster, snapshots,
  ring/finish events and results use this id; the transport peer id is used only to address RPCs.
  After a reconnect the client receives the same id in `s_welcome`, so it still recognises itself.
* A mid-race disconnect keeps the slot for 30 s (`RECONNECT_GRACE_SEC`); the player keeps moving
  with their last input meanwhile.
* The client stops sending inputs the moment the link drops, retries after 1, 2, 3, 5, 5, 5 s, and
  **asks the backend for a fresh ticket** before each attempt (`POST /v1/matchmaking/join {code}` —
  room members may always rejoin). On reconnect the server re-sends `s_race_load` (with collected
  rings/enemies) and `s_race_start`; the client resets its input sequence, which the server adopts.
* Covered end-to-end by `scripts/e2e_multiplayer.sh` (bot drops 6 s into the race with an already
  expired ticket, must reconnect, finish, and reconverge with ≤ 30 corrections).

## 7. Match flow (server state machine)

`idle → lobby → loading → countdown(3 s) → racing → results(12 s) → lobby`

* `idle`: no room. Adopts a room from the first valid ticket or from a heartbeat `assignment`.
* `loading`: waits for `c_loaded` from everyone (12 s timeout, then starts with who is ready).
* `racing`: ends when everyone has finished, or 30 s after the first finisher, or at the level's time limit.
* Room empty for 60 s → back to `idle`.

## 8. Game server ↔ backend

Header `X-Server-Key: <SERVER_API_KEY>` (compared in constant time). Not reachable without the key.

* `POST /internal/v1/servers/heartbeat` every 5 s (and on state changes):
  `{serverId, host, port, state, roomId|null, players, maxPlayers, version, protocol}`.
  Response may contain `assignment {roomId, code, levelId, maxPlayers, isPrivate}` for an idle
  server (a reservation nobody joined yet) or `roomClosed: true`. A room is *adopted* once a
  heartbeat reports it; when its server later reports idle, the room is closed (released).
* `POST /internal/v1/matches/:roomId/result`:
  `{serverId, levelId, startedAt, durationMs, players[{userId, characterId, placement, finished, timeMs, rings, enemies}]}`.
  The backend checks that the server hosts the room, every player held a ticket for it, placements
  are a permutation of 1..n, and every line is physically plausible (ring/enemy totals, minimum
  route time, time limit). It **recomputes scores**, applies Elo, XP and achievements in one
  transaction, and is idempotent per `(room, startedAt)` so retries are safe. Response
  `{matchId, rewards{userId: {xp, ratingDelta, rating, level, achievements[]}}}` is forwarded to
  clients in `s_results` (`verified: true`).

## 9. Versioning

`Protocol.VERSION` (currently 1) is checked in `c_hello`; mismatched clients are rejected with an
"update the game" message. Bump it on any wire-incompatible change; the backend reports it in
heartbeats so mixed fleets are visible in metrics.
