# Velocity Rush — Testing

Everything below runs locally and in CI (`.github/workflows/ci.yml`).

## Game (Godot) — `godot --headless --path game -- --run-tests [--suite=test_ui]`

59 tests across `game/tests/`:

| Suite | Covers |
|---|---|
| `test_scoring` | score/grade/XP formulas against `shared/scoring_vectors.json` (same file the backend tests use) |
| `test_core` | input axes, progression & unlocks, settings rebinding, translations registered |
| `test_protocol` | ticket sign/verify incl. the known-answer vector, tampering, expiry, codecs |
| `test_registry` | characters are mechanically distinct (≥ 6 differing parameters, different abilities); every level parses with its required markers; unlock chain |
| `test_physics` | acceleration/stopping, jump height, variable jump, landing keeps momentum, Bolt charge roll and boost (energy-gated), Umbra rift dash + one air dash, springs, ring pickup, hits (health/ring loss/invulnerability), death and checkpoint respawn, falling out of the world, character feel |
| `test_netcode` | deterministic rewind/replay, server input ordering, validation, rate limit, sequence restart after reconnect |
| `test_ui` | theme builds; **every button on every screen is wired** (no dead buttons); main menu has all eight entries with translations; pause menu; chat BBCode escaping; AI context whitelist; number formatting; licence notices |
| `test_audio` | every sound referenced in code or data exists and loads; music loops cover the whole track |
| `test_project_requirements` | course-brief items: `Grid` data grid, TileSet terrain set + custom data layers, `p1_`/`p2_` input maps and drivers, AnimationPlayer on the main-menu logo |
| `test_levels_bot` | the CPU bot completes every level with both characters within the time limit (levels are beatable) |

## Backend — `cd backend && npm test`

24 tests (`node --test`) against a real PostgreSQL database (`.env.test`, created with
`node scripts/dev-secrets.ts .env.test`, then point `DATABASE_URL` at a test DB). The schema is
dropped and re-migrated per run.

* unit: scoring parity with the client, grades/XP, ticket known-answer vector, tamper/expiry, JWT
  (expiry, wrong key, `alg:none`), scrypt, Elo, production config refusing weak/shared secrets.
* API: health/readiness; register/login/enumeration-safe errors; refresh rotation + reuse detection;
  logout; guest accounts; login and upgrade throttling; per-IP flood guard; profile/rename/upgrade;
  solo runs (server-side rescoring, implausible runs rejected, time-attack vs ranked boards);
  internal auth; full matchmaking → ticket → heartbeat assignment → authoritative result flow (Elo,
  achievements, idempotent retries, strangers/wrong server/impossible times rejected); room release
  and re-allocation; full/started rooms; ORBIT SSE streaming, context system message, caching, JSON
  mode, validation, refusals, offline provider, guest daily caps; metrics endpoint.
* The AI tests use a fake provider, so they never make billed calls.

`npm run typecheck` runs `tsc --noEmit` (strict).

## End-to-end multiplayer — `scripts/e2e_multiplayer.sh`

Starts the real backend (migrations on boot), a headless authoritative game server, and two
headless **bot clients** (`--bot-client`) that sign in as guests, create/join a private room through
the HTTP API, connect over ENet with signed tickets, ready up, race with the bot AI, and receive
backend-verified results. The joining bot drops its connection 6 s into the race with an already
expired ticket (`TICKET_TTL_SEC=10`); the test requires it to reconnect with a fresh ticket, finish,
and reconverge (≤ 30 prediction corrections). The script refuses to run if its ports are already in
use (a stale process would otherwise silently answer).

`E2E_BACKEND=http://127.0.0.1:8080 scripts/e2e_multiplayer.sh` runs only the bots against an
already-running stack (e.g. `docker compose up`) — used to validate the Docker images.

## Release-build checks

* `godot --headless --path game --export-pack "Linux Server" out.pck` then
  `godot --headless --main-pack out.pck -- --check-content` — the exported pack contains every
  level map and config (CI and the game-server Docker build run this).
* Development modes (`--run-tests`, `--bot-client`, …) are absent from release packs and refuse to run.

## Performance — `godot --headless --path game -- --perf` / `godot --path game -- --perf --render`

Budgets (the probe exits non-zero when exceeded):

| Measure | Budget | Measured on the dev machine (Apple Silicon, Retina, GL Compatibility) |
|---|---|---|
| Server tick, 6 bots, per level | p99 ≤ 2 ms (tick period 16.7 ms) | avg 63–88 µs, p99 128–195 µs (≈ 190–260 rooms of simulation per core; excludes network I/O) |
| Client frame time, vsync off | p95 ≤ 16.7 ms | median 7.4–9.4 ms (106–134 fps), p95 12.4–16.9 ms |

Off-screen culling of animated entities (`OffscreenCull`) was A/B-measured: p95 frame time dropped
from up to 23 ms to ≤ 17 ms. Measure with other heavy processes (e.g. Docker) stopped — they skew results.

## Visual review — `godot --path game -- --screenshot-tour --out=/abs/dir [--live]`

Captures every screen (boot, menu, character/level select, settings, profile, lobby, AI chat, two
levels in play, results). `--live` also signs in against the configured backend, upgrades the guest
to an account, and captures the signed-in profile, matchmaking view and a real room on a real game
server.

## Not covered by automation (manual / environment-limited)

* A real Claude API call from ORBIT: the provider is exercised through the SDK's error path
  (no credentials here → "ORBIT is offline"); streaming/caching/limits are tested with a fake provider.
* Native desktop exports (no export templates installed locally; `release.yml` builds them in CI).
* Play across separate machines/networks with real latency and loss (localhost and Docker only).
