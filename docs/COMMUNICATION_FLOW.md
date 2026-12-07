# Communication flow

Modules do not import each other's internals.

| From | To | How |
|---|---|---|
| UI | NetworkManager | Autoload calls. Host, join, ready, start, leave |
| UI | GameState | Autoload phase: menu, lobby, playing, paused, error, settings |
| UI | Backend | `ApiClient` HTTP. Skipped while Settings → "Use offline mock data" is on |
| UI | Agent | Not direct. `AIService` posts `/api/coach` on the backend. Offline replies stay inside the client when mock is on |
| Backend | Agent | `POST {AGENT_URL}/agent/process` |
| Backend | Multiplayer | No call. Do not open sockets from the backend |
| Agent | Backend database | Forbidden |
| Godot host | Peers | ENet RPC and `MultiplayerSynchronizer` |
| Event server | Event clients | TCP JSON lines. Independent of ENet |

## Offline development

- Rua’a can open the Godot project with mock data and never start Python.
- Dalia can run `python3 -m backend.src.main` and call it with curl.
- Omar can construct `CoachAgent` in tests or run `python3 -m agent.src.main` with `AGENT_PROVIDER=mock`.
- Mu’min can run the Godot lobby with two instances, or `python3 -m multiplayer.src.main`, without the backend.

## Avoiding cycles

`shared` imports nothing from `ui`, `backend`, `agent`, or `multiplayer`. Those four may import `shared`. They may not import each other. The Godot client is the composition root: it is allowed to call autoloads that live in the other folders.
