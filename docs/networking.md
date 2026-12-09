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
| `send_input(seq, direction, jump)`, `take_inputs(peer_id)` | Used by `NetSync`: the owner sends numbered inputs; the host takes them in order to simulate |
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
- Controls: arrow keys and Space.
- Each player has a `NetSync` child (`multiplayer/src/net_sync.gd`). It plays three roles:

| Peer | What it does with a player |
|---|---|
| Host | Simulates it from its owner's real inputs, in order. Nothing arrived yet: the player holds still that tick. Inputs piled up: two per tick until caught up. Then replicates `[position, host time, state, last input seq]` about 60 times a second. |
| Owner (client) | **Predicts.** Its keys move its own square on the same tick. Each input is numbered and sent with the previous three, so one lost packet loses nothing. When the host's state arrives, it rewinds to it and replays the inputs the host has not used yet. |
| Everyone else | **Interpolates.** Draws the square 50 ms in the past, blending between the two snapshots around that moment (`snapshot_buffer.gd`). A jump over 200 px snaps instead of sliding. |

Because the host never invents an input, it ends where the owner predicted. The owner is corrected only when the host does something the owner could not know about, such as a hit or knockback. A client whose packets stop arriving holds still on the host until they resume.

Corrections snap for now: the owner jumps to the corrected position in one frame. If hits or knockbacks become common, blend the visual over a few frames.

## Plugging in Role 2's player

Keep the `NetSync` child and the `Sync` synchronizer from `PlaceholderPlayer.tscn`, replicating `NetSync:net_state` and nothing else for movement. Replicating `.:position` too makes the square fight between two positions. Then give the player:

| Member | Contract |
|---|---|
| `peer_id: int` | The peer that controls it; the spawner sets it |
| `read_input() -> Array` | `[direction: float, jump: bool]` for this tick, from the local keys |
| `step(direction, jump, delta)` | One tick of movement. Depends only on the input and the captured state |
| `capture_state() -> Array` | Everything `step()` reads: position, velocity, floor contact, and later spin or ground angle |
| `restore_state(state: Array)` | Puts all of that back |

`step()` must not read `is_on_floor()` from an earlier call or any other hidden state: a replay starts from `restore_state()`, and whatever it does not restore will differ from the host. `PlaceholderPlayer` keeps floor contact in `_on_floor` for this reason. A new input (say, down for a spin dash) means adding it to `read_input()`, `step()`, and `NetworkManager.send_input()` / `_queue_inputs()` validation.

Do not send input with an RPC on the player node: when a match ends, packets still in flight would target a node the host has already freed.
