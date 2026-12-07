# Multiplayer

**Owner:** Mu’min Awwad

## Purpose

Two layers, one owner:

1. **Godot ENet host** (`src/network_manager.gd`, `src/test_level.gd`) — the playable lobby on UDP 7777. This is the code that already synced the placeholder players. It was moved here without changing its rules.
2. **Event server** (`python3 -m multiplayer.src.main`) — rooms, presence, matchmaking, and the shared events on TCP 7778. Use it to develop and test the protocol without launching two Godot windows.

The event server does not replace the ENet host. Do not bind it to port 7777.

## Responsibilities

- Connection, join, leave, ready, start, input events, disconnect, reconnect
- Host authority: only the host starts or ends a match
- Spawn and position sync for the placeholder player
- No player database and no coach prompts

## Layout

```text
multiplayer/
├── src/            Godot autoload and scripts, plus the Python entry point
├── rooms/          live room
├── matchmaking/    join an open lobby when room_id is empty
├── events/         outbound envelopes
├── state/          Hub
├── networking/     TCP JSON lines
├── godot/          headless host smoke test
└── tests/          protocol tests
```

## Technology

Godot 4 `ENetMultiplayerPeer`, `MultiplayerSpawner`, `MultiplayerSynchronizer`. Python 3.11+ `asyncio` for the event server.

## Run

Godot: F5, Host, then a second instance with an empty IP. See `docs/networking.md`.

Event server:

```bash
python3 -m multiplayer.src.main
```

Send a line:

```bash
printf '%s\n' '{"event":"player:connect","payload":{"player_id":"p1","name":"Mumin"}}' | nc 127.0.0.1 7778
```

## Test

```bash
python3 -m unittest discover -s multiplayer/tests -t .
GODOT_BIN=/path/to/Godot godot --headless --path . multiplayer/godot/network_smoke.tscn
```

## Talks to

The UI calls the autoload. The event server speaks `shared` event names only. It does not read SQLite. A saved room created by the backend is a different record until the team chooses a shared room id.

## Next

Decide with Dalia whether the Godot lobby should emit these TCP events in addition to ENet, or stay on ENet and keep this server as the contract test bed. Add a disconnect path that returns the remaining players to the lobby scene without dropping the whole host when only a client leaves. That last case already removes the leaver’s square on the host; the UI return trip is the missing piece for a client whose process dies.
