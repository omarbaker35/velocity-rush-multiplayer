# Requirement → Implementation Checklist (Role 1 – UI/UX Designer)

Status key: ✅ made and statically checked · 🧪 must be verified in the Godot editor (see TESTING.md)

## University role description (Godot-Group4-Roles.pdf – Role 1)
| Requirement | Implementation | Status |
|---|---|---|
| Screen flow: main menu, lobby, HUD, pause, game over, settings | `docs/design/screen_flow.png/.svg`; scenes `MainMenu`, `Lobby`, `HUD`, `Pause`, `GameOver`, `Settings` (+ `CoachChat`) in `scenes/ui/` | ✅ 🧪 |
| Art direction: colour palette | `docs/DESIGN_GUIDE.md` §1, `docs/design/color_palette.png`, `scripts/ui/ui_palette.gd` | ✅ |
| Fonts | `assets/fonts/` (original Velocity Pixel + Poppins + Archivo Black, OFL), `docs/design/typography.png` | ✅ |
| Tile art | `assets/tiles/velocity_tiles.png` (62 tiles) | ✅ |
| Icons | `assets/art/icons/` (22 icons), avatars, logo | ✅ |
| Placeholder-to-final asset pipeline | Original CC0 art made by the scripts in `docs/generators/`. The swap path for final art is in `CREDITS.md` (same atlas positions) | ✅ |
| Godot Control nodes | Every screen is built from Control nodes | ✅ |
| Theme resources | `assets/art/theme/velocity_rush_theme.tres` (67 styleboxes, 20+ type variations) | ✅ 🧪 |
| Anchors / containers for different screen sizes | Anchored panels + Box/Grid/HFlow/Scroll containers; UIPreview frame-size test | ✅ 🧪 |
| Animations and feedback – Tween | `UIAnimator`, `UIScreen` (button feedback), every screen's entrance | ✅ 🧪 |
| Animations – AnimationPlayer | `MenuBackground` (speed_lines), `MainMenu` (logo_idle), `HUD` (ring_pulse, life_lost) | ✅ 🧪 |
| Sound and music selection | 2 music loops + 13 SFX, `UIAudio`, Music/SFX buses | ✅ 🧪 |
| Tile art and TileSet setup – tile size | 32×32, `velocity_tileset.tres` | ✅ |
| Terrain sets | Terrain set 0 (Match Sides): Grass + Stone, 32 tiles, 64 peering bits | ✅ 🧪 |
| Custom data layers | `is_hazard`, `surface_type`, `speed_multiplier`, `damage` on every tile | ✅ |

## Group setup guide (Your_Group_Project_Setup.pdf) – parts that touch Role 1
| Item | Implementation | Status |
|---|---|---|
| Compatibility renderer | No renderer-specific features (no shaders, no 3D, only 2D CanvasItem) | ✅ |
| Shared project settings: resolution, pixel-art texture filter | Proposed in `PROJECT_SETTINGS_PROPOSAL.md` (not applied – needs approval); scenes set Nearest filtering themselves | ✅ |
| TileMapLayer and TileSet with a shared tile size | 32 px TileSet + DemoLevel with 3 TileMapLayers | ✅ 🧪 |
| Two instances side by side | Multiplayer test steps in `TESTING.md` §5 | 🧪 (needs Role 3 backend) |
| Same Godot version | Uses only Godot 4.3+ features (`TileMapLayer`, `Parallax2D`). The team version (4.7.x) is fine | 🧪 |

## Project README – Role 1 checklist
| Item | Implementation | Status |
|---|---|---|
| Main Menu ready and responsive | `MainMenu.tscn` – Single Player / Multiplayer / Settings / Exit Game | ✅ 🧪 |
| Lobby UI (Host / Join / IP / Ready) | `Lobby.tscn` + `PlayerCard.tscn` | ✅ 🧪 |
| HUD: speed, rings, timer, lives | `HUD.tscn` (+ player info, opponents, position, progress track, AI coach button) | ✅ 🧪 |
| Pause + Settings | `Pause.tscn`, `Settings.tscn` | ✅ 🧪 |
| Game Over / Results | `GameOver.tscn` (single + multiplayer leaderboard) | ✅ 🧪 |
| Unified Theme + basic sounds | Theme + UIAudio | ✅ 🧪 |
| Initial TileSet for the level | `velocity_tileset.tres` + `DemoLevel.tscn` | ✅ 🧪 |
| Buttons linked by signals for Role 2 (no heavy logic) | Documented signals in `INTEGRATION.md`, `auto_navigate` switch | ✅ |
| Wireframe for each screen | `docs/wireframes/*.png` + `Velocity_Rush_Wireframes.pdf` (no Figma needed) | ✅ |
| Fade / slide transitions with Tween | `SceneTransition`, `UIAnimator.slide_in` | ✅ 🧪 |

## Detailed brief (attachment)
| Requirement | Where | Status |
|---|---|---|
| Visual identity: palette, typography, logo/title, icons, pixel backgrounds | `assets/art/*`, `assets/fonts/*`, `DESIGN_GUIDE.md` | ✅ |
| Screen flow diagram | `docs/design/screen_flow.png` + `.svg` | ✅ |
| Wireframes for all screens (downloadable, no Figma) | `docs/wireframes/` (8 PNG + PDF) | ✅ |
| Reusable Theme, consistent button and panel styles | `velocity_rush_theme.tres` | ✅ |
| MainMenu, Lobby, HUD, Pause, Settings, GameOver, CoachChat `.tscn` | `scenes/ui/` | ✅ 🧪 |
| Control nodes, anchors, containers, signals, responsive | All screens; `UIPreview.tscn` frame test | ✅ 🧪 |
| 1280×720 base | All layouts and wireframes | ✅ |
| Lobby: Host, Join, IP input, player cards, names, Ready/Not Ready, connection status, waiting status, Start Race, disconnect + error messages, Back to Main Menu | `Lobby.tscn` / `lobby.gd` | ✅ 🧪 |
| Host selects max players 2/3/4 | `MaxPlayersOption` (before hosting) + `RoomMaxPlayersOption` (inside the room) | ✅ 🧪 |
| Dynamic player cards with avatars, ready and connection status (not hard-coded to 2) | `PlayerCard.tscn` instanced per player, `HFlowContainer`, open-slot cards | ✅ 🧪 |
| Start Race for host only | `StartRaceButton` shown only for the host, enabled when ≥2 players and all ready | ✅ 🧪 |
| HUD: player info, speed, rings, lives, timer, opponent info, AI Coach button | `HUD.tscn` | ✅ 🧪 |
| Opponent information dynamic (1–3 rivals) + leaderboard / rankings | `OpponentRow.tscn` rows, race position, `RaceProgressBar`, `LeaderboardRow.tscn` in GameOver | ✅ 🧪 |
| Single Player mode with individual HUD and results | `UIRouter.start_single_player()`, `RaceHUD.set_mode()`, `show_single_results()` | ✅ 🧪 |
| Multiplayer results | `show_multiplayer_results()` sorted leaderboard, DNF handling | ✅ 🧪 |
| Main Menu: Single Player, Multiplayer, Settings, Exit Game | `MainMenu.tscn` | ✅ |
| Documented signals + public methods for the multiplayer engineer | `INTEGRATION.md` | ✅ |
| Do not implement networking; clearly identified mock data | `scripts/ui/mock/*` (all names start with “Mock”, console banner) | ✅ |
| Pause does not pause the multiplayer session | `PauseMenu.open(true)` never touches `get_tree().paused`; `menu_opened/closed` signals | ✅ 🧪 |
| TileSet resource (external .tres) | `assets/tiles/velocity_tileset.tres` | ✅ |
| TileMapLayer nodes: ground, decoration, hazards | `DemoLevel.tscn` | ✅ 🧪 |
| TileSetAtlasSource | 1 atlas source, 62 tiles | ✅ |
| Ground, grass, platforms, slopes, decorations, hazards | Atlas rows 0–8 | ✅ |
| Physics layers + collision polygons | 2 physics layers, 53 polygons (4 one-way, 4 hazard) | ✅ 🧪 |
| Terrain sets + peering bits | Terrain set 0, 2 terrains, 64 peering bits | ✅ 🧪 |
| Custom data layers (is_hazard, surface_type, speed_multiplier, damage) | All 62 tiles | ✅ |
| Visually polished demo level | `DemoLevel.tscn` (160×24 tiles + parallax), preview image in docs/design | ✅ 🧪 |
| Licensed assets, no missing files | Original CC0 + OFL fonts; validator found 0 missing references | ✅ |
| Tween, AnimationPlayer, hover/press feedback, fade transitions, menu entrance, music + SFX, volume controls | See DESIGN_GUIDE §6–7 | ✅ 🧪 |
| AI Coach UI: history, input, send, loading, error, offline fallback, close | `CoachChat.tscn` | ✅ 🧪 |
| Signals/methods for the AI engineer (NobodyWho/LLM) | `INTEGRATION.md › CoachChat` | ✅ |
| Folder organisation | `scenes/ui`, `scenes/levels`, `scripts/ui`, `scripts/levels`, `assets/art`, `assets/tiles`, `assets/audio`, `assets/fonts`, `docs` | ✅ |
| Don't overwrite teammates' files / document shared settings | No `project.godot`, autoload or teammate file included; `PROJECT_SETTINGS_PROPOSAL.md` | ✅ |
| Standalone UI preview scene + test data | `UIPreview.tscn`, `RacePreview.tscn`, `MockData` | ✅ 🧪 |
| Responsive, TileSet collision and multiplayer testing instructions | `TESTING.md`, `TILESET_GUIDE.md` | ✅ |
| Asset credits | `CREDITS.md` | ✅ |
| Understandable GDScript | Commented, typed, no advanced patterns. Each script starts with a header explaining its purpose | ✅ |
