# Team responsibilities

Course: **Ai and Games** (Fall 2K26/2K27), An-Najah National University. Instructor: Zaina SaadEddin.
Roles follow the course brief (Group 4, "Sonic-Style Game: Multiplayer"): UI, GDScript, multiplayer, AI.

| Role | Name | Owns (brief) | Where it lives in the repository |
|---|---|---|---|
| 1 UI/UX Designer | Rua’a Saleh | Screen flow, art direction, Control/Theme, Tween + AnimationPlayer feedback, sound and music, TileSet setup | `game/ui/` (screens, theme, components), `game/audio/`, `gameplay/level/tileset_factory.gd`, `landing/` look and feel |
| 2 GDScript Developer · Integration lead | Dalia Moqadi | Core loop, `Grid` helper, TileMapLayer logic, autoloads, state machines, save/load, input maps, merging and exports | `game/core/`, `game/gameplay/`, `game/autoload/` (except `net.gd`), `game/main.gd`, `game/export_presets.cfg`, `scripts/package_release.sh` |
| 3 Multiplayer Engineer | Mu’min Awwad | ENet host/join/lobby, player IDs, disconnect handling, server-authoritative state, matchmaking, two-instance testing | `game/net/`, `game/autoload/net.gd`, `backend/src/routes/matchmaking.ts`, `scripts/e2e_lan.sh`, `scripts/e2e_multiplayer.sh` |
| 4 AI Integration Engineer | Omar Baker | LLM feature scope, HTTP calls and fallbacks, prompts, API-key safety, cost control, text chatbot | `game/ai/`, `game/ui/screens/ai_chat_screen.gd`, `backend/src/ai/`, `backend/src/routes/ai.ts` |

Dalia leads integration into `main`, as the brief says. She does not take over another role's module to do that.

## Status at 1.0.0

* Done: all four brief features (UI, GDScript implementation, multiplayer, text AI coach). Details and evidence: `FINAL_REPORT.md`.
* Not done, on purpose: `MultiplayerSpawner` / `MultiplayerSynchronizer` (the game uses its own authoritative snapshot protocol, see `NETWORK_PROTOCOL.md`).
* Not done: the voice bonus (speech-to-text input, text-to-speech output).
* Not verified: the Windows build has not been run on a Windows machine.

## Working rules

* Work inside your own module. A change to `shared/` needs a review from the other three, because both the game and the backend read those files.
* Never commit secrets: `.env*` files are gitignored; the Anthropic key lives only on the backend host.
* Merge through pull requests; run `godot --headless --path game -- --run-tests` and `cd backend && npm test` first.
