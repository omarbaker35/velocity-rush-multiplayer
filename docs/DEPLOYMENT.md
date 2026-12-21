# Ring Rush — Deployment, Release & Operations

## Environments

| | development | staging | production |
|---|---|---|---|
| Client config | `game/config/default.cfg` (`http://127.0.0.1:8080`) | `staging.cfg` | `production.cfg` |
| Client selects it by | default / `--env=` | export feature tag `staging` | export feature tag `production` |
| Backend `APP_ENV` | development | staging | production |
| Secrets | `dev-secrets.ts` (random, local, gitignored) | host-side `/etc/ringrush/staging.env` (from your secret manager) | `/etc/ringrush/production.env` |
| Deployed by | you | CI on every push to `main` | `release.yml` on a `v*` tag, after manual approval |

Client configs contain only the backend URL — never secrets (everything in `res://` ships to players).
The backend refuses to start in staging/production with placeholder secrets (`change-me`, `dev-`,
`example`, …), secrets shorter than 32 chars, secrets reused across purposes, or a localhost database.
**Replace the placeholder `*.ringrush.example` hosts** in `game/config/{staging,production}.cfg` and
`deploy/env/*.env.example` with your real domains before the first release.

## Artifacts

| Artifact | Built by | Contents |
|---|---|---|
| `ringrush-backend:<git-sha>` | `deploy/backend.Dockerfile` | Node 26, production deps only, `src/`, `migrations/`, `shared/levels.json`; runs as `node`; HEALTHCHECK `/healthz` |
| `ringrush-gameserver:<git-sha>` | `deploy/gameserver.Dockerfile` | Godot 4.8 headless (SHA-512 pinned, amd64/arm64) + `server.pck` exported from the **Linux Server** preset; build fails if `--check-content` fails; runs as uid 10001 |
| Desktop builds | `release.yml` | Windows x86_64 `.zip`, Linux x86_64 `.tar.gz`, macOS universal `.zip` (ad-hoc signed), `SHA256SUMS.txt` |

Export presets (`game/export_presets.cfg`) exclude `tests/` and `tools/` and include
`config/*.cfg`, `data/maps/*.txt` and the font licences. Any exported build can verify itself:
`RingRush --headless -- --check-content`.

## Local full stack (Docker)

```bash
node backend/scripts/dev-secrets.ts .env --compose   # once
docker compose up --build                            # postgres + backend + 2 game servers
E2E_BACKEND=http://127.0.0.1:8080 scripts/e2e_multiplayer.sh   # two bots race through the stack
```

## CI/CD (`.github/workflows`)

`ci.yml` (PRs and `main`):
1. **backend** — `npm ci`, typecheck, tests against PostgreSQL 18, `npm audit --omit=dev --audit-level=high`.
2. **game** — Godot (checksum-verified) import, full test suite, `shared/levels.json` in sync,
   release packs exported and `--check-content` verified.
3. **e2e** — real backend + headless game server + two bot clients, including a mid-race reconnect.
4. **images** — both Docker images built; pushed to GHCR (`:<sha>`) on `main`.
5. **deploy-staging** (`main` only, environment `staging`) — SSH to the staging host and run
   `scripts/deploy.sh staging <sha>`.

`release.yml` (tag `v*`): desktop exports with checksum-verified export templates, tests, packaging,
draft GitHub Release, then **deploy-production** gated by the `production` environment's required
reviewers. `workflow_dispatch` with `channel=staging` produces staging-flavoured desktop builds.

Required repository settings: Environments `staging` and `production` (add reviewers to production);
secrets `{STAGING,PRODUCTION}_SSH_KEY`, `_SSH_HOST`, `_SSH_KNOWN_HOSTS`. On each host: a `deploy`
user, Docker + compose plugin, `pg_dump`/`pg_restore` 18, a checkout at `/opt/ringrush`, a registry
login for GHCR, and `/etc/ringrush/<env>.env` (mode 600) filled from `deploy/env/<env>.env.example`.

## Deploying, migrations and rollback

`scripts/deploy.sh <env> <sha>` on the host:
1. refuses to run unless the env file exists and is `chmod 600`;
2. **backs up the database** (`scripts/backup_db.sh`, verified archive);
3. pulls the images for `<sha>` and starts them (`MIGRATE_ON_START=true` applies pending migrations
   under an advisory lock, so concurrent backends can't race);
4. waits up to 120 s for `/readyz` (DB reachable *and* schema at the newest migration);
5. on failure, **automatically restarts the previously deployed tag**; on success appends `<sha>` to
   `/var/lib/ringrush/<env>/releases`.

Manual rollback: `scripts/deploy.sh production --rollback` (redeploys the previous tag).

Migrations are **forward-only**. To keep image rollback safe, write them *expand → migrate → contract*:
add nullable columns/tables first (old code ignores them), switch code over in a later release, and
drop old columns only once no deployed version uses them. If a release must be undone *together with*
its data changes, restore the pre-deploy backup (below) — that loses writes made since the backup.

## Backups and restore

* `scripts/backup_db.sh [dir]` — `pg_dump` custom format, compressed; checks the archive's table of
  contents for core tables before keeping it; writes a SHA-256; prunes after `BACKUP_RETENTION_DAYS`
  (14); optional off-site copy via `BACKUP_UPLOAD_CMD` (e.g. `aws s3 cp {} s3://bucket/ringrush/`).
  Schedule it daily (cron/systemd timer) **and** it runs before every deploy.
* `scripts/restore_db.sh <dump> [--yes]` — verifies the checksum, restores into
  `TARGET_DATABASE_URL` in a single transaction and prints the schema version and user count.
  Restore into a fresh database, check it, then point `DATABASE_URL` at it.
* Tested here: compose database → backup → restore into a scratch database, row counts match.
* With managed PostgreSQL also enable the provider's point-in-time recovery; these logical dumps are
  the portable second line.

## Monitoring

* **Health:** `/healthz` (liveness, used by the Docker HEALTHCHECK) and `/readyz` (readiness; use it
  for load-balancer checks and deploy gating).
* **Metrics:** set `METRICS_TOKEN` and scrape `/metrics` with `authorization: Bearer <token>`:
  `ringrush_http_requests_total{method,route,status}`, `ringrush_http_request_duration_seconds`
  (histogram), `ringrush_servers_live`, `ringrush_rooms_open`, `ringrush_rooms_racing`,
  `ringrush_players_online`, `ringrush_matches_last_hour`, `ringrush_users_total`,
  `ringrush_ai_{requests,input_tokens,output_tokens,cache_hits}_today`, `ringrush_db_pool_waiting`,
  `ringrush_process_resident_memory_bytes`.
* **Suggested alerts:** `/readyz` failing > 1 min; 5xx rate > 1 % over 5 min; p95 latency > 500 ms;
  `ringrush_servers_live` below expected fleet size; `rooms_open` ≥ live servers (capacity
  exhausted → players see "servers busy"); AI output tokens approaching your monthly budget.
* **Logs:** JSON lines (pino on the backend, the same shape from game servers) with request ids;
  authorization headers, server keys, cookies, passwords, tokens, tickets and AI message bodies are
  redacted. Ship container stdout to your log stack; compose rotates at 5 × 20 MB.

## Scaling

* Backend: stateless (rate limits and sessions live in PostgreSQL); run N replicas behind a load
  balancer. The in-memory flood guard is per replica.
* Game servers: one room per process, ~200 rooms' worth of simulation per CPU core measured
  (see TESTING.md), so a small VM hosts many processes; add `gameserver-N` services (unique
  `SERVER_ID` and UDP port each) or run them on more hosts with their own `PUBLIC_HOST`. They
  register themselves via heartbeats; no backend change is needed.

## Known limitations (deliberately documented, not hidden)

* **No graceful drain:** restarting a game server ends races running on it. Deploy game servers
  off-peak, or roll hosts one at a time. A drain mode (stop accepting rooms, exit when empty) is the
  next operational improvement.
* **Fixed fleet:** no autoscaler; capacity is the number of game-server processes you run.
* **Code signing:** Windows builds are unsigned and macOS builds are ad-hoc signed (not notarized).
  Add certificates/notarization credentials to `release.yml` before public distribution.
* The deploy workflow assumes a single Docker host per environment reached over SSH; adapting it to
  Kubernetes/ECS means replacing `scripts/deploy.sh` with that platform's rollout (images, env vars
  and health endpoints stay the same).
