# API contracts

Version `1.0.0`. Machine-readable copies live in `shared/schemas/` and `shared/types/models.py`. Event name strings are repeated in `shared/constants/events.gd` so Godot can use them without importing Python. Change the Python list, the GDScript list, and this document in the same pull request.

## Error body

```json
{"error": {"code": "validation_error", "message": "name is required"}}
```

## REST (backend)

| Method | Path | Body | Success |
|---|---|---|---|
| GET | `/health` | — | `{"status":"ok","service":"backend"}` |
| GET | `/api` | — | endpoint list |
| GET | `/api/players` | — | `{"players":[...]}` |
| POST | `/api/players` | `{"name":"Dalia"}` | `201 {"player":{...token...}}` |
| GET | `/api/players/{id}` | — | `{"player":...}` |
| GET / POST | `/api/games` | `{"name":"Hill"}` | game `status` starts as `created` |
| GET / POST | `/api/rooms` | `{"name":"Hill","host_player_id":"..."}` or `{"name":"Hill","host_name":"Dalia"}` | room `status` starts as `open`, `max_players` 4 |
| GET / POST | `/api/sessions` | `{"game_id","room_id"}` | session `status` starts as `pending` |
| POST | `/api/coach` | AgentRequest | AgentResponse from the agent process |

Names are trimmed and cut to 16 characters, matching the Godot lobby. An empty name is rejected.

`GET /api` is the human-readable route list. There is no separate documentation server.

When `AUTH_REQUIRED=true`, every POST except `POST /api/players` needs header `X-Player-Token` from player creation. The default is false.

## Agent

| Method | Path | Body |
|---|---|---|
| GET | `/health` | — |
| POST | `/agent/initialize` | `{}` |
| POST | `/agent/process` | AgentRequest |
| GET | `/agent/state` | — |
| POST | `/agent/reset` | `{}` |

AgentRequest:

```json
{"request_id":"ui-1","player_id":"Dalia","message":"How do I jump?","context":{}}
```

AgentResponse:

```json
{"request_id":"ui-1","message":"Jump with Space. The host simulates the jump.","provider":"mock","tool_used":"hint:jump","error":null}
```

The Python object is `CoachAgent`: `initialize()`, `process(dict)`, `get_state()`, `reset()`.

## Multiplayer events

One JSON object per TCP line on port 7778.

```json
{"event":"room:join","payload":{"room_id":"ab12"}}
```

| Event | Who sends it | Payload |
|---|---|---|
| `player:connect` | client, then server | `player_id`, `name`, `token` on the server reply; `reconnected` |
| `player:disconnect` | server | `player_id`, optional `room_id` |
| `room:create` | client | `room_name` |
| `room:join` | client | `room_id`. Empty means matchmaking |
| `room:leave` | client | `{}` |
| `game:start` | host | `{}`. Server adds `seed` |
| `game:state` | server | `room_id`, `phase` (`lobby`, `playing`, `ended`), `players`, `seed`, `last_action` |
| `game:action` | client | `action` `ready` or `input`, plus `data` |
| `game:end` | host, or server if the host drops | `room_id`, `reason` |

Start requires two connected players who are all ready. The host leaving ends the room. A non-host disconnect keeps the seat so the same `player_id` and `token` can reconnect.

`error` is a server line, not a game event: `{"event":"error","payload":{"code","message"}}`.

## Godot lobby API

Unchanged behavior, new path `res://multiplayer/src/network_manager.gd`:

- `host_game(name)`, `join_game(name, ip)`, `leave_game()`
- `set_ready(bool)`, `can_start()`, `start_match()`
- signals `players_changed`, `connection_succeeded`, `connection_failed`, `server_closed`, `match_started`, `match_ended`
