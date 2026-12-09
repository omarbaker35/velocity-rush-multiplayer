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
| `end_match()` | Host only: everyone returns to the lobby, still connected; ready flags reset |
| `send_input(direction, jump)`, `get_input(peer_id)` | The owning peer sends input each tick; the host reads it to simulate |
| `players` | `peer_id -> {name, ready}` |
| `players_changed`, `connection_succeeded`, `connection_failed`, `server_closed` | UI updates |
| `match_started(match_seed)`, `match_ended` | Load / unload the level |

## Disconnects

| Who goes | What happens |
|---|---|
| A client leaves or crashes, 2+ players remain | The host removes that square; the match goes on |
| A client leaves or crashes, the host is left alone | The match ends; the host is back in its lobby, still hosting and open to new joins |
| The host calls `end_match()` | Every peer returns to the lobby, connected; press Ready again |
| The host leaves or crashes | Clients disconnect and see "Host closed the game." in the lobby |

A peer that goes silent (crashed process, pulled cable) is dropped after 3–6 s (`PEER_TIMEOUT`), not ENet's 30 s default.

## Movement sync (placeholder player)

- `TestLevel` spawns one `PlaceholderPlayer` per lobby entry through `MultiplayerSpawner`.
- The owner sends input to the host every physics tick; only the host simulates.
- The host stamps each position with its clock (`NetInterpolation.net_state`, about 60 per second). Clients draw every square 50 ms in the past, blending between the two snapshots around that moment (`multiplayer/src/snapshot_buffer.gd`). Jitter, lost packets and out-of-order packets no longer show as stutter. A jump over 200 px snaps instead of sliding.
- Controls: arrow keys and Space.
- No client-side prediction yet. Your own square answers your keys after the round trip plus the 50 ms delay.

To plug in Role 2's player: take `peer_id` and `display_name`, call `NetworkManager.send_input()` only on the owning peer, simulate only on the host from `NetworkManager.get_input(peer_id)`, and replicate whatever state animations need. For position, keep the `NetInterpolation` child and replicate `NetInterpolation:net_state`, not `.:position`: replicating both makes the square fight between two positions. Do not send input with an RPC on the player node: when a match ends, packets still in flight would target a node the host has already freed.
