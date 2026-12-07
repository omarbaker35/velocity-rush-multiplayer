# UI

**Owner:** Rua’a Saleh

## Purpose

Godot screens for the client: main menu, lobby, settings, loading, error, and the match shell. The lobby buttons call `NetworkManager`. Profiles and the coach use mock data until Settings turns that off.

## Responsibilities

- Screen flow and theme
- Reusable `PlayerInfo` row
- `ApiClient` and `SettingsStore`
- No match rules and no peer sockets

## Layout

```text
ui/
├── screens/       main menu, lobby, settings, game, loading, error
├── components/    player info row
├── services/      API client, mock roster, local settings
├── src/           screen scripts
├── assets/        theme
└── tests/         headless scene smoke test
```

## Technology

Godot 4, GDScript, Control nodes. No extra UI framework.

## Run

Open the repository in Godot 4.3+ and press F5. The main scene is `ui/screens/main_menu.tscn`. The roster shows four sample players without the backend.

To call the real backend, open Settings, turn off "Use offline mock data", save, and start `python3 -m backend.src.main`.

## Test

```bash
GODOT_BIN=/path/to/Godot godot --headless --path . ui/tests/smoke_test.tscn
```

Run that from the repository root.

## Talks to

| Module | How |
|---|---|
| Multiplayer | `NetworkManager.host_game`, `join_game`, `set_ready`, `start_match`, `leave_game` |
| Backend | `GET /api/players`, `POST /api/rooms`, and through `AIService` `POST /api/coach` |
| Agent | Only through the backend. Mock replies live in `agent/src/ai_service.gd` when offline |

## Next

Replace the theme and placeholder colors, add the real HUD for speed and rings when Dalia adds those values, and hook button transitions with Tweens. Keep signals pointed at the autoloads instead of copying network code into the screens.
