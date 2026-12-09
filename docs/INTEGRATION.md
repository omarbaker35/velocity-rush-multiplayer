# Integration Guide – Signals, Public Methods & Data Formats
**Role 1 (UI/UX, Rua'a Saleh) → Role 2 (Dalia), Role 3 (Mu'min), Role 4 (Omar)**

The Role 1 screens contain **no networking, no race logic and no AI backend**. Each screen:
1. **emits signals** when the player does something, and
2. offers **public methods** that other roles call to update what is shown.

Every screen has `auto_navigate` (Inspector, default **true**). When it is true, a screen can change scenes by itself (useful for standalone testing). For the real game, **Role 2 can set `auto_navigate = false`** and handle navigation in `GameState`. The signals are emitted either way.

Mock helpers (`scripts/ui/mock/*`, the `MockBackend` and `MockCoach` nodes, and `RacePreview.tscn`) are **clearly marked “MOCK”**. Remove them, or switch them off with the export flags, when the real systems are connected.

---

## Shared data formats

### Player (lobby, HUD, results)
```gdscript
{
	"id": 1,                 # multiplayer peer id (int)
	"name": "Ruaa",
	"avatar": 0,             # 0..3 -> colour + avatar slot (blue, magenta, green, gold)
	"is_host": true,
	"is_ready": false,
	"is_local": true,        # this machine's player
	"connection": "connected", # "connected" | "connecting" | "lagging" | "disconnected"
	"ping_ms": 42
}
```
### Opponent (HUD)
`{ "id", "name", "avatar", "rings": int, "position": int (1 = first), "progress": 0.0..1.0, "finished": bool, "connection": String }`
### Results
* Single player: `{ "completed": bool, "time": float seconds, "rings": int, "lives": int, "best_time": float (-1 = none) }`
* Multiplayer: an `Array` of `{ "id", "name", "avatar", "time" (-1 = DNF), "rings", "finished", "progress", "is_local" }` (the screen sorts it).

`UIRouter.session` (static Dictionary) carries `mode`, `players` and `results` between scenes when `auto_navigate` is used.

---

## MainMenu.tscn – `MainMenuScreen`
| Signals | When |
|---|---|
| `single_player_pressed` | “Single Player” |
| `multiplayer_pressed` | “Multiplayer” |
| `settings_pressed` | “Settings” (the Settings overlay opens by itself) |
| `exit_pressed` | “Exit Game” (calls `get_tree().quit()` only if auto_navigate) |

## Lobby.tscn – `LobbyScreen` (for Role 3)
| Signal | Arguments |
|---|---|
| `host_requested` | `player_name: String, port: int, max_players: int` (2, 3 or 4) |
| `join_requested` | `player_name: String, address: String, port: int` (already validated) |
| `ready_changed` | `is_ready: bool` |
| `start_race_requested` | – (host only, button enabled when ≥ 2 players and all ready) |
| `max_players_changed` | `max_players: int` (host changed it inside the room) |
| `disconnect_requested` | – (Leave / Cancel / Back while connected) |
| `back_to_menu_requested` | – |

| Method | Use |
|---|---|
| `show_connecting(message)` | Show the “connecting…” state |
| `show_room(is_host, max_players, local_player_id, address_hint)` | Call after hosting or joining succeeded |
| `set_players(players: Array)` | Replace the whole list (simplest: call on every sync) |
| `upsert_player(player)` / `remove_player(id, reason)` / `set_player_ready(id, ready)` | Small updates |
| `set_max_players(n)` | 2–4. Empty “open slot” cards fill the rest |
| `set_connection_status(LobbyScreen.ConnectionStatus.X, message)` | OFFLINE, CONNECTING, CONNECTED, HOSTING, FAILED, DISCONNECTED |
| `show_error(message)` | e.g. “Port already in use”, “Connection timed out” |
| `show_disconnected(reason)` | Host left or connection lost → back to Host/Join |
| `show_toast(message, is_error)` | Short message at the bottom |
| `get_player_name()` / `get_players()` / `is_local_player_ready()` | Read values |

**Example (Role 3 NetworkManager):**
```gdscript
# In the scene that owns the lobby (set lobby.use_mock_backend = false):
lobby.host_requested.connect(func(player_name, port, max_players):
	var err := NetworkManager.host(port, max_players, player_name)
	if err != OK:
		lobby.show_error("Could not host on port %d" % port)
	else:
		lobby.show_room(true, max_players, multiplayer.get_unique_id(), "Port %d" % port)
)
lobby.join_requested.connect(func(player_name, ip, port): NetworkManager.join(ip, port, player_name))
NetworkManager.connected_ok.connect(func(): lobby.show_room(false, NetworkManager.max_players, multiplayer.get_unique_id()))
NetworkManager.connection_failed.connect(func(): lobby.show_error("Connection failed"))
NetworkManager.players_changed.connect(lobby.set_players)        # Array of player dictionaries
NetworkManager.server_disconnected.connect(func(): lobby.show_disconnected("Host closed the room"))
lobby.ready_changed.connect(NetworkManager.set_local_ready)      # your RPC
lobby.start_race_requested.connect(NetworkManager.start_race)    # host -> rpc to load the level
lobby.disconnect_requested.connect(NetworkManager.leave)
```
(`NetworkManager` names are only examples; use Role 3's real API.)

## HUD.tscn – `RaceHUD` (for Role 2 and Role 3)
| Signal | |
|---|---|
| `coach_button_pressed` | Open the chat (`coach_chat.toggle()`) |
| `pause_button_pressed` | Open the pause menu |
| `countdown_finished` | After `play_countdown()` says GO! |

| Method | |
|---|---|
| `set_mode(UIRouter.Mode.SINGLE_PLAYER / MULTIPLAYER)` | Hides or shows rivals + position |
| `set_local_player({id, name, avatar})` | |
| `set_speed(speed, max_speed)` | Bar turns into a gold BOOST bar when speed ≥ max |
| `set_rings(n)` / `set_lives(n)` | Animated (ring pulse + sound / life-lost flash) |
| `set_time(seconds, time_limit = -1)` | Turns red in the last 10 s if a limit is given |
| `set_race_position(pos, total)` | “2ND/4” |
| `set_local_progress(0..1)` | Marker on the race progress track |
| `set_opponents(array)` / `update_opponent(dict)` / `remove_opponent(id)` | **Dynamic: any number of rivals** (not fixed to 2 players) |
| `show_message(text, color, duration)` | “CHECKPOINT!”, “FINISH!” … |
| `play_countdown(from = 3)` | Awaitable: `await hud.play_countdown()` |
| `set_coach_button_visible(bool)` | |

```gdscript
# Role 2 player controller / GameState (example)
hud.set_speed(player.velocity.length(), player.max_speed)
GameState.rings_changed.connect(hud.set_rings)
# Role 3: every sync tick
hud.set_opponents(NetworkManager.get_opponent_states())
```

## Pause.tscn – `PauseMenu`
| Signals | `resume_pressed`, `settings_pressed`, `coach_pressed`, `quit_to_menu_pressed`, `menu_opened(is_multiplayer)`, `menu_closed` |
|---|---|
| Methods | `open(is_multiplayer)`, `close()`, `toggle(is_multiplayer)`, `is_open()` |
| Exports | `pause_tree_in_single_player` (default true), `handle_escape_key` (default true) |

**Multiplayer rule:** `open(true)` never sets `get_tree().paused`. The shared race keeps running for everyone. Role 2 should use `menu_opened` / `menu_closed` to ignore only the **local** player’s input while the menu is open.

## Settings.tscn – `SettingsMenu`
Signals: `settings_changed(settings: Dictionary)`, `closed`. Methods: `open()`, `close()`.
Values are saved in `user://velocity_rush_settings.cfg` by `UISettings`:
`master_volume, music_volume, sfx_volume (0..1), fullscreen, vsync, screen_shake, player_name`.
Read them anywhere with `UISettings.get_value("player_name")`.

## GameOver.tscn – `GameOverScreen`
Signals: `retry_pressed`, `back_to_lobby_pressed`, `main_menu_pressed`.
Methods: `show_single_results(dict)`, `show_multiplayer_results(array)`.
When it is opened with `UIRouter.show_results(results)`, it reads `UIRouter.session["results"]` by itself.

## CoachChat.tscn – `CoachChat` (for Role 4)
| Signal | |
|---|---|
| `message_submitted(text)` | Player sent a message (trimmed, max 200 chars). Send it to the LLM. |
| `retry_requested(last_message)` | Player pressed Retry on the error banner |
| `opened` / `closed` | |

| Method | |
|---|---|
| `set_loading(bool)` | Shows “Coach Velo is thinking…”, blocks Send |
| `add_coach_message(text)` / `add_player_message(text)` / `add_system_message(text)` | |
| `show_error(message, can_retry = true)` / `clear_error()` | Timeouts, HTTP errors |
| `set_offline(bool, reason)` | **Offline fallback**: answers from local tips, no AI call |
| `get_history()` | Array of `{sender, text}` to send as context |
| `open()` / `close()` / `toggle()` / `clear_history()` | |

```gdscript
# Role 4 (NobodyWho / HTTPRequest) – set coach_chat.use_mock_responder = false first
coach_chat.message_submitted.connect(func(text):
	coach_chat.set_loading(true)
	AIService.ask(text, coach_chat.get_history())
)
coach_chat.retry_requested.connect(func(text): AIService.ask(text, coach_chat.get_history()))
AIService.reply_received.connect(func(reply):
	coach_chat.set_loading(false)
	coach_chat.add_coach_message(reply)
)
AIService.request_failed.connect(func(err): coach_chat.show_error("Coach unavailable: %s" % err))
AIService.model_unavailable.connect(func(): coach_chat.set_offline(true))
```

## Putting the HUD, Pause and Chat in the real level (Role 2)
Use `scenes/ui/RacePreview.tscn` as the example. Add a `CanvasLayer` (layer 10) to the gameplay scene, then instance `HUD.tscn`, `Pause.tscn` and `CoachChat.tscn` inside it, in that order. Connect:
```gdscript
hud.coach_button_pressed.connect(coach_chat.toggle)
hud.pause_button_pressed.connect(func(): pause.open(UIRouter.is_multiplayer()))
pause.coach_pressed.connect(coach_chat.open)
```
Then point `UIRouter.gameplay_scene` to the real gameplay scene, e.g. in `GameState._ready()`:
`UIRouter.gameplay_scene = "res://scenes/levels/Level1.tscn"`.

## Helper classes (static, no Autoload needed)
| Class | Purpose |
|---|---|
| `UIRouter` | Scene paths, `session` data, `go_to()`, `start_single_player()`, `open_lobby()`, `start_multiplayer_race(players)`, `show_results(results)` |
| `SceneTransition` | `SceneTransition.change_scene(path)` – fade |
| `UIAudio` | `play_sfx(name)`, `play_music("menu"/"race")`, `set_bus_volume(bus, 0..1)` |
| `UISettings` | Load/save/apply UI settings |
| `UIAnimator` | Tween helpers: `fade_in`, `slide_in`, `stagger_in`, `pop`, `shake`, `pulse_loop`, `flash` |
| `UIPalette` | Colours, player colours, avatars, `format_time()`, `ordinal()` |
| `UIScreen` | Base class: button hover/press feedback + `auto_navigate` |
| `TileQuery` | Read tile custom data |

**Class-name check:** these `class_name`s must not already exist in the repo: `UIRouter, SceneTransition, UIAudio, UISettings, UIAnimator, UIPalette, UIScreen, MainMenuScreen, LobbyScreen, RaceHUD, PauseMenu, SettingsMenu, GameOverScreen, CoachChat, PlayerCard, OpponentRow, LeaderboardRow, ChatBubble, RaceProgressBar, MockData, DemoLevel, DemoLevelLayout, LevelCamera, TestBall, TileQuery`. If one clashes with a teammate's class, rename it in the script and in the places listed by Godot's error.
