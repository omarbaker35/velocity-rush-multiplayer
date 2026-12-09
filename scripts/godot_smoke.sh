#!/bin/sh
set -e
cd "$(dirname "$0")/.."
if [ -n "$GODOT_BIN" ]; then
  GODOT="$GODOT_BIN"
elif command -v godot >/dev/null 2>&1; then
  GODOT="godot"
else
  echo "Set GODOT_BIN to your Godot 4 executable." >&2
  exit 1
fi
"$GODOT" --headless --path . --quit-after 20
"$GODOT" --headless --path . ui/tests/smoke_test.tscn
"$GODOT" --headless --path . multiplayer/godot/network_smoke.tscn
"$GODOT" --headless --path . ui/tests/integration_smoke.tscn
"$GODOT" --headless --path . multiplayer/godot/disconnect_test.tscn
"$GODOT" --headless --path . multiplayer/godot/interpolation_test.tscn
"$GODOT" --headless --path . multiplayer/godot/prediction_test.tscn
"$GODOT" --headless --path . multiplayer/godot/online_flow_test.tscn
