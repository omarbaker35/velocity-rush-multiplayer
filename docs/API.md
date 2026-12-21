# Ring Rush — Backend HTTP API (v1)

Base URL per environment (`game/config/*.cfg`). JSON in and out; every response carries
`X-Api-Version: 1`. Implementation: `backend/src/routes/*.ts`.

## Conventions

* **Auth:** `Authorization: Bearer <accessToken>` (HS256 JWT, 15 min). Refresh with the opaque
  refresh token (30 days, rotated on every use; reuse of an old token revokes the whole session family).
* **Errors:** `{"error": {"code": "snake_case", "message": "Human readable."}}` with the HTTP status.
  Validation failures are `400 bad_request`; unknown routes `404 not_found`; server faults a generic
  `500` (details only in server logs).
* **Rate limits:** `429` with `Retry-After` (seconds). Per-endpoint limits live in PostgreSQL (shared by
  all backend instances); a coarse in-memory per-IP guard (600 req/min/process) sheds floods first.
* Request bodies are limited to 64 KB.

## Health & monitoring

| Method | Path | Notes |
|---|---|---|
| GET | `/healthz` | Liveness: `{status:"ok", apiVersion:1}` |
| GET | `/readyz` | Readiness: DB reachable and schema at the latest migration → `{status:"ready", schema, ai}` (`ai`: `enabled`, `enabled_profile`, `disabled`); otherwise 503 |
| GET | `/metrics` | Prometheus text. 404 unless `METRICS_TOKEN` is set; requires `Authorization: Bearer <METRICS_TOKEN>` |

## Auth — `/v1/auth`

| Method | Path | Body | Limits |
|---|---|---|---|
| POST | `/register` | `{username 3–20 [A-Za-z0-9_], password 8–128, email?}` → 201 session | 10/h per IP; 409 `username_taken` |
| POST | `/login` | `{username, password}` → session | 30/15 min per IP, 10/15 min per account; same message for unknown user and wrong password |
| POST | `/guest` | `{}` → 201 session (`Guest-XXXXXX`) | 10/h per IP |
| POST | `/refresh` | `{refreshToken}` → session | 60/min per IP |
| POST | `/logout` | `{refreshToken}` → 204 | revokes the session family |

Session: `{accessToken, refreshToken, expiresIn, user: {id, displayName, isGuest}}`.

## Profile — `/v1`

| Method | Path | Notes |
|---|---|---|
| GET | `/profile/me` | `{id, displayName, isGuest, username, createdAt, stats{level, xp, rating, races, wins, soloRuns, totalRings, bestScore}}` |
| PATCH | `/profile/me` | `{displayName 3–24}`; 10/h |
| POST | `/profile/upgrade` | guest → account `{username, password, email?}`; keeps all progress; 5/h per account, 10/h per IP. Refresh the session afterwards to get a non-guest token. |
| GET | `/achievements` | `{achievements[{id, name, description, unlockedAt|null}]}` |

## Leaderboards — `/v1/leaderboards`

`GET /:levelId?type=ranked|time_attack&limit=1..100` (public, 120/min per IP, cached 15 s) →
`{levelId, type, entries[{rank, userId, displayName, characterId, timeMs, score}]}`.
`ranked` comes only from server-reported online matches; `time_attack` from solo runs.

## Solo runs — `/v1/runs`

`POST /` `{levelId, characterId, finished, timeMs, rings, enemies, rivals, clientVersion}` (30/h) →
201 `{runId, score, xp, grade, achievements[], verified:false}`. The score is recomputed server-side
(no rival-placement bonus), implausible runs get `422 implausible_run`, and solo runs earn half XP.
They are stored as **unverified** and never affect rating or the ranked board.

## Matchmaking — `/v1/matchmaking`

| Method | Path | Body → response |
|---|---|---|
| POST | `/rooms` | `{levelId, maxPlayers 2–6, isPrivate}` → 201 join info |
| GET | `/rooms` | public, open, non-full rooms on live servers → `{rooms[{code, levelId, maxPlayers, players, hostName}]}` (60/min) |
| POST | `/join` | `{code}` (case-insensitive) → join info; members may always rejoin; 404 / 409 `room_full` / `race_in_progress` |
| POST | `/quick` | `{levelId?}` → best open public room, else a new one |

Join info: `{roomId, code, levelId, maxPlayers, isPrivate, serverId, host, port, ticket, expiresIn}`.
`503 no_servers` when no idle game server is live. Create/join/quick share 12/min per user.

## ORBIT AI — `/v1/ai/chat`

`POST` with
```json
{"messages":[{"role":"user","content":"How do I charge roll?"}], "personality":"coach|hype|chill",
 "context":{"character":"bolt","level":"shores_1","playerLevel":2,"unlocked":["shores_1"],
            "best":{"shores_1":{"timeMs":28000}},"races":3,"language":"en"}, "stream":true}
```
* ≤ 12 messages, each ≤ 2400 chars, the last from the user; `context` is a strict whitelist.
* `stream:true` (default) → `text/event-stream` of `data: {json}` events:
  `{"type":"delta","text":"…"}` …, then `{"type":"done","cached":bool,"remaining":n,"truncated":bool}`
  or `{"type":"error","code":"refused|unavailable|busy|timeout|failed","message":"…"}`.
* `stream:false` → `{reply, cached, remaining, truncated}`; errors map to 422 (refused), 503
  (unavailable/busy), 504 (timeout), 502 (failed).
* Limits: `AI_PER_MINUTE` (6) per user; daily messages 100 (accounts) / 30 (guests) and daily
  token budgets 60k / 20k; `429` with `Retry-After` until midnight UTC.
* First-question answers are cached (`AI_CACHE_TTL_HOURS`, 24 h) per model, tone, language and character.
* Message content is never logged; only token counts, model, stop reason and the user id.

## Internal (game servers only) — `/internal/v1`

Require `X-Server-Key`. See `docs/NETWORK_PROTOCOL.md` §8:
`POST /servers/heartbeat`, `POST /matches/:roomId/result`. Block `/internal/*` and `/metrics` at
the public reverse proxy as defence in depth.
