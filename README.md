# Velocity Rush

A 2D high-speed platform racer for desktop (Windows, Linux, macOS) built with **Godot 4.8**:
momentum platforming, two mechanically distinct racers, solo races against CPU rivals, and
**server-authoritative online multiplayer** for 2–6 players, backed by a TypeScript/PostgreSQL API
and an in-game AI coach (**ORBIT**). The demo build answers with no account or email; a live Claude coach can stream through the backend when credentials are present.

Course project for **Ai and Games** (Fall 2K26/2K27), An-Najah National University. Instructor: Zaina SaadEddin.
Team: Rua’a Saleh (UI/UX), Dalia Moqadi (GDScript, integration), Mu’min Awwad (multiplayer), Omar Baker (AI coach).

All characters, levels, art and audio are original — see [docs/LICENSING.md](docs/LICENSING.md).

## Quick start

**Downloads / status:** see [docs/FINAL_REPORT.md](docs/FINAL_REPORT.md). Builds are produced by
`scripts/package_release.sh`, and the public landing page lives in `landing/` (Next.js).

**Two-window LAN multiplayer (no account):** Multiplayer → LAN / LOCAL → HOST GAME, then
OPEN 2ND GAME WINDOW (or JOIN GAME from another window or computer with the address + room code).
Details: [docs/MULTIPLAYER_LAN.md](docs/MULTIPLAYER_LAN.md).

**Play (solo):**
```bash
godot --path game            # Godot 4.8; or open game/project.godot in the editor
```

**Run the backend locally** (Node ≥ 24, PostgreSQL ≥ 16):
```bash
cd backend && npm ci
createdb ringrush_dev
node scripts/dev-secrets.ts .env        # random local secrets (gitignored)
npm run dev                             # http://127.0.0.1:8080, migrates on start
```
ORBIT answers in the demo build with no account, email, or backend. A live Claude coach is optional
and needs Anthropic credentials on the **backend** machine: `ant auth login   # or set ANTHROPIC_API_KEY`.

**Run a game server** (needs the same secrets as the backend):
```bash
set -a; source backend/.env; set +a
godot --headless --path game -- --server --port=7777 --min-players=2
```

**Or the whole stack in Docker:**
```bash
node backend/scripts/dev-secrets.ts .env --compose
docker compose up --build
```

## Repository

| Path | What |
|---|---|
| `game/` | Godot project: `autoload/` (services), `core/` (data, scoring, i18n), `gameplay/` (player, level builder, entities, FX), `net/` (protocol, authoritative server, predicting client), `ai/` (ORBIT client), `ui/` (golden-ring design system + every screen), `tests/`, `tools/` (bots, perf, screenshots) |
| `backend/` | Fastify API: auth, profiles, progression, leaderboards, matchmaking, game-server registry, match results, ORBIT proxy, metrics; SQL migrations; tests |
| `shared/` | `levels.json` (exported from the game; used by the backend for validation) and scoring test vectors shared by both test suites |
| `deploy/` | Dockerfiles, compose file for staging/production hosts, env templates (no secrets) |
| `scripts/` | e2e multiplayer test, deploy/rollback, backup/restore |
| `tools/` | level composer, procedural audio generator |
| `landing/` | public landing page (Next.js 16, TypeScript, Tailwind, Motion): downloads, features, gameplay video, AI, team, challenges |
| `.github/workflows/` | CI (tests, e2e, images, staging deploy) and release (desktop builds, production deploy) |

## Commands

| | |
|---|---|
| `godot --headless --path game -- --run-tests` | 59 game tests (physics, netcode, UI wiring, audio, bot playthroughs, talking-NPC logic, …); +2 optional real-LLM tests, see docs/NPC_AI.md |
| `cd backend && npm test && npm run typecheck` | 24 API/unit tests against PostgreSQL |
| `scripts/e2e_lan.sh` | two independent game processes: host spawns the LAN room server, join (wrong code rejected), race, host leave ends the session |
| `scripts/package_release.sh` | export + verify + package Windows/macOS downloads for the landing page |
| `scripts/e2e_multiplayer.sh` | two bots matchmake, race on an authoritative server (with a mid-race reconnect), results verified |
| `godot --headless --path game -- --perf` | server tick cost; add `--render` (windowed) for client frame time |
| `godot --path game -- --screenshot-tour --out=/abs/dir [--live]` | capture every screen |
| `godot --headless --path game -- --export-meta` | regenerate `shared/levels.json` after editing levels |
| `python3 tools/gen_audio.py` | regenerate all music and SFX |

## Documentation

[Architecture](docs/ARCHITECTURE.md) · [Network protocol](docs/NETWORK_PROTOCOL.md) ·
[HTTP API](docs/API.md) · [Deployment & operations](docs/DEPLOYMENT.md) ·
[Testing](docs/TESTING.md) · [LAN multiplayer](docs/MULTIPLAYER_LAN.md) · [Recording](docs/RECORDING.md) · [Final report](docs/FINAL_REPORT.md) · [Security](docs/SECURITY.md) · [Licensing](docs/LICENSING.md)
