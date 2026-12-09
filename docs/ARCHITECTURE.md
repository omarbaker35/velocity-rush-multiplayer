# Architecture

The game client is a Godot 4 project at the repository root. Four modules sit beside it. `shared/` is the only place for cross-module data shapes.

```text
Godot UI (Rua’a)
    |  signals for lobby buttons
    |  HTTP only when offline mock is turned off
    v
Backend (Dalia)  ---- HTTP ---->  Agent (Omar)
    |                              mock by default
    |  stores players, games,
    |  room records, sessions
    |
Godot NetworkManager (Mu’min) owns the live ENet session
Standalone event server (Mu’min, TCP 7778) owns testable room events
    |
    v
shared contracts
```

The diagram in the task brief showed the backend in front of multiplayer. That does not fit this game. Real-time movement already runs on the Godot host. Putting that traffic through the REST API would fight the working lobby. The backend stores records. The multiplayer module stores live presence.

## Ownership

| Concern | Owner |
|---|---|
| Screens, theme, HUD shell, client settings | Rua’a Saleh, `ui/` |
| Saved players, games, room records, sessions, coach proxy | Dalia Moqadi, `backend/` |
| In-engine screen phase (`GameState` autoload) | Dalia Moqadi |
| Coach decisions and prompts | Omar Baker, `agent/` |
| ENet host, spawn, movement replication | Mu’min Awwad, `multiplayer/src/*.gd` |
| Room events, matchmaking, presence server | Mu’min Awwad, Python package in `multiplayer/` |
| Shared structs and event names | Everyone, changed only by pull request |

## What is intentionally not wired yet

- The Godot lobby still speaks ENet. It does not open TCP 7778.
- The Role 1 screens are wired through `ServiceBridge` (see `ui/README.md`). `POST /api/rooms` and `POST /api/coach` are on by default and best-effort. A failed backend does not cancel hosting.
- The saved room record still says `max_players` 4 while the Role 1 lobby and `NetworkManager` cap a room at 2.
- The client does not send `X-Player-Token` yet. Leave `AUTH_REQUIRED` false.
- A saved room row and a live ENet lobby do not share an id yet.

Those gaps are the integration work. They are not second copies of movement sync.
