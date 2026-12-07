# Backend

**Owner:** Dalia Moqadi

## Purpose

Persistent players, games, room records, and game sessions. The process also forwards coach text to Omar's agent. It does not run the realtime lobby and it does not move characters.

`backend/src/game_state.gd` is the in-engine screen phase autoload (menu, lobby, playing, paused). That is client state, not the database.

The placeholder body Dalia will replace is still `scripts/player/placeholder_player.gd`.

## Responsibilities

- SQLite schema and repositories
- Validation, errors, logging
- Optional `X-Player-Token` checks when `AUTH_REQUIRED=true`
- Coach proxy only. No prompt logic here

## Layout

```text
backend/
├── src/            process entry, config, GameState autoload
├── routes/         path table
├── controllers/    HTTP responses
├── services/       catalog and coach proxy
├── models/         ids and timestamps
├── database/       SQLite
├── middleware/     auth and AppError
└── tests/
```

## Technology

Python 3.11+, standard library HTTP and SQLite. Godot 4 for `game_state.gd`.

## Run

```bash
python3 -m backend.src.main
curl http://127.0.0.1:8000/health
curl http://127.0.0.1:8000/api
curl -X POST http://127.0.0.1:8000/api/players -H 'Content-Type: application/json' -d '{"name":"Dalia"}'
```

Coach forwarding needs the agent on port 8001. The other routes do not.

## Test

```bash
python3 -m unittest discover -s backend/tests -t .
```

## Talks to

| Module | How |
|---|---|
| UI | REST above. The client falls back to mock data if this process is down |
| Agent | `POST /agent/process` |
| Multiplayer | No direct call. Live rooms stay in Mu’min’s module |
| Shared | `Player`, `Game`, `Room`, `GameSession`, `AgentRequest` |

## Next

Grow the placeholder player into the real movement controller, add checkpoints only when the team agrees the rule, and persist a session id when the host starts a match. Do not accept position updates on this API.
