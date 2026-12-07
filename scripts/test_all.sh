#!/bin/sh
set -e
cd "$(dirname "$0")/.."
python3 -m unittest discover -s shared/tests -t .
python3 -m unittest discover -s backend/tests -t .
python3 -m unittest discover -s agent/tests -t .
python3 -m unittest discover -s multiplayer/tests -t .
