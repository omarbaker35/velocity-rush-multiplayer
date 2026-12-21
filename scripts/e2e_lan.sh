#!/usr/bin/env bash
# End-to-end LAN multiplayer test, no backend: two independent Godot processes (two "windows").
#  1. host bot presses HOST GAME → its window spawns the headless LAN room server (child process)
#  2. join bot first tries a wrong room code (must be rejected), then joins with the right one
#  3. both race on the authoritative server; each controls only its own racer
#  4. host leaves after results → the joiner must be told the session ended, and the room server exits
# Usage: scripts/e2e_lan.sh    (env: GODOT=godot  PORT=17790  LEVEL=shores_1)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
PORT="${PORT:-17790}"
LEVEL="${LEVEL:-shores_1}"
WORK="$(mktemp -d)"
pids=()
cleanup() { for p in "${pids[@]:-}"; do kill "$p" 2>/dev/null || true; done; }
trap cleanup EXIT
if lsof -nP -iUDP:"$PORT" 2>/dev/null | grep -q .; then echo "udp/$PORT busy"; exit 1; fi

"$GODOT" --headless --path "$ROOT/game" -- --bot-client --lan --port="$PORT" --bot-role=host \
  --code-file="$WORK/code" --bot-character=bolt --bot-level="$LEVEL" >"$WORK/host.log" 2>&1 & host=$!; pids+=($host)
"$GODOT" --headless --path "$ROOT/game" -- --bot-client --lan --port="$PORT" --bot-role=join \
  --code-file="$WORK/code" --bot-character=umbra --try-wrong-code=ZZZZ >"$WORK/join.log" 2>&1 & join=$!; pids+=($join)
status=0
wait "$host" || status=1
wait "$join" || status=1
grep -h '^BOT_RESULT' "$WORK/host.log" "$WORK/join.log" | sed 's/^BOT_RESULT //' || true
fail() { echo "✘ $1 — logs in $WORK"; tail -25 "$WORK/host.log" "$WORK/join.log"; exit 1; }
[ $status -eq 0 ] || fail "a bot failed"
grep '^BOT_RESULT' "$WORK/host.log" | grep -q '"players":2' || fail "host did not see 2 racers in results"
grep '^BOT_RESULT' "$WORK/join.log" | grep -q '"wrongCodeRejected":true' || fail "wrong room code was not rejected"
grep '^BOT_RESULT' "$WORK/join.log" | grep -q '"sessionEnded":"The host closed the room."' || fail "joiner was not told the session ended"
sleep 2
if pgrep -f -- "--lan --port=$PORT" >/dev/null; then fail "LAN room server still running after the host left"; fi
echo "✔ LAN: host spawned room server, wrong code rejected, 2 racers raced, host leave ended the session, server exited"
