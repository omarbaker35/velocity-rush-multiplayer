# Team responsibilities

Names are taken from the project README. Do not rename the roles in code comments without a team agreement.

| Role | Name | Module | Owns |
|---|---|---|---|
| 1 UI/UX | Rua’a Saleh | `ui/` | Menu, lobby presentation, settings, HUD shell, theme, client API mock |
| 2 GDScript / game services | Dalia Moqadi | `backend/` and `scripts/player/` | Saved players, games, sessions, room records, `GameState`, the placeholder controller she will replace |
| 3 Multiplayer | Mu’min Awwad | `multiplayer/` | ENet lobby, spawn, movement replication, event server, matchmaking |
| 4 AI | Omar Baker | `agent/` | Coach interface, prompts, tools, mock provider, optional OpenAI transport |

Dalia leads integration pulls into `main`, as the original brief said. She does not take over realtime code to do that.

## Original checklist, still open

Rua’a: final theme, tile art, audio, responsive HUD for speed and rings once those exist.

Dalia: Sonic-style movement beyond the placeholder square, checkpoints, win/lose, export.

Mu’min: disconnect that returns everyone to the lobby without killing the whole app, and a decision on whether Godot should adopt the TCP event server or keep ENet as the only transport.

Omar: keep the key on the agent process, short replies, then the voice bonus.

## Directory rule

Work inside your module. A change under `shared/` needs a review from the other three, because every module reads those files.
