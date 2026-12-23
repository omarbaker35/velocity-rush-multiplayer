# UI screens as Godot scenes

Every menu screen is a real Godot scene (`.tscn`) you can open in the editor's Scene dock. The scene
holds the layout (node tree, theme overrides, sizes, texts); the screen's GDScript only fills in live
data and connects signals.

| Screen | Scene | Script |
|---|---|---|
| Boot / intro | `game/ui/scenes/boot.tscn` | `ui/screens/boot_screen.gd` |
| Main menu | `game/ui/scenes/main_menu.tscn` | `ui/screens/main_menu.gd` |
| Character select | `game/ui/scenes/character_select.tscn` | `ui/screens/character_select.gd` |
| Level select | `game/ui/scenes/level_select.tscn` | `ui/screens/level_select.gd` |
| Settings (6 tabs) | `game/ui/scenes/settings.tscn` | `ui/screens/settings_screen.gd` |
| Results | `game/ui/scenes/results.tscn` | `ui/screens/results_screen.gd` |
| AI assistant (ORBIT) | `game/ui/scenes/ai_chat.tscn` | `ui/screens/ai_chat_screen.gd` |
| Multiplayer lobby (frame) | `game/ui/scenes/lobby.tscn` | `ui/screens/lobby_screen.gd` |
| ... LAN view | `game/ui/scenes/views/lobby_lan.tscn` | (loaded into the lobby's `Body`) |
| ... online view / sign-in prompt | `views/lobby_online.tscn`, `views/lobby_signin.tscn` | |
| Profile (frame) | `game/ui/scenes/profile.tscn` | `ui/screens/profile_screen.gd` |
| ... signed-out view | `game/ui/scenes/views/profile_auth.tscn` | |

`Router.make_screen(id)` loads `res://ui/scenes/<id>.tscn` when it exists. Nodes the scripts talk to
have unique names (`%PlayButton`, `%StatusLabel`, ...), so you can move or restyle nodes in the editor
without touching code.

## What is still built in code (on purpose)

* The **race itself** (`game_screen.gd`): the world is generated from `levels.json`, and the HUD and
  pause menu are created with it.
* **Live-data parts**: the multiplayer room view (player slots), the signed-in profile (stats,
  achievements, leaderboards), chat bubbles, standings rows, reward lines, room lists.
* **Custom-drawn components** (`ui/components/`: logo, rings, level thumbnails, character preview,
  background). They are scripts that draw themselves at runtime, so in the editor they appear as empty
  boxes until the game runs. Their settings (accent colour, title size, ...) are exported properties.

## How the scenes were produced

`game/tools/bake_ui.gd` built each screen the way the game used to, then saved the node tree
(`godot --headless --path game -- --bake-ui[=main_menu,...]`). The original script-built versions are
kept in `game/tools/legacy/` only as that tool's input (they are not part of player builds). After
the first bake the scene files are the source of truth: edit them in the editor.
