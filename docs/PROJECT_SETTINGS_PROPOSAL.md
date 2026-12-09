# Proposed Shared Project Settings (needs team approval)

My contribution **does not modify `project.godot`** or any teammate file. Everything works without these changes:
* the audio buses are created at runtime,
* the pixel filter is set on each scene root,
* the helpers create themselves instead of needing Autoloads.

The settings below would make the whole game consistent. **Dalia (integration lead) should approve and apply them.**

| Setting | Path in Project Settings | Proposed value | Why |
|---|---|---|---|
| Base resolution | Display › Window › Size › Viewport Width / Height | **1280 × 720** | All UI and wireframes are designed for it |
| Stretch mode | Display › Window › Stretch › Mode | **canvas_items** | UI scales cleanly at 1080p and higher |
| Stretch aspect | Display › Window › Stretch › Aspect | **expand** | Anchors use the extra space on 4:3 and 21:9 instead of black bars |
| Pixel art filter | Rendering › Textures › Canvas Textures › Default Texture Filter | **Nearest** | Crisp pixel art everywhere (the scenes already set `texture_filter = Nearest` on their roots) |
| Renderer | Rendering › Renderer | **Compatibility** (already agreed) | – |
| Custom theme (optional) | GUI › Theme › Custom | `res://assets/art/theme/velocity_rush_theme.tres` | Teammates' new Controls get the look automatically |
| Audio buses | Audio › Buses › Default Bus Layout | Add **Music** and **SFX** buses (send → Master) | Lets the volume sliders work in the editor mixer too. `UIAudio` adds them at runtime if they are missing. |
| 2D physics layer names | Layer Names › 2D Physics | 1 = `world`, 2 = `players`, 3 = `hazards` | Matches the TileSet physics layers |
| Main scene | Application › Run › Main Scene | `res://scenes/ui/MainMenu.tscn` (when Role 2 is ready) | Game starts at the menu |
| App icon (optional) | Application › Config › Icon | `res://assets/art/logo/velocity_rush_icon.png` | Branding |

### Optional Autoloads
`SceneTransition` and `UIAudio` already work without Autoloads. If Role 2 prefers Autoloads, do **not** register these scripts directly, because their `class_name` would clash with the autoload name. Keep the static calls (`UIAudio.play_sfx(...)`) instead.

### Input Map
No new input actions are needed. The UI uses Godot's built-in `ui_accept`, `ui_cancel` (Esc = pause / close / back) and `ui_left/right/up/down`. The `p1_`/`p2_` actions stay with Role 2. If Role 2 adds a dedicated `pause` action, change `event.is_action_pressed("ui_cancel")` in `pause_menu.gd`.
