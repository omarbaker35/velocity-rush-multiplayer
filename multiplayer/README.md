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
godot --headless --path . multiplayer/godot/disconnect_test.tscn
godot --headless --path . multiplayer/godot/interpolation_test.tscn
godot --headless --path . multiplayer/godot/prediction_test.tscn
godot --headless --path . multiplayer/godot/online_flow_test.tscn
```

`disconnect_test` hosts on UDP 7791, launches three client processes, and kills them with SIGKILL mid-match. It checks that the match goes on while two or more players remain, that `end_match()` returns clients to the lobby still connected, that the match ends by itself when the host is left alone, and that the lobby accepts a new client afterwards.

`interpolation_test` first runs `SnapshotBuffer` on a simulated network (20–50 ms latency, 5% loss, out-of-order packets) and compares it with drawing the newest snapshot. Then it hosts on UDP 7792 with one client process at 60 fps and checks that the client sees the host's square move every frame and settle where the host has it.

`prediction_test` runs a real `NetSync` in owner mode against a simulated host 100 ms away each way, through `NetworkManager`'s real input queue, with 10% of input packets lost. The square must move on the tick the key goes down, with no correction while the host agrees and exactly one after a host-side knockback. Then it hosts on UDP 7793 with one client process: the client runs and jumps with no correction at all, and follows when the host shoves its square.

`online_flow_test` drives the real Role 1 screens (`Lobby` to `OnlineRace` and back) with a host and a client process on UDP 7794. After `end_match()` both peers must be back in the lobby's room view, still connected; after the client crashes in a second match the host must be back in its room view, still hosting. Any engine error in either process fails it.

## Talks to

The UI calls the autoload. The event server speaks `shared` event names only. It does not read SQLite. A saved room created by the backend is a different record until the team chooses a shared room id.

## Next

Decide with Dalia whether the Godot lobby should emit these TCP events in addition to ENet, or stay on ENet and keep this server as the contract test bed.

Give the host an "End match" button in the game screen that calls `NetworkManager.end_match()` (Rua’a’s screen; the call already exists and is tested).
