# Shared contracts

No single developer owns this folder. A change needs a pull request and a note in `docs/API_CONTRACTS.md`.

## Layout

```text
shared/
├── contracts/   validation, errors, ownership
├── types/       Player, Game, GameSession, Room, GameState, GameEvent, AgentRequest, AgentResponse
├── constants/   event names in Python and GDScript
├── schemas/     JSON Schema
└── tests/
```

`json_server.py` and `env.py` are local-dev helpers for the three Python processes. They are not game data.

Import `shared` from the other Python modules. Do not import those modules from here.
