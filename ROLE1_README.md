# Standalone preview update
This copy includes a new project.godot for local preview and limits the active UI and mock race to two players total. Open project.godot and press F5. Do not copy project.godot over the team project. Original wireframes and generator scripts are retained as historical design materials and may still show four players. Do not rerun the generators without updating them. The original static validation is not an engine test.

# Velocity Rush – Multiplayer · Role 1 (UI/UX) Contribution
**Rua'a Saleh · Group 4 · branch `role1-ui`**

This package holds the complete Role 1 contribution: visual identity, Theme, 7 UI screens (plus reusable components), a multiplayer lobby for 2 players, a dynamic HUD, the AI Coach chat interface, an external **TileSet** with terrains, physics and custom data, a **TileMapLayer** demo level, animations, original music/SFX, wireframes and documentation.

> This file is called `ROLE1_README.md` (not `README.md`) so it never overwrites the team's main README.

---

## 1. Where to copy the files
The folders in this ZIP **mirror the Godot project root (`res://`)**. Extract the ZIP and copy its folders **into the root of the cloned repo** (the folder that contains `project.godot`), merging with the existing folders:

```text
velocity-rush-multiplayer/          <- repo root (has project.godot)
├── ROLE1_README.md                 <- this file
├── assets/
│   ├── art/
│   │   ├── avatars/      4 player avatars
│   │   ├── backgrounds/  sky, mountains, hills, speed lines, sparkles
│   │   ├── icons/        22 UI icons
│   │   ├── logo/         logo + app icon
│   │   └── theme/        velocity_rush_theme.tres   (shared Theme)
│   ├── audio/
│   │   ├── music/        menu_theme.wav, race_theme.wav
│   │   └── sfx/          13 UI / gameplay sounds
│   ├── fonts/            velocity_pixel.ttf, Poppins, Archivo Black + OFL licences
│   └── tiles/            velocity_tiles.png + velocity_tileset.tres
├── scenes/
│   ├── levels/DemoLevel.tscn
│   └── ui/
│       ├── MainMenu.tscn  Lobby.tscn  HUD.tscn  Pause.tscn
│       ├── Settings.tscn  GameOver.tscn  CoachChat.tscn
│       ├── UIPreview.tscn  RacePreview.tscn      (test scenes)
│       └── components/  MenuBackground, PlayerCard, OpponentRow, LeaderboardRow, ChatBubble
├── scripts/
│   ├── levels/  demo_level.gd, demo_level_layout.gd, level_camera.gd, test_ball.gd, tile_query.gd
│   └── ui/
│       ├── (screen scripts + UIRouter, SceneTransition, UIAudio, UISettings, UIAnimator, UIPalette, UIScreen)
│       ├── components/  player_card.gd, opponent_row.gd, leaderboard_row.gd, chat_bubble.gd, race_progress_bar.gd, menu_background.gd
│       └── mock/        MOCK ONLY: mock_lobby_backend.gd, mock_coach_responder.gd, mock_data.gd, race_preview.gd
└── docs/
    ├── DESIGN_GUIDE.md  TILESET_GUIDE.md  INTEGRATION.md  TESTING.md
    ├── PROJECT_SETTINGS_PROPOSAL.md  CREDITS.md  REQUIREMENTS_CHECKLIST.md  VALIDATION_REPORT.md
    ├── design/      palette, typography, screen flow (PNG + SVG), level preview
    ├── wireframes/  8 wireframes + Velocity_Rush_Wireframes.pdf
    └── generators/  Python scripts that created the original art/audio (optional, not used by Godot)
```

**Nothing in this package replaces a teammate file.** It contains no `project.godot`, no autoloads, no `README.md`, nothing in `autoload/`, `scenes/player/` or `scenes/network/`, and no `scripts/network/`, `scripts/ai/` or `scripts/player/`. If a file with the same path already exists in your repo, compare it before copying.

### Git (branch `role1-ui`)
```bash
git checkout -b role1-ui            # or: git checkout role1-ui
# copy the folders as shown above, then:
git add assets scenes scripts docs ROLE1_README.md
git commit -m "Role 1: UI screens, theme, TileSet, demo level, audio, docs"
git push -u origin role1-ui         # open a Pull Request to main for Dalia (integration lead)
```
Godot creates `.import` files and the `.godot/` folder when you open the project. Commit the `.import` files only if the team's `.gitignore` allows them (the standard Godot 4 `.gitignore` ignores only `.godot/`).

## 2. Requirements
* **Godot 4.3 or newer** (the team setup uses 4.7.x, standard build) – `TileMapLayer` and `Parallax2D` need 4.3+.
* Compatibility renderer (already agreed). No plugins needed.

## 3. How to test every scene (quick version – full steps in `docs/TESTING.md`)
| Scene | Open + F6 | What you should see |
|---|---|---|
| `scenes/ui/UIPreview.tscn` | **Start here.** Test bench | Pick any screen, push MOCK data, try the frame sizes (responsive), signal log |
| `scenes/ui/MainMenu.tscn` | Full flow with mock data | Single Player → mock race → results. Multiplayer → lobby with mock bots |
| `scenes/ui/Lobby.tscn` | Lobby alone | Host → mock bots join and get ready. Join `10.0.0.99` = timeout error. F8 = bot leaves, F9 = host lost |
| `scenes/ui/HUD.tscn` | Static HUD | (use UIPreview for the HUD mock buttons) |
| `scenes/ui/RacePreview.tscn` | HUD + Pause + Chat on the real level | Countdown, timer, rings, speed, checkpoint, finish. Esc = pause, COACH = chat |
| `scenes/ui/Pause.tscn`, `Settings.tscn`, `GameOver.tscn`, `CoachChat.tscn` | Each alone | Settings saves values. GameOver shows mock results. Chat: type `error` / `offline` / `online` |
| `scenes/levels/DemoLevel.tscn` | TileSet test | Click = drop physics ball, **C** = show collisions, hover = custom data, arrows/wheel = camera |

## 4. For teammates
* **Dalia (Role 2):** `docs/INTEGRATION.md` (signals, `auto_navigate`, `UIRouter.gameplay_scene`, HUD methods, `TileQuery`), `docs/PROJECT_SETTINGS_PROPOSAL.md` (settings to approve), `docs/TILESET_GUIDE.md`.
* **Mu'min (Role 3):** `INTEGRATION.md › Lobby` + `HUD.set_opponents()`. Set `Lobby.use_mock_backend = false` and connect your NetworkManager. The pause menu never pauses a multiplayer session.
* **Omar (Role 4):** `INTEGRATION.md › CoachChat`. Set `use_mock_responder = false` and connect `message_submitted` → NobodyWho/LLM → `add_coach_message()`.

## 5. What was checked and what still needs Godot
No Godot binary was available while making this package. It was **checked by a script** (see `docs/VALIDATION_REPORT.md`): every `res://` reference exists, all ExtResource/SubResource ids, node parents, `%UniqueName`/`$Path` lookups and their types, script↔node base types, animation track paths, GDScript indentation/brackets, every TileSet tile's custom data, and the TileMapLayer data, which was decoded back and drawn as `docs/design/demo_level_tilemap_preview.png`.

**It has not been run in Godot yet.** Opening, running and testing every scene in the editor is still required (checklist in `docs/TESTING.md`). Please report any error from the Output panel with its file and line.
