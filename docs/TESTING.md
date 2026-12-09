# Testing Guide – Role 1 Contribution

> **Honest status:** No Godot binary was available where these files were made, so **nothing here has been run in Godot yet**. The checks that were done are listed in `VALIDATION_REPORT.md` (all file references, node paths, unique names, script/node types, TileSet data and tile map data were checked by a script). Everything below **must be tested in the Godot editor (4.3 or newer; the team uses 4.7.x)**. Please tick the boxes as you go and report any error from the Output/Debugger panel.

## 0. First open
1. Copy the files into the project (see the root `README.md`).
2. Open the project in Godot. It imports the PNG/WAV/TTF files the first time (this takes a few seconds).
3. Look at the **Output** panel. It should not show any “Failed to load resource” or parse errors. If a script shows an error, open it. The Script editor marks the exact line.

## 1. Standalone UI preview (fastest check)
Open `scenes/ui/UIPreview.tscn` → **F6**.
- [ ] Clicking each screen name on the left loads that screen into the frame.
- [ ] The **MOCK DATA** buttons change the screen (rings, lives, opponents, lobby players, results, chat states).
- [ ] The bottom-left log shows the signal name whenever a screen button is pressed (e.g. `signal: host_requested`).
- [ ] **FRAME SIZE** buttons (16:9, 4:3, 21:9, 800×600) resize the frame, and every screen still fits (see section 3).

## 2. Full navigation (auto_navigate = true)
Open `scenes/ui/MainMenu.tscn` → **F6** (or set it as the main scene on a test branch).
- [ ] The logo drops in, the buttons appear one by one, menu music plays and hovering a button scales it and plays a blip.
- [ ] **Single Player** → fade → RacePreview: countdown 3-2-1-GO, then the timer, speed bar, rings, the “OUCH!” life loss at about 12 s and a checkpoint. FINISH → Game Over shows single-player results with stars.
- [ ] In the race press **Esc** → Pause menu. The race stops (single player). Resume works. Settings opens on top. AI Coach opens the chat.
- [ ] **COACH** button in the HUD → the chat slides in. Type a message → “thinking…” → mock reply. Typing `error` shows the error banner + Retry. `offline` switches to offline tips, `online` switches back.
- [ ] Game Over → **Retry** / **Main Menu** work.
- [ ] **Multiplayer** → Lobby. Type the name and press **HOST GAME** → room view. Mock bots join one by one (cards pop in) and turn ready. **START RACE** is enabled only when everyone is ready.
- [ ] Press **READY** (toggle) → the card changes to READY in green.
- [ ] **F8** in the room = a bot disconnects (toast), **F9** = host connection lost → back to Host/Join with a red message.
- [ ] Join with IP `10.0.0.99` → “Connection timed out” error + shake. Join with `abc` → invalid IP message. Join with `127.0.0.1` → mock room (host = MockHost), and after you press ready the mock host starts the race.
- [ ] Multiplayer race: rivals list (3 rows), position “xTH/4”, coloured markers on the progress track. **Esc** opens “MENU – THE RACE KEEPS GOING!” and the race **does not stop**.
- [ ] Multiplayer Game Over: leaderboard sorted by time, DNF at the bottom, the local row has a gold border, **Back to Lobby** works.
- [ ] Settings: the sliders change the volume immediately (the SFX slider plays a ring sound). Fullscreen toggles. Close the game and open it again: the values were saved.

## 3. Responsive UI testing
1. **UIPreview frame buttons** (quick, works inside the editor).
2. **Real window:** run MainMenu with F6 and drag the window edge. For exact sizes use *Project Settings → Display → Window → Size* (window override) on a test branch.

Check for each screen at 1280×720, 1920×1080, 960×720 (4:3), 1280×540 (21:9) and 800×600:
- [ ] Nothing is cut off or overlapping, and panels stay centred.
- [ ] Lobby cards wrap onto 2 lines on narrow widths (HFlowContainer).
- [ ] HUD corners stay in the corners, and the progress track does not cover the rivals panel.

For proper scaling across resolutions, the team should approve the stretch settings in `PROJECT_SETTINGS_PROPOSAL.md` (`canvas_items` + `expand`).

## 4. TileSet / collision testing
See **`TILESET_GUIDE.md › Collision testing instructions`** (DemoLevel.tscn + F6: click to drop balls, C shows collision, hover to read the custom data).
- [ ] The level is drawn (not empty). If the Output shows “painting from DemoLevelLayout (fallback)”, tell Rua'a. The level still works, but the saved tile data did not load in your Godot version.
- [ ] Balls land on the ground, roll down the slopes, stop on platforms, turn red on spikes/lava and turn gold on boost pads.
- [ ] Terrain painting works in the TileMap editor (Terrains tab).

## 5. Multiplayer integration test (with Role 3)
1. Role 3 connects `LobbyScreen` to the NetworkManager (see `INTEGRATION.md`) and sets `use_mock_backend = false`.
2. **Debug → Customize Run Instances → 2 instances** (Godot 4.3+ “Run Multiple Instances”).
3. Instance A: Multiplayer → Host. Instance B: Join `127.0.0.1`.
- [ ] Both lobbies show the same cards, and the local card is gold in each.
- [ ] Ready on B updates A’s card. Start Race works only from the host.
- [ ] Closing B shows the disconnect toast on A. Closing A sends B back with “Host closed the room”.
- [ ] In the race, each HUD shows the other player as a rival. **Esc on one instance does not pause the other.**
4. Repeat with 3 and 4 instances and with max players 2/3/4.

## 6. AI Coach integration (with Role 4)
Set `CoachChat.use_mock_responder = false`, connect the signals as in `INTEGRATION.md`, then test a normal reply, a slow reply (the loading dots should show), a timeout (the error banner and Retry should show) and no model / offline (the offline tips should show).
