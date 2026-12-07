# Game overview

Velocity Rush is a Sonic-style indie game in Godot 4: a speed-and-platform race with rings planned, a host/join lobby, and an in-game text coach.

This starter does not add new match rules. It keeps the playable pieces that were already in the repository and gives each role a module to extend.

## Documented features

| Feature | Status in this repository |
|---|---|
| Main menu, lobby, settings, loading, error, pause shell | UI foundation is in place |
| Host / join on UDP 7777, up to 4 players, ready, host start | Working in `NetworkManager` |
| Placeholder player: arrows to move, Space to jump, host simulates | Working in `scripts/player/placeholder_player.gd` |
| Text coach | Mock agent works with no API key. Voice is still a bonus |
| Rings, checkpoints, final art, full Sonic physics | Not built. Do not invent them in shared contracts |

## What a match is today

1. A player hosts or joins the lobby.
2. At least two players toggle Ready.
3. The host starts. Every peer loads the same test level.
4. The level spawns one colored square per lobby player.
5. Each owner sends input. Only the host moves the bodies and replicates positions.

Leaving the match returns to the lobby. If the host leaves, the session ends.
