#!/bin/sh
set -e
cd "$(dirname "$0")/.."
python3 -m backend.src.main &
python3 -m agent.src.main &
python3 -m multiplayer.src.main &
wait
