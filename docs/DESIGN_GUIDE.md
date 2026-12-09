# Velocity Rush – Visual Identity & UI Design Guide
**Role 1 – UI/UX Designer: Rua'a Saleh · Group 4**

Velocity Rush is a fast retro arcade racer. The look combines a **sunset synthwave sky** with **bright, chunky pixel art**. The UI uses **slanted, beveled buttons** that suggest speed, and every screen uses the same Theme resource.

---

## 1. Colour palette
![palette](design/color_palette.png)

| Name | Hex | Used for |
|---|---|---|
| Night Navy | `#0B1030` | Outlines, text outline, fade colour, dark backgrounds |
| Deep Indigo | `#1A1F4D` | Main panels |
| Panel Blue | `#2A3170` | Buttons (normal), cards |
| Electric Blue | `#2E8BFF` | Hover, player 1, panel borders |
| Cyan Flash | `#3FE0FF` | Highlights, captions, focus glow |
| Ring Gold | `#FFC93C` | Titles, rings, 1st place, keyboard focus outline |
| Sunset Orange | `#FF7A1A` | Primary buttons, speed bar, notes |
| Hot Magenta | `#FF3E8A` | Player 2, logo ribbon |
| Grass Green | `#3DDC6B` | Ready, online, player 3, grass |
| Danger Red | `#FF4B4B` | Errors, not ready, hazards, danger buttons |
| White | `#F4F6FF` | Main text |
| Muted Lavender | `#9AA3D6` | Secondary text |

Player colours (slot 1–4): **Blue, Magenta, Green, Gold**. These are defined in `scripts/ui/ui_palette.gd`, so every screen and the race progress bar use the same colour for each player.

## 2. Typography
![typography](design/typography.png)

| Font | Licence | Use |
|---|---|---|
| **Velocity Pixel** (`assets/fonts/velocity_pixel.ttf`) | Original, CC0 (made for this project) | Titles, buttons, HUD numbers, captions. Use sizes in multiples of 8 (16/24/32/48) to keep the pixels crisp. |
| **Poppins** Regular/Bold | SIL OFL 1.1 | Body text, names, chat, settings |
| **Archivo Black** | SIL OFL 1.1 | Optional display text (`DisplayLabel`) |

Velocity Pixel only has capital letters (lowercase letters are drawn as capitals). Use it for short arcade-style words. Use Poppins for sentences.

## 3. Logo, icons and backgrounds
* **Logo:** `assets/art/logo/velocity_rush_logo.png` (pixel lettering, cyan→blue “VELOCITY”, gold→orange “RUSH”, magenta “MULTIPLAYER” ribbon, speed stripes). App icon: `velocity_rush_icon.png` (VR monogram).
* **Icons (32×32, drawn at 16×16):** ring, life, speed, timer, chat, wifi, crown/host, check, cross, pause, gear, trophy, flag, user, play, exit, back, volume, star, host, join, robot. All are in `assets/art/icons/`.
* **Avatars:** 4 original racer helmets (one per player colour) in `assets/art/avatars/`. The game does not use any copyrighted characters.
* **Backgrounds (640×360, shown at 2×):** sky with a striped sun, mountains, hills with palms, plus speed lines and a sparkle overlay. They are used in the menus (`MenuBackground.tscn`) and as `Parallax2D` layers in the level.

## 4. Theme resource
`assets/art/theme/velocity_rush_theme.tres` is a single shared Godot **Theme**. Set it on the root Control of any new screen. Use **type variations** instead of per-node overrides:

| Variation | Base | Look |
|---|---|---|
| *(default)* `Button` | Button | Panel blue, 3 px navy border + 6 px bottom “bevel”, slight skew, pixel font 24 |
| `PrimaryButton` | Button | Orange → gold on hover (main action) |
| `DangerButton` | Button | Red (exit, leave, quit) |
| `GhostButton` | Button | Outline only (back, reset, cancel) |
| `HUDButton` | Button | Small translucent navy (in-game) |
| `ChipButton` | Button | Rounded pill (chat suggestions) |
| `ReadyToggle` | Button | Red when off, green when pressed |
| `PanelContainer` default | – | Indigo panel, blue border, soft shadow |
| `CardPanel` / `CardPanelLocal` / `CardPanelEmpty` | PanelContainer | Lobby cards (local = gold border, empty = faded) |
| `HUDPanel` | PanelContainer | Translucent skewed HUD box |
| `ErrorPanel` / `InfoPanel` | PanelContainer | Red / cyan banners and toasts |
| `BubblePlayer` / `BubbleCoach` / `BubbleSystem` | PanelContainer | Chat bubbles |
| `RowPanel` / `RowPanelLocal` | PanelContainer | Leaderboard / opponent rows |
| `TitleLabel` `HeaderLabel` `SubHeaderLabel` | Label | Pixel titles in gold / cyan / lavender |
| `HUDValue` `HUDCaption` `BadgeLabel` `CountdownLabel` | Label | HUD numbers and captions |
| `NameLabel` `MutedLabel` `ErrorLabel` `SuccessLabel` `DisplayLabel` | Label | Body text styles |
| `SpeedBar` / `BoostBar` | ProgressBar | Skewed orange speed bar, gold when boosting |

The sliders use the **ring icon** as the grabber. Keyboard/gamepad focus shows a **gold outline**, so every screen can be used without a mouse.

## 5. Layout rules
* Base resolution is **1280×720**. Every screen root is a full-rect `Control`, and panels use anchors (centre, top bar, corners) and containers (`VBox`/`HBox`/`Grid`/`HFlow`), so the layout adapts to 4:3, 21:9 and small windows.
* Lobby player cards use an **HFlowContainer**, so 2, 3 or 4 cards wrap on narrow screens.
* HUD elements sit in the corners and keep away from the centre, so the race stays visible. Opponent rows are only shown in multiplayer.

## 6. Motion and feedback
| Where | Technique |
|---|---|
| Every button | Hover scale 1.05 (TRANS_BACK), press squish 0.94, hover/click sounds (`UIScreen`) |
| Scene changes | `SceneTransition` fade to navy + whoosh sound |
| Main menu | Logo elastic drop-in (Tween) → AnimationPlayer `logo_idle` loop; buttons stagger in |
| Menu background | AnimationPlayer `speed_lines` scroll + Tween parallax drift |
| Lobby | Panel slide-in, card pop when a player joins, ready pop, error shake, pulsing waiting label, toasts |
| HUD | AnimationPlayer `ring_pulse` and `life_lost`, countdown/message pop, boost bar colour swap, position pop |
| Pause / Settings | Panel scale-pop, dim fade |
| Coach chat | Slide in/out from the right, bubble fade-in, animated "thinking..." dots, error shake |
| Results | Title pop, staggered leaderboard rows and stars |

Animations are kept **short (0.15–0.6 s)** so they feel snappy and arcade-like.

## 7. Audio
All sounds are original chiptune effects (CC0) in `assets/audio/`. Two looping music tracks are included: `menu_theme` (128 BPM) and `race_theme` (160 BPM). There are 13 SFX: hover, click, back, confirm, error, ring, countdown, go, chat send/receive, player join, ready and whoosh. `UIAudio` plays them on the **Music** and **SFX** buses. The volumes are set in the Settings screen.

## 8. Screen flow and wireframes
* Screen flow: `docs/design/screen_flow.png` (also an editable `screen_flow.svg`)
* Wireframes: `docs/wireframes/*.png`. All of them are also collected in `docs/wireframes/Velocity_Rush_Wireframes.pdf`.

![flow](design/screen_flow.png)
