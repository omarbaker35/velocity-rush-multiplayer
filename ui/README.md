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

## Role 1 screens and service integration

The game now starts at Rua'a's Role 1 menu, `scenes/ui/MainMenu.tscn` (screens in `scenes/ui`, scripts in `scripts/ui`, art and audio in `assets/`, API in `docs/INTEGRATION.md`). Those screens are not edited. The `ServiceBridge` autoload (`ui/integration/service_bridge.gd`) attaches a `ServiceLink` child to each screen as it enters the tree and turns off that screen's mock:

| Screen | Link | Connected to |
|---|---|---|
| `LobbyScreen` | `lobby_link.gd` | `NetworkManager` host/join/ready/start/leave on UDP 7777 (two seats), plus `ApiClient.create_room` (best effort) |
| `CoachChat` | `coach_link.gd` | `AIService.ask` -> backend `POST /api/coach` -> agent. Shows an error with Retry when it falls back to an offline tip |
| `SettingsMenu` | bridge | Copies the player name into `SettingsStore`, which the services read |

When the host starts, every peer adds `ui/integration/online_race.tscn` at `/root/OnlineRace`: the networked `TestLevel` with the Role 1 HUD, Pause and CoachChat. The HUD shows timer, speed, position and progress from the replicated players. Rings and a finish line are not in the game yet. Single Player still opens Rua'a's mock race (`RacePreview.tscn`), but its coach is real.

`SettingsStore.use_mock` now defaults to `false`. `ApiClient` and `AIService` still fall back to offline data when the backend is down. `scenes/ui/UIPreview.tscn` keeps its mocks for UI testing.

Test: `godot --headless --path . ui/tests/integration_smoke.tscn` (also in `scripts/godot_smoke.sh`).

## Technology

Godot 4, GDScript, Control nodes. No extra UI framework.

## Run

Open the repository in Godot 4.3+ and press F5. The main scene is `scenes/ui/MainMenu.tscn`. Start `sh scripts/start_services.sh` for real coach answers and room records. Without it the game still runs on offline fallbacks.

The older starter screens are still in `ui/screens/` and are used by `ui/tests/smoke_test.tscn`.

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
