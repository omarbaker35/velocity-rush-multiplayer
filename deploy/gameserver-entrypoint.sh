#!/bin/sh
# Starts one authoritative match server. Required env (from the secret store, never baked in):
#   MATCH_TICKET_SECRET, SERVER_API_KEY   shared with the backend
#   PUBLIC_HOST                           address players connect to (DNS name or IP)
#   RING_RUSH_BACKEND                     backend base URL (e.g. http://backend:8080)
# Optional: SERVER_ID (default gs-<hostname>-<port>), GAME_PORT (7777), MIN_PLAYERS (2)
set -eu
: "${MATCH_TICKET_SECRET:?MATCH_TICKET_SECRET is required}"
: "${SERVER_API_KEY:?SERVER_API_KEY is required}"
: "${PUBLIC_HOST:?PUBLIC_HOST is required}"
: "${RING_RUSH_BACKEND:?RING_RUSH_BACKEND is required}"
exec /opt/godot --headless --main-pack /app/server.pck -- --server \
  --port="${GAME_PORT:-7777}" --min-players="${MIN_PLAYERS:-2}"
