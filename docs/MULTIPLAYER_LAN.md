# Two-window LAN multiplayer

Every player runs **their own game instance** (a separate OS process and window), so each has its own
viewport, camera, HUD and input. Split-screen is not used. LAN rooms need no account and no backend.

## How it works

```
 Window 1 (host)                 room server (headless child of window 1)          Window 2
 ┌──────────────┐  ENet/UDP      ┌──────────────────────────────────────┐  ENet/UDP ┌──────────────┐
 │ MatchClient  │◄──────────────►│ MatchServer --lan --code=ABCD         │◄─────────►│ MatchClient  │
 │ own camera   │ 127.0.0.1:7777 │ authoritative sim, rings, finishes    │ LAN IP    │ own camera   │
 └──────────────┘                │ UDP 7778: answers LAN discovery       │           └──────────────┘
                                 └──────────────────────────────────────┘
```

* **HOST GAME** (`Net.host_lan`): the window starts `<same executable> --headless -- --server --lan
  --code=ABCD --owner=<window id> --parent-pid=<pid>` and joins it over localhost like any player. It
  reuses the same authoritative `MatchServer` as online play (prediction, reconciliation,
  interpolation, server-owned pickups/finishes). The host's code path matches everyone else's.
* **JOIN GAME** (`Net.join_lan`): address + 4-letter room code, or pick a room under *Rooms on your
  network* (UDP broadcast query on port 7778). A wrong code is rejected.
* **Identity / authority**: each window has a random client id (`Net.client_id`). The server binds
  every ENet peer to one slot keyed by that id, so duplicate connections rebind instead of spawning
  a second racer. Server→client RPCs are `authority`-only, client→server RPCs are re-validated, and a
  client can only submit inputs for its own slot. Server relay is off, so clients can't message each other.
* **Session end**: if the host presses Leave, everyone gets "The host closed the room." If the host
  window disappears (crash or force quit), the server sees that its parent process is gone (`kill -0`
  on macOS/Linux), or that the host's link has been down for 8 s (all platforms). It tells everyone
  "The host's game window closed." and exits. An empty room exits after 60 s.
* **Disconnects**: non-host players who drop mid-race keep their slot for 30 s and reconnect automatically.
* **Status**: lobby shows ping per player, connection state, host crown, and the window title shows
  `Velocity Rush — P1 Name (host)` so side-by-side windows are easy to tell apart.

## Playing

| Setup | Steps |
|---|---|
| One computer | Multiplayer → HOST GAME → **OPEN 2ND GAME WINDOW**, or start a second copy (macOS: `open -n "/Applications/Velocity Rush.app"`) and JOIN GAME with `127.0.0.1` + the code |
| Two computers, same network | Host presses HOST GAME; the room screen shows its LAN address and code. Other player: JOIN GAME with that address + code, or SEARCH |
| Command line | `--lan-host [--code=ABCD] [--level=shores_1] [--port=7777]` / `--lan-join=HOST:PORT --code=ABCD` (+ `--player-name=`, `--character=bolt|umbra`) |

Firewalls must allow UDP 7777 (game) and 7778 (discovery) on the host. macOS and Windows ask on first host.

## Internet play — not implemented for LAN rooms

LAN rooms work on localhost and on one local network. They do **not** traverse NAT. Internet play
is the separate **Online** tab: backend matchmaking allocates a dedicated `MatchServer` with signed
tickets (see `NETWORK_PROTOCOL.md`, `DEPLOYMENT.md`). That path is tested locally
(`scripts/e2e_multiplayer.sh`), but no public server is deployed. Exposing a LAN host to the internet
would need port forwarding or a relay. Because the LAN room server is the same `MatchServer`, a relay
or dedicated host can run it unchanged.

## Tests

* `scripts/e2e_lan.sh`: two independent Godot processes. The host spawns the room server, the joiner's wrong
  code is rejected, both race, results list exactly 2 racers (no duplicates), and the host leaving ends
  the session for the joiner and the server process exits.
* Manual/automated check done for this release: two windows of the **exported macOS app** raced
  4 times (`--lan-host` / `--lan-join` + `--demo-bot`). Killing the host window mid-race ended the session
  for the other player with no leftover processes.
