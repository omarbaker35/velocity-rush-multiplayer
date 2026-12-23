# Velocity Rush — final report (v1.0.0, 2026-12-21)

**Course:** Ai and Games, Fall 2K26/2K27 · **University:** An-Najah National University · **Instructor:** Zaina SaadEddin
**Team:** Rua’a Saleh (UI/UX) · Dalia Moqadi (GDScript, integration lead) · Mu’min Awwad (Multiplayer) · Omar Baker (AI coach)

Everything below was run on the build machine (macOS, Apple M4, Godot 4.8 stable) unless the
status says otherwise.

## Status

| Requirement | Status | Evidence |
|---|---|---|
| Godot game | PASS | 60/60 game tests (`godot --headless --path game -- --run-tests`): physics, netcode, UI wiring (every button, pause menu), audio, bots finish all 4 levels with both characters, ORBIT demo answers without an account |
| Two-window multiplayer | PASS (LAN / localhost) | `scripts/e2e_lan.sh` passes: two processes, host-spawned room server, wrong code rejected, 2 racers, no duplicates, host leave ends session, server exits. Exported macOS app: 2 windows raced 4 times; killing the host window mid-race ended the session cleanly. Internet play for LAN rooms: not implemented (see MULTIPLAYER_LAN.md) |
| Windows export | PARTIAL | `VelocityRush-1.0.0-Windows-x64.zip` (37.1 MB, rebuilt 2026-12-21 23:14 with the demo coach), built with the official 4.8 templates. **Not executed**: no Windows machine available. CI job `smoke-windows` (release.yml) runs it on `windows-latest` once the repo is on GitHub |
| macOS export | PASS | `VelocityRush-1.0.0-macOS.zip` (58.0 MB, rebuilt 2026-12-21 23:14), universal arm64+x86_64, ad-hoc signed (not notarized). Launched here: content check OK, pack contains `orbit_demo`, windowed start OK |
| Landing page | PASS (local) | `landing/` Next.js 16 + TS + Tailwind 4 + Motion. Production build clean. AI section embeds `ai-demo.mp4`. Link checker on the local production server: 33/33 OK |
| Windows download | PASS (local) / PENDING (public) | Button serves the rebuilt zip (HTTP 200, 38,938,769 bytes, SHA-256 shown). Needs a public host |
| macOS download | PASS (local) / PENDING (public) | Same: HTTP 200, 60,773,774 bytes |
| Gameplay video | PASS | `landing/public/media/gameplay.mp4`: 2:30 recording of two exported-app windows (bot-driven input, disclosed on the page). No human-played footage yet (checklist in RECORDING.md) |
| AI integration | PASS (demo) | Demo coach answers in-game with no account, email, or backend. Live Claude path remains available when a real session and Anthropic credentials exist. No live Claude call was made on this machine |
| AI demo | PASS | `landing/public/media/ai-demo.mp4` (19.5 s): in-game recording of ORBIT answering Charge Roll, characters, Solar Shores, and an Arabic scoring question |
| Deployment | PARTIAL | Source is on GitHub (`omarbaker35/velocity-rush-multiplayer`, currently private). The landing page is not yet deployed to Vercel and no GitHub Release with the two builds exists, so there is no public site or public download URL yet. Commands below |
| Team section | PARTIAL | Four real team cards (Rua’a Saleh, Dalia Moqadi, Mu’min Awwad, Omar Baker) in `landing/src/data/site.ts`; no member photos yet (`public/team/`) |
| Footer (course/university/GitHub) | PASS (local) | GitHub link, course (Ai and Games, Fall 2K26/2K27), university (An-Najah National University) and instructor (Zaina SaadEddin) are set as defaults in `landing/src/data/site.ts`; `NEXT_PUBLIC_*` variables override them |

## Course brief (Group 4 roles PDF) → implementation

| Role | Brief item | Where |
|---|---|---|
| 1 UI/UX | Screens: menu, lobby, HUD, pause, game over, settings | `game/ui/screens/` |
| 1 UI/UX | Control nodes, Theme, anchors/containers | `game/ui/theme/`, `game/ui/components/` |
| 1 UI/UX | Tween **and AnimationPlayer** | Tween: `UiKit.tween_in` etc.; AnimationPlayer: looping logo glow in `ui/screens/main_menu.gd` |
| 1 UI/UX | Tile size, **terrain sets, custom data layers** | `gameplay/level/tileset_factory.gd`: 32 px tiles, terrain set 0 "Ground" (Match Sides) with peering bits, custom data `is_hazard`, `surface_type`, `speed_multiplier`, `damage` |
| 2 GDScript | Core loop, autoloads, state machines, restart loop, save/load | `game/autoload/` (8 autoloads), `Settings` (ConfigFile), results/retry flow |
| 2 GDScript | **`Grid` helper**, TileMapLayer logic | `game/core/grid.gd`; `LevelBuilder` builds the TileMapLayer and entities from it (`Level.grid`) |
| 2 GDScript | **`p1_` / `p2_` input maps** | `Settings.PLAYER_ACTIONS` / `PLAYER_KEYS`, `InputFrame.from_actions(prefix)`, `Drivers.LocalDriver(prefix)` |
| 3 Multiplayer | ENetMultiplayerPeer, `@rpc`, host/join/lobby, disconnect, server-authoritative | `game/autoload/net.gd`, `game/net/` |
| 3 Multiplayer | MultiplayerSpawner / MultiplayerSynchronizer | **Not used, by design**: the game replicates state with its own authoritative snapshot protocol (client prediction, server reconciliation, `server_relay` off). Spawner/Synchronizer assume node-tree replication and would bypass that. See NETWORK_PROTOCOL.md |
| 3 Multiplayer | Leaderboards / backend, two-instance local testing | `backend/`, `scripts/e2e_lan.sh`, `scripts/e2e_multiplayer.sh` |
| 4 AI | HTTPRequest, timeouts, fallbacks, JSON, key kept server-side, rate limits and caching, text chatbot | `game/autoload/api.gd`, `game/ai/`, `backend/src/ai/`, `backend/src/routes/ai.ts` |
| 4 AI | Voice (bonus) | Not implemented |

## What changed in this pass

* **LAN Host/Join rooms**: `net/protocol.gd` (LAN tickets, room codes), `net/match_server.gd`
  (`--lan` mode, discovery responder, session end on host leave/exit), `autoload/net.gd`
  (`host_lan`, `join_lan`, discovery, `s_session_ended`), `ui/screens/lobby_screen.gd` (LAN / Online
  tabs, room code + address display, 2nd-window button, per-window title). Protocol version 1 → 2.
* Results screen returns to the room automatically when the server reopens it, and LAN races say "unranked".
* Launch flags for testing/recording: `--lan-host`, `--lan-join`, `--demo-bot`, `--capture-dir`, `--realtime-pace`.
* Renamed to **Velocity Rush** (window title, logo, presets, bundle id `com.velocityrush.game`, ORBIT prompt), version 1.0.0.
* Export templates installed. `scripts/package_release.sh` builds, verifies and packages both downloads.
* `release.yml`: new artifact names plus Windows/macOS smoke-test jobs before the draft release.
* Characters remain the original **Bolt** (blue speedster) and **Umbra** (dark rival). They are inspired by the
  classic fast-mascot archetype but are not Sega's Sonic/Shadow (see LICENSING.md).

## Bugs found and fixed while testing

1. LAN room server quit 1 s after starting: `OS.is_process_running()` can't see a parent process on
   macOS/Linux. Fixed with `kill -0` plus an 8 s host-link grace (found by `e2e_lan.sh`).
2. Test bot awaited a one-argument signal as an Array (test code).
3. Movie Maker recording ran faster than real time and desynchronised networked play. Fixed with `--realtime-pace`.
4. LAN results screen claimed "could not reach the backend". It now says LAN races are unranked.

## Test commands

```bash
godot --headless --path game -- --run-tests      # 60 passed
scripts/e2e_lan.sh                               # LAN, no backend
scripts/e2e_multiplayer.sh                       # online path: backend + Postgres, mid-race reconnect — passed
(cd backend && npm test && npm run typecheck)    # 24 passed, types clean
scripts/package_release.sh                       # exports + verifies + writes landing/src/data/release.json
(cd landing && npm run build && npm run lint && npx next start -p 3123 & sleep 4; node landing/scripts/check_links.mjs http://localhost:3123)
```

## Deployment (to run with your accounts)

```bash
# 1. Release with the two builds (the repository already exists; make it public if graders need access)
gh auth login
gh release create v1.0.0 build/release/VelocityRush-1.0.0-*.zip --title "Velocity Rush 1.0.0" --notes "Windows x64 + macOS universal"
#    (or push the tag and let .github/workflows/release.yml build, smoke-test on Windows/macOS and draft it)

# 2. Point the site's buttons at the release and set public config
RELEASE_BASE_URL=https://github.com/<org>/velocity-rush/releases/download/v1.0.0 scripts/package_release.sh

# 3. Vercel (project root: landing/)
npm i -g vercel && cd landing && vercel login
vercel env add NEXT_PUBLIC_GITHUB_URL production     # https://github.com/<org>/velocity-rush
vercel env add NEXT_PUBLIC_SITE_URL production
vercel --prod
node scripts/check_links.mjs https://<your-site>.vercel.app   # verify public URL + downloads
```

The site has no server secrets. The Anthropic key belongs only to the game backend's environment.
`landing/public/downloads/` is gitignored, so a git-based deploy must use `RELEASE_BASE_URL`.
Otherwise the buttons show "not published yet" instead of linking to missing files.
