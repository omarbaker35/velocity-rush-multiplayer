# Networking (Role 3 — Mu’min Awwad)

The in-game host still runs `multiplayer/src/network_manager.gd` (ENet, UDP 7777). The standalone event server in this module is a separate process on TCP 7778 and does not replace that host. See `multiplayer/README.md`.

- Transport: ENet over **UDP port 7777**, up to 4 players.
- The host is the authority. Clients send requests; the host updates and broadcasts state.
- Same machine: Debug → Customize Run Instances → 2, Host in one, Join in the other (empty IP).
- Same LAN: join with the host's local IP and allow UDP 7777 through the host's firewall.

## API (`NetworkManager` autoload)

| Call / signal | Use |
|---|---|
| `host_game(name)`, `join_game(name, ip)`, `leave_game()` | Session control |
| `set_ready(bool)`, `can_start()`, `start_match()` | Lobby flow (start is host only) |
| `players` | `peer_id -> {name, ready}` |
| `players_changed`, `connection_succeeded`, `connection_failed`, `server_closed` | UI updates |
| `match_started(match_seed)`, `match_ended` | Load / unload the level |

## Movement sync (placeholder player)

- `TestLevel` spawns one `PlaceholderPlayer` per lobby entry through `MultiplayerSpawner`.
- The owner sends input to the host every physics tick; only the host simulates; `MultiplayerSynchronizer` sends positions back.
- Controls: arrow keys and Space.
- No client-side prediction or interpolation yet, so clients will feel network latency.

To plug in Role 2's player: take `peer_id` and `display_name`, read input only on the owning peer, simulate only on the host, and replicate whatever state animations need.
