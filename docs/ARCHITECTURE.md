# RING RUSH — Production Architecture

> Status legend used across all docs: **[DONE]** implemented and tested, **[PARTIAL]** implemented with known gaps, **[PLANNED]** designed only.

## 0. Intellectual property decision

The original brief named the game "Ring Rush: Sonic & Shadow". Sonic, Shadow, Green Hill, Chaos
Emeralds/"Chaos" abilities and their art/music are Sega IP. No licence is on file, so this repository
ships **original** content only:

| Brief                | Shipped (original)                          | Licence hook |
|----------------------|---------------------------------------------|--------------|
| Sonic                | **BOLT** – electric-blue jackrabbit courier | `CharacterStats.sprite_frames` |
| Shadow               | **UMBRA** – crimson-and-black lynx          | `CharacterStats.sprite_frames` |
| Spin Dash            | **Charge Roll** (rev & release)             | ability id |
| Chaos Dash           | **Rift Dash** (8-way blink-dash)            | ability id |
| Green Hill           | **Solar Shores** (coastal meadows)          | `LevelInfo` |
| Dark Chaos           | **Neon Abyss** (red/black megastructure)    | `LevelInfo` |
| CHAOS AI             | **ORBIT AI** (companion assistant)          | backend persona config |

Characters are pure data (`game/data/characters/*.tres`). A licensee drops in a `SpriteFrames`
resource with the standard animation names (`idle, run, sprint, jump, roll, hurt, ability`) and the
procedural vector renderer is replaced automatically — no gameplay code changes. See `docs/LICENSING.md`.

## 1. System overview

```
┌──────────────────────────── Godot 4 client (desktop) ───────────────────────────┐
│ UI screens ── Router ── GameState/Settings ── Audio                             │
│ Level (TileMapLayer + entities) ── Player (CharacterBody2D) ── Input drivers   │
│ Api (HTTPRequest, JWT) ──────┐            Net (ENet client, prediction) ──┐    │
└──────────────────────────────┼────────────────────────────────────────────┼────┘
                               │ HTTPS/JSON (+SSE for AI)                   │ UDP/ENet
                    ┌──────────▼──────────┐   heartbeat / results  ┌───────▼────────────┐
                    │  Backend (Node 26)  │◄──────────────────────►│ Game server (Godot │
                    │  Fastify, REST v1   │   X-Server-Key         │ headless, 1 match/ │
                    │  auth, profiles,    │                        │ process, authori-  │
                    │  matchmaking, AI    │                        │ tative simulation) │
                    └───┬────────────┬────┘                        └────────────────────┘
                        │            │ HTTPS
                ┌───────▼───┐   ┌────▼─────────┐
                │PostgreSQL │   │ LLM provider │ (Anthropic Claude; key only on backend)
                └───────────┘   └──────────────┘
```

* **Client** never holds secrets. It stores a refresh token in `user://` and a short-lived access JWT in memory.
* **Backend** owns accounts, persistence, matchmaking/allocation, leaderboards, achievements, AI proxy.
* **Game server** is the same Godot project launched with `--server`. One process == one room. It
  simulates every player from their inputs, owns rings/finish/results and reports results to the
  backend with a server key. Clients cannot submit competitive results.

## 2. Godot project layout (`game/`)

```
autoload/      Global singletons (one responsibility each)
  events.gd       signal bus (decoupled UI ↔ gameplay)
  game_config.gd  environment config (backend URL, build channel) from res://config/*.cfg + CLI
  settings.gd     user settings persisted to user://settings.cfg; input map + rebinding; i18n
  game_state.gd   selected character/level, local progression save (user://progress.save)
  audio.gd        buses, music crossfades, pooled SFX
  api.gd          backend REST client (auth refresh, typed helpers)
  net.gd          ENet transport, RPC endpoints shared by client & server
  router.gd       screen stack + animated transitions
core/          Pure logic & data definitions (no scene dependencies; unit-testable)
  character_stats.gd, level_info.gd, registry.gd, scoring.gd, input_frame.gd, i18n.gd
data/          Designer-tunable resources (characters/*.tres, levels/*.tres, maps/*.txt)
gameplay/
  player/        player.gd (movement + abilities), player_visual.gd, drivers (local/bot/net)
  entities/      ring, spring, boost pad, checkpoint, spikes, laser, enemies, moving platform, goal, water, secret wall
  level/         level.gd (runtime), level_builder.gd (ASCII → TileMapLayer + entities), tileset_factory.gd, backgrounds
  fx/            speed trail, dust, burst particles, camera shake
ui/
  theme/         palette.gd + ui_theme.gd (generated Theme – no default Godot widgets)
  components/    RingEmblem (the design-system ring), RingButton, GoldPanel, StatBar, Toast, …
  scenes/        .tscn layouts of the menu screens (+ views/) - open them in the Godot editor, see docs/UI_SCENES.md
  screens/       scripts of: boot, main menu, character select, level select, profile, settings, lobby, AI chat, results, HUD, pause
net/           protocol.gd (message schema), match_server.gd (authoritative), match_client.gd (prediction/interp)
ai/            ai_client.gd (SSE streaming over HTTPClient + JSON fallback)
tests/         headless test runner + suites (physics, scoring, levels completable by bot, protocol, tickets)
```

### Scene architecture

`main.tscn` is the only persistent scene. `main.gd` inspects the command line:

* `--server` → `MatchServer` (headless dedicated server)
* `--run-tests` → `TestRunner` (exits with status code)
* default → `Router.goto("boot")`

Screens are self-building `Control` classes registered in `Router`. Gameplay is a `Level` node
(`Node2D`) that owns: `TileMapLayer` terrain, `Entities`, `Players`, `Camera`, `Background`, and a
`HUD` `CanvasLayer`. The same `Level` class runs in single-player, on the client in multiplayer
(with `MatchClient` driving remote players) and on the server (no rendering).

### Movement model

Players are `CharacterBody2D` with a *ground-speed* model: while grounded the scalar `ground_speed`
is projected onto the floor tangent, slopes add/subtract speed, landing converts velocity back into
ground speed (momentum preservation). Every tunable lives in `CharacterStats`. The simulation step
`Player.simulate(input: InputFrame, delta)` is a pure function of state + input, which is what makes
server authority and client reconciliation possible.

## 3. Multiplayer architecture

Full wire details: `docs/NETWORK_PROTOCOL.md`.

1. Client → backend `POST /v1/matchmaking/rooms` (create), `/join` (by code) or `/quick`.
2. Backend allocates a live **idle** game server (servers register via 5 s heartbeats), creates the
   room and returns `{host, port, ticket}`; the ticket is an HMAC-SHA256-signed claim
   `{room, user, name, level, max, code, private, exp}` valid for 60 s.
3. Client connects over ENet/UDP and sends `hello(ticket, protocol_version, character)` within 5 s.
   The server verifies the ticket with the shared `MATCH_TICKET_SECRET` and binds the connection to
   the user id; each slot gets a stable match id that survives reconnects.
4. Lobby on the server: character pick, ready flags, host picks the level and starts → load →
   3 s countdown → race.
5. Race: clients send input frames (60 Hz, last 4 frames redundantly, unreliable-ordered); the server
   simulates the same deterministic `Player.simulate()` and sends snapshots at 20 Hz. Local player:
   prediction + reconciliation (replay unacknowledged inputs); remote players: 100 ms interpolation.
6. The server alone decides ring pickups, hits, finishes and placements, then posts results to
   `POST /internal/v1/matches/:roomId/result` (`X-Server-Key`). The backend re-validates, re-scores,
   applies Elo/XP/achievements and returns rewards, which the server forwards (`verified: true`).
7. Mid-race disconnects keep the slot for 30 s; the client stops sending, fetches a fresh ticket
   from the backend and reconnects; the server re-sends the race state and adopts the client's
   restarted input sequence.

## 4. Backend architecture (`backend/`)

Node 26 (native TypeScript type-stripping, no build step), Fastify 5, `pg`, `zod`, `@anthropic-ai/sdk`.
Endpoint reference: `docs/API.md`.

* `/v1/auth/*` — register/login/guest/refresh/logout. scrypt password hashes, HS256 JWT access
  tokens (15 min), rotating opaque refresh tokens (30 days, hashed at rest, reuse detection).
* `/v1/profile/*`, `/v1/achievements`, `/v1/leaderboards/:level` (ranked = online, time-attack = solo),
  `/v1/runs` (solo runs: plausibility-validated, re-scored, stored unverified).
* `/v1/matchmaking/*` — rooms, server allocation, join tickets.
* `/v1/ai/chat` — ORBIT proxy to Claude (`claude-opus-5-5`, effort `low`, server-side refusal
  fallbacks enabled), SSE streaming, per-minute and daily limits, token budgets, answer cache,
  prompt caching of the stable system prompt with per-player context as a trailing system message.
* `/internal/v1/*` — game-server heartbeats and authoritative results (server key).
* `/healthz`, `/readyz`, `/metrics` (Prometheus, token-protected). Structured JSON logs with redaction.
* PostgreSQL-backed rate limits (shared by replicas) plus a per-IP in-memory flood guard.
* Forward-only SQL migrations (`backend/migrations`) applied under an advisory lock.

## 5. UI design system

Golden ring is the core motif: `RingEmblem` (rotating metallic ring with specular sweep, glow,
hover/selected states) appears in buttons, headers, loaders, HUD counters and transitions
(ring-iris wipe). Palette: Bolt Blue `#087BFF`, Ring Gold `#FFD700`, Umbra Red `#E52535`,
Dark Navy `#101522`, White, Energy Cyan `#00D9FF`. All widgets come from the generated theme in
`ui/theme/ui_theme.gd`, which is merged into the default theme so no stock Godot styling shows.

## 6. Deployment

See `docs/DEPLOYMENT.md`: Docker images for backend and game server (Godot checksum-pinned,
content-checked packs), docker-compose for local and per-host stacks, env templates per stage
(no secrets committed), GitHub Actions CI (tests → e2e → images → staging) and tag releases
(desktop exports → approved production deploy), pre-deploy backups, readiness-gated deploys with
automatic rollback to the previous image, Prometheus metrics.
