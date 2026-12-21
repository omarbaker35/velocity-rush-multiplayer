#!/usr/bin/env bash
# End-to-end multiplayer test on one machine: real backend + PostgreSQL, a headless authoritative
# Godot game server, and two headless Godot bot clients that matchmake, join, race and get results.
# Usage: scripts/e2e_multiplayer.sh   (needs: node, godot, a database in backend/.env)
#        E2E_BACKEND=http://127.0.0.1:8080 scripts/e2e_multiplayer.sh   (test an already-running stack,
#        e.g. `docker compose up`; only the two bot clients are started)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
WORK="$(mktemp -d)"
BACKEND_PORT="${BACKEND_PORT:-18080}"
GAME_PORT="${GAME_PORT:-17777}"
LEVEL="${LEVEL:-shores_1}"
pids=()
cleanup() { for p in "${pids[@]:-}"; do kill "$p" 2>/dev/null || true; done; wait 2>/dev/null || true; }
trap cleanup EXIT

if [ -n "${E2E_BACKEND:-}" ]; then
  BACKEND="$E2E_BACKEND"
  curl -sf "$BACKEND/readyz" >/dev/null || { echo "stack at $BACKEND is not ready"; exit 1; }
  echo "▶ using running stack at $BACKEND"
else
BACKEND="http://127.0.0.1:$BACKEND_PORT"
# Load backend secrets from its env file (never printed).
set -a; source "$ROOT/backend/.env"; set +a
# Short ticket lifetime: by the time the joining bot drops mid-race its original ticket has expired,
# so a successful finish proves reconnection fetches a fresh ticket.
export PORT="$BACKEND_PORT" GAME_SERVER_STALE_SEC=20 LOG_LEVEL=warn TICKET_TTL_SEC=10
DROP_ARGS="--drop-after=6"

# Repeated runs create many guests from 127.0.0.1; start each run with fresh rate-limit windows
# (dev/CI database only — this branch never runs against a deployed stack).
(cd "$ROOT/backend" && node --input-type=module -e "
  import pg from 'pg'; const c = new pg.Client({ connectionString: process.env.DATABASE_URL });
  await c.connect(); await c.query('DELETE FROM rate_limits').catch(() => {}); await c.end();")

for p in "$BACKEND_PORT/tcp" "$GAME_PORT/udp"; do
  if lsof -nP -i"${p#*/}":"${p%/*}" 2>/dev/null | grep -q .; then
    echo "port ${p} is already in use — a stale process would silently serve this test; stop it first" >&2; exit 1
  fi
done

echo "▶ backend on :$BACKEND_PORT"
# exec: $! must be node itself, or cleanup kills only the subshell and leaves a stale backend behind.
(cd "$ROOT/backend" && exec node src/server.ts >"$WORK/backend.log" 2>&1) & pids+=($!)
for i in $(seq 1 50); do curl -sf "http://127.0.0.1:$BACKEND_PORT/readyz" >/dev/null && break; sleep 0.2; done
curl -sf "http://127.0.0.1:$BACKEND_PORT/readyz" >/dev/null || { echo "backend failed"; cat "$WORK/backend.log"; exit 1; }

echo "▶ game server on :$GAME_PORT"
SERVER_ID="gs-e2e-$GAME_PORT" "$GODOT" --headless --path "$ROOT/game" -- --server --port="$GAME_PORT" \
  --backend="http://127.0.0.1:$BACKEND_PORT" --min-players=2 >"$WORK/server.log" 2>&1 & pids+=($!)
for i in $(seq 1 100); do grep -q '"listening on udp' "$WORK/server.log" 2>/dev/null && break; sleep 0.2; done
sleep 2
fi

echo "▶ bots racing on $LEVEL"
"$GODOT" --headless --path "$ROOT/game" -- --bot-client --backend="$BACKEND" \
  --bot-role=host --code-file="$WORK/code" --bot-character=bolt --bot-level="$LEVEL" >"$WORK/host.log" 2>&1 & host=$!
"$GODOT" --headless --path "$ROOT/game" -- --bot-client --backend="$BACKEND" \
  --bot-role=join --code-file="$WORK/code" --bot-character=umbra ${DROP_ARGS:-} >"$WORK/join.log" 2>&1 & join=$!
status=0
wait "$host" || status=1
wait "$join" || status=1

grep -h '^BOT_RESULT' "$WORK/host.log" "$WORK/join.log" | sed 's/^BOT_RESULT //' || true
if [ $status -ne 0 ]; then
  echo "✘ e2e failed — logs in $WORK"; tail -30 "$WORK/host.log" "$WORK/join.log" "$WORK/server.log" 2>/dev/null; exit 1
fi
for f in host join; do
  grep -q '"verified":true' "$WORK/$f.log" || { echo "✘ $f result not verified by backend"; tail -40 "$WORK/server.log" 2>/dev/null; exit 1; }
done
if [ -n "${DROP_ARGS:-}" ]; then
  grep -q '"dropped":true' "$WORK/join.log" || { echo "✘ joiner never simulated the drop"; exit 1; }
  grep '^BOT_RESULT' "$WORK/join.log" | grep -q '"finished":true' || { echo "✘ reconnected racer did not finish"; exit 1; }
  [ "$(grep -c '"player reconnected"' "$WORK/server.log")" = "1" ] || { echo "✘ expected exactly one reconnect"; exit 1; }
  # Prediction must reconverge after the reconnect (a stuck sequence produced ~20 corrections/s).
  corr="$(grep '^BOT_RESULT' "$WORK/join.log" | sed -E 's/.*"corrections":([0-9]+).*/\1/')"
  [ "$corr" -le 30 ] || { echo "✘ prediction did not reconverge after reconnect ($corr corrections)"; exit 1; }
  grep -q '"player reconnected"' "$WORK/server.log" || { echo "✘ server never saw the reconnect"; tail -30 "$WORK/server.log"; exit 1; }
  echo "✔ mid-race disconnect + reconnect with a refreshed ticket"
fi
echo "✔ e2e multiplayer passed (logs: $WORK)"
